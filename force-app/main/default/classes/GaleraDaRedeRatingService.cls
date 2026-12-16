/**
 * Avaliações livres entre jogadores GaleraDaRede (qualquer jogador ativo).
 */
public with sharing class GaleraDaRedeRatingService {
  public static final String FILTER_ALL = 'ALL';
  public static final String FILTER_PENDING = 'PENDING';
  public static final String FILTER_RATED = 'RATED';
  public static final Integer DEFAULT_PAGE_SIZE = 12;
  public static final Integer MAX_PAGE_SIZE = 50;

  public class RatingServiceException extends Exception {
  }

  public class SkillScoreInput {
    @AuraEnabled
    public Id habilidadeId { get; set; }
    @AuraEnabled
    public Integer nota { get; set; }
  }

  public class PlayerRateDto {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String apelido;
    @AuraEnabled
    public String nomeCompleto;
    @AuraEnabled
    public String fotoUrl;
    @AuraEnabled
    public Decimal mediaGeral;
    @AuraEnabled
    public String mediaGeralLabel;
    @AuraEnabled
    public Boolean hasScores;
    @AuraEnabled
    public Boolean jaAvaliei;
    @AuraEnabled
    public Map<String, Integer> minhasNotas;
    @AuraEnabled
    public String ultimaPartidaLabel;
    @AuraEnabled
    public Datetime ultimaPartidaDataHora;
  }

  public class PlayerPageDto {
    @AuraEnabled
    public List<PlayerRateDto> records;
    @AuraEnabled
    public Integer totalCount;
    @AuraEnabled
    public Integer pageNumber;
    @AuraEnabled
    public Integer pageSize;
    @AuraEnabled
    public Boolean hasMore;
    @AuraEnabled
    public Integer pendingCount;
  }

  /**
   * Conta jogadores ativos ainda não avaliados pelo usuário atual (peer livre).
   */
  public static Integer countPendentes() {
    Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    Set<Id> excluded = selfExcludedJogadorIds(me.Id);
    Set<Id> jaAvaliados = ratedPeerIds(me.Id);
    Integer total = 0;
    for (Jogador__c j : [
      SELECT Id
      FROM Jogador__c
      WHERE Ativo__c = TRUE AND Id NOT IN :excluded
      WITH SYSTEM_MODE
    ]) {
      if (!jaAvaliados.contains(j.Id)) {
        total++;
      }
    }
    return total;
  }

  /**
   * Lista paginada com busca e filtro (avaliação livre — qualquer jogador ativo).
   */
  public static PlayerPageDto listJogadoresParaAvaliarPaged(
    String searchTerm,
    String filterStatus,
    Integer pageNumber,
    Integer pageSize
  ) {
    Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    Integer size = normalizePageSize(pageSize);
    Integer page = pageNumber == null || pageNumber < 1 ? 1 : pageNumber;
    String filter = normalizeFilter(filterStatus);
    String likeTerm = buildLikeTerm(searchTerm);
    Set<Id> jaAvaliados = ratedPeerIds(me.Id);

    List<Jogador__c> candidatos = queryCandidatos(me.Id, likeTerm);
    List<Jogador__c> filtrados = new List<Jogador__c>();
    for (Jogador__c j : candidatos) {
      Boolean rated = jaAvaliados.contains(j.Id);
      if (filter == FILTER_PENDING && rated) {
        continue;
      }
      if (filter == FILTER_RATED && !rated) {
        continue;
      }
      filtrados.add(j);
    }

    Integer total = filtrados.size();
    Integer offsetRows = (page - 1) * size;
    List<Jogador__c> pageRows = new List<Jogador__c>();
    for (Integer i = offsetRows; i < filtrados.size() && pageRows.size() < size; i++) {
      pageRows.add(filtrados[i]);
    }

    Set<Id> pageIds = new Set<Id>();
    for (Jogador__c j : pageRows) {
      pageIds.add(j.Id);
    }
    Map<Id, Integer> contagens = new Map<Id, Integer>();
    Map<Id, Decimal> somaGeral = new Map<Id, Decimal>();
    fillScoreAggregates(pageIds, contagens, somaGeral);
    Map<Id, Map<Id, Integer>> minhas = myScoresByAvaliado(me.Id, pageIds);
    Map<Id, SharedMatchInfo> shared = lastSharedMatches(me.Id, pageIds);

    List<PlayerRateDto> records = new List<PlayerRateDto>();
    for (Jogador__c j : pageRows) {
      records.add(toPlayerRateDto(j, contagens, somaGeral, minhas, shared));
    }

    PlayerPageDto result = new PlayerPageDto();
    result.records = records;
    result.totalCount = total;
    result.pageNumber = page;
    result.pageSize = size;
    result.hasMore = offsetRows + records.size() < total;
    result.pendingCount = countPendentesForSet(candidatos, jaAvaliados);
    return result;
  }

  /** Compat: lista completa limitada (legado). Preferir listagem paginada. */
  public static List<PlayerRateDto> listJogadoresParaAvaliar() {
    PlayerPageDto page = listJogadoresParaAvaliarPaged(null, FILTER_ALL, 1, 200);
    return page.records;
  }

  /**
   * Avaliação livre: qualquer jogador a qualquer momento (sem partida).
   */
  public static Avaliacao__c saveAvaliacaoLivre(
    Id avaliadoId,
    List<SkillScoreInput> notas
  ) {
    if (avaliadoId == null) {
      throw new RatingServiceException('Jogador inválido.');
    }
    Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    if (isSelfTarget(me.Id, avaliadoId)) {
      throw new RatingServiceException('Não é permitido autoavaliar.');
    }
    List<Jogador__c> alvos = [
      SELECT Id
      FROM Jogador__c
      WHERE Id = :avaliadoId AND Ativo__c = TRUE
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    if (alvos.isEmpty()) {
      throw new RatingServiceException('Jogador não encontrado.');
    }
    if (notas == null || notas.isEmpty()) {
      throw new RatingServiceException('Informe ao menos uma nota.');
    }

    List<Avaliacao__c> existentes = [
      SELECT Id, Ativo__c
      FROM Avaliacao__c
      WHERE
        Avaliador__c = :me.Id
        AND Avaliado__c = :avaliadoId
        AND Partida__c = NULL
      WITH SYSTEM_MODE
      LIMIT 1
    ];

    Avaliacao__c avaliacao;
    if (existentes.isEmpty()) {
      avaliacao = new Avaliacao__c(
        Partida__c = null,
        Avaliador__c = me.Id,
        Avaliado__c = avaliadoId,
        Ativo__c = true
      );
      insert as system avaliacao;
    } else {
      avaliacao = existentes[0];
      if (!avaliacao.Ativo__c) {
        update as system new Avaliacao__c(Id = avaliacao.Id, Ativo__c = true);
        avaliacao.Ativo__c = true;
      }
    }

    upsertPontuacoes(avaliacao.Id, notas);
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_AVALIACAO,
      null,
      null
    );
    return avaliacao;
  }

  /** @deprecated Prefer saveAvaliacaoLivre. */
  public static Avaliacao__c saveAvaliacao(
    Id partidaId,
    Id avaliadoId,
    List<SkillScoreInput> notas
  ) {
    return saveAvaliacaoLivre(avaliadoId, notas);
  }

  public static Map<Id, Decimal> averageRatingsForPlayers(Set<Id> jogadorIds) {
    Map<Id, Decimal> result = new Map<Id, Decimal>();
    if (jogadorIds == null || jogadorIds.isEmpty()) {
      return result;
    }
    Map<Id, Decimal> soma = new Map<Id, Decimal>();
    Map<Id, Integer> qtd = new Map<Id, Integer>();
    for (PontuacaoHabilidade__c p : [
      SELECT Nota__c, Avaliacao__r.Avaliado__c
      FROM PontuacaoHabilidade__c
      WHERE
        Avaliacao__r.Ativo__c = TRUE
        AND Avaliacao__r.Avaliado__c IN :jogadorIds
      WITH SYSTEM_MODE
    ]) {
      Id jId = p.Avaliacao__r.Avaliado__c;
      Decimal s = soma.containsKey(jId) ? soma.get(jId) : 0;
      Integer c = qtd.containsKey(jId) ? qtd.get(jId) : 0;
      soma.put(jId, s + (p.Nota__c == null ? 0 : p.Nota__c));
      qtd.put(jId, c + 1);
    }
    for (Id jId : jogadorIds) {
      if (qtd.containsKey(jId) && qtd.get(jId) > 0) {
        result.put(jId, soma.get(jId) / qtd.get(jId));
      } else {
        result.put(jId, 3);
      }
    }
    return result;
  }

  public static Map<Id, Decimal> skillAveragesForPlayer(Id jogadorId) {
    Map<Id, Decimal> result = new Map<Id, Decimal>();
    if (jogadorId == null) {
      return result;
    }
    Map<Id, Decimal> soma = new Map<Id, Decimal>();
    Map<Id, Integer> qtd = new Map<Id, Integer>();
    for (PontuacaoHabilidade__c p : [
      SELECT Nota__c, Habilidade__c
      FROM PontuacaoHabilidade__c
      WHERE
        Avaliacao__r.Ativo__c = TRUE
        AND Avaliacao__r.Avaliado__c = :jogadorId
      WITH SYSTEM_MODE
    ]) {
      if (p.Habilidade__c == null) {
        continue;
      }
      Decimal s = soma.containsKey(p.Habilidade__c)
        ? soma.get(p.Habilidade__c)
        : 0;
      Integer c = qtd.containsKey(p.Habilidade__c)
        ? qtd.get(p.Habilidade__c)
        : 0;
      soma.put(p.Habilidade__c, s + (p.Nota__c == null ? 0 : p.Nota__c));
      qtd.put(p.Habilidade__c, c + 1);
    }
    for (Id habId : soma.keySet()) {
      result.put(habId, soma.get(habId) / qtd.get(habId));
    }
    return result;
  }

  public static Integer ratingCountForPlayer(Id jogadorId) {
    if (jogadorId == null) {
      return 0;
    }
    return [
      SELECT COUNT()
      FROM PontuacaoHabilidade__c
      WHERE
        Avaliacao__r.Ativo__c = TRUE
        AND Avaliacao__r.Avaliado__c = :jogadorId
      WITH SYSTEM_MODE
    ];
  }

  private class SharedMatchInfo {
    public Datetime dataHora;
    public String label;
  }

  private static Integer normalizePageSize(Integer pageSize) {
    if (pageSize == null || pageSize < 1) {
      return DEFAULT_PAGE_SIZE;
    }
    return Math.min(pageSize, MAX_PAGE_SIZE);
  }

  private static String normalizeFilter(String filterStatus) {
    if (String.isBlank(filterStatus)) {
      return FILTER_ALL;
    }
    String f = filterStatus.trim().toUpperCase();
    if (f == FILTER_PENDING || f == FILTER_RATED || f == FILTER_ALL) {
      return f;
    }
    return FILTER_ALL;
  }

  private static String buildLikeTerm(String searchTerm) {
    if (String.isBlank(searchTerm)) {
      return null;
    }
    String cleaned = searchTerm.trim().replace('%', '').replace('_', '');
    if (cleaned.length() > 80) {
      cleaned = cleaned.substring(0, 80);
    }
    if (String.isBlank(cleaned)) {
      return null;
    }
    return '%' + cleaned + '%';
  }

  private static List<Jogador__c> queryCandidatos(Id meId, String likeTerm) {
    Set<Id> excluded = selfExcludedJogadorIds(meId);
    if (likeTerm == null) {
      return [
        SELECT
          Id,
          Apelido__c,
          NomeCompleto__c,
          FotoDocumentId__c
        FROM Jogador__c
        WHERE Ativo__c = TRUE AND Id NOT IN :excluded
        WITH SYSTEM_MODE
        ORDER BY NomeCompleto__c ASC NULLS LAST, Apelido__c ASC
        LIMIT 2000
      ];
    }
    return [
      SELECT
        Id,
        Apelido__c,
        NomeCompleto__c,
        FotoDocumentId__c
      FROM Jogador__c
      WHERE
        Ativo__c = TRUE
        AND Id NOT IN :excluded
        AND (Apelido__c LIKE :likeTerm OR NomeCompleto__c LIKE :likeTerm)
      WITH SYSTEM_MODE
      ORDER BY NomeCompleto__c ASC NULLS LAST, Apelido__c ASC
      LIMIT 2000
    ];
  }

  /**
   * Bloqueia o próprio jogador e quaisquer outros vinculados ao mesmo User
   * ou ao mesmo e-mail (ex.: conta portal + admin duplicada).
   */
  @TestVisible
  private static Set<Id> selfExcludedJogadorIds(Id meJogadorId) {
    Set<Id> excluded = new Set<Id>();
    if (meJogadorId != null) {
      excluded.add(meJogadorId);
    }
    Set<Id> userIds = new Set<Id>{ UserInfo.getUserId() };
    String email = UserInfo.getUserEmail();
    if (String.isNotBlank(email)) {
      for (User u : [
        SELECT Id
        FROM User
        WHERE Email = :email AND IsActive = TRUE
        WITH SYSTEM_MODE
      ]) {
        userIds.add(u.Id);
      }
    }
    for (Jogador__c j : [
      SELECT Id
      FROM Jogador__c
      WHERE User__c IN :userIds
      WITH SYSTEM_MODE
    ]) {
      excluded.add(j.Id);
    }
    return excluded;
  }

  @TestVisible
  private static Boolean isSelfTarget(Id meJogadorId, Id avaliadoId) {
    if (avaliadoId == null) {
      return false;
    }
    return selfExcludedJogadorIds(meJogadorId).contains(avaliadoId);
  }

  private static Set<Id> ratedPeerIds(Id avaliadorId) {
    Set<Id> ids = new Set<Id>();
    for (Avaliacao__c a : [
      SELECT Avaliado__c
      FROM Avaliacao__c
      WHERE
        Avaliador__c = :avaliadorId
        AND Ativo__c = TRUE
        AND Partida__c = NULL
      WITH SYSTEM_MODE
    ]) {
      ids.add(a.Avaliado__c);
    }
    return ids;
  }

  private static Integer countPendentesForSet(
    List<Jogador__c> candidatos,
    Set<Id> jaAvaliados
  ) {
    Integer n = 0;
    for (Jogador__c j : candidatos) {
      if (!jaAvaliados.contains(j.Id)) {
        n++;
      }
    }
    return n;
  }

  private static void fillScoreAggregates(
    Set<Id> ids,
    Map<Id, Integer> contagens,
    Map<Id, Decimal> somaGeral
  ) {
    if (ids == null || ids.isEmpty()) {
      return;
    }
    for (PontuacaoHabilidade__c p : [
      SELECT Nota__c, Avaliacao__r.Avaliado__c
      FROM PontuacaoHabilidade__c
      WHERE
        Avaliacao__r.Ativo__c = TRUE
        AND Avaliacao__r.Avaliado__c IN :ids
      WITH SYSTEM_MODE
    ]) {
      Id jId = p.Avaliacao__r.Avaliado__c;
      Decimal s = somaGeral.containsKey(jId) ? somaGeral.get(jId) : 0;
      Integer c = contagens.containsKey(jId) ? contagens.get(jId) : 0;
      somaGeral.put(jId, s + (p.Nota__c == null ? 0 : p.Nota__c));
      contagens.put(jId, c + 1);
    }
  }

  private static PlayerRateDto toPlayerRateDto(
    Jogador__c j,
    Map<Id, Integer> contagens,
    Map<Id, Decimal> somaGeral,
    Map<Id, Map<Id, Integer>> minhas,
    Map<Id, SharedMatchInfo> shared
  ) {
    PlayerRateDto dto = new PlayerRateDto();
    dto.id = j.Id;
    dto.apelido = j.Apelido__c;
    dto.nomeCompleto = j.NomeCompleto__c;
    dto.fotoUrl = String.isBlank(j.FotoDocumentId__c)
      ? null
      : GaleraDaRedePlayerService.buildFotoUrl(j.FotoDocumentId__c);
    Integer qtd = contagens.containsKey(j.Id) ? contagens.get(j.Id) : 0;
    dto.hasScores = qtd > 0;
    if (dto.hasScores) {
      dto.mediaGeral = (somaGeral.get(j.Id) / qtd).setScale(1);
      dto.mediaGeralLabel = String.valueOf(dto.mediaGeral);
    }
    Map<Id, Integer> notas = minhas.containsKey(j.Id)
      ? minhas.get(j.Id)
      : new Map<Id, Integer>();
    dto.jaAvaliei = !notas.isEmpty();
    dto.minhasNotas = new Map<String, Integer>();
    for (Id habId : notas.keySet()) {
      dto.minhasNotas.put(String.valueOf(habId), notas.get(habId));
    }
    if (shared.containsKey(j.Id)) {
      SharedMatchInfo info = shared.get(j.Id);
      dto.ultimaPartidaLabel = info.label;
      dto.ultimaPartidaDataHora = info.dataHora;
    }
    return dto;
  }

  private static Map<Id, SharedMatchInfo> lastSharedMatches(
    Id meId,
    Set<Id> outrosIds
  ) {
    Map<Id, SharedMatchInfo> result = new Map<Id, SharedMatchInfo>();
    if (meId == null || outrosIds == null || outrosIds.isEmpty()) {
      return result;
    }
    Set<Id> minhasPartidas = new Set<Id>();
    for (Participacao__c p : [
      SELECT Partida__c
      FROM Participacao__c
      WHERE
        Jogador__c = :meId
        AND Status__c = 'Presente'
        AND Partida__r.Status__c = 'Encerrada'
      WITH SYSTEM_MODE
      ORDER BY Partida__r.DataHora__c DESC
      LIMIT 200
    ]) {
      minhasPartidas.add(p.Partida__c);
    }
    if (minhasPartidas.isEmpty()) {
      return result;
    }
    for (Participacao__c p : [
      SELECT
        Jogador__c,
        Partida__c,
        Partida__r.DataHora__c,
        Partida__r.Local__c,
        Partida__r.Name
      FROM Participacao__c
      WHERE
        Jogador__c IN :outrosIds
        AND Status__c = 'Presente'
        AND Partida__c IN :minhasPartidas
      WITH SYSTEM_MODE
      ORDER BY Partida__r.DataHora__c DESC
      LIMIT 500
    ]) {
      if (result.containsKey(p.Jogador__c)) {
        continue;
      }
      SharedMatchInfo info = new SharedMatchInfo();
      info.dataHora = p.Partida__r.DataHora__c;
      String local = String.isBlank(p.Partida__r.Local__c)
        ? 'Partida'
        : p.Partida__r.Local__c;
      String whenTxt = info.dataHora == null
        ? ''
        : info.dataHora.format('dd/MM/yyyy');
      info.label = String.isBlank(whenTxt) ? local : local + ' · ' + whenTxt;
      result.put(p.Jogador__c, info);
    }
    return result;
  }

  private static void upsertPontuacoes(
    Id avaliacaoId,
    List<SkillScoreInput> notas
  ) {
    Map<Id, PontuacaoHabilidade__c> existentesPorSkill = new Map<Id, PontuacaoHabilidade__c>();
    for (PontuacaoHabilidade__c p : [
      SELECT Id, Habilidade__c, Nota__c
      FROM PontuacaoHabilidade__c
      WHERE Avaliacao__c = :avaliacaoId
      WITH SYSTEM_MODE
    ]) {
      existentesPorSkill.put(p.Habilidade__c, p);
    }

    List<PontuacaoHabilidade__c> toInsert = new List<PontuacaoHabilidade__c>();
    List<PontuacaoHabilidade__c> toUpdate = new List<PontuacaoHabilidade__c>();
    for (SkillScoreInput input : notas) {
      if (input == null || input.habilidadeId == null) {
        continue;
      }
      Integer nota = input.nota == null ? 0 : input.nota;
      if (nota < 1 || nota > 5) {
        throw new RatingServiceException('Notas devem ser inteiras de 1 a 5.');
      }
      if (existentesPorSkill.containsKey(input.habilidadeId)) {
        toUpdate.add(
          new PontuacaoHabilidade__c(
            Id = existentesPorSkill.get(input.habilidadeId).Id,
            Nota__c = nota
          )
        );
      } else {
        toInsert.add(
          new PontuacaoHabilidade__c(
            Avaliacao__c = avaliacaoId,
            Habilidade__c = input.habilidadeId,
            Nota__c = nota
          )
        );
      }
    }
    if (!toInsert.isEmpty()) {
      insert as system toInsert;
    }
    if (!toUpdate.isEmpty()) {
      update as system toUpdate;
    }
  }

  private static Map<Id, Map<Id, Integer>> myScoresByAvaliado(
    Id avaliadorId,
    Set<Id> avaliadoIds
  ) {
    Map<Id, Map<Id, Integer>> result = new Map<Id, Map<Id, Integer>>();
    if (avaliadorId == null || avaliadoIds == null || avaliadoIds.isEmpty()) {
      return result;
    }
    for (PontuacaoHabilidade__c p : [
      SELECT Nota__c, Habilidade__c, Avaliacao__r.Avaliado__c
      FROM PontuacaoHabilidade__c
      WHERE
        Avaliacao__r.Ativo__c = TRUE
        AND Avaliacao__r.Avaliador__c = :avaliadorId
        AND Avaliacao__r.Avaliado__c IN :avaliadoIds
        AND Avaliacao__r.Partida__c = NULL
      WITH SYSTEM_MODE
    ]) {
      Id avaliadoId = p.Avaliacao__r.Avaliado__c;
      if (!result.containsKey(avaliadoId)) {
        result.put(avaliadoId, new Map<Id, Integer>());
      }
      result.get(avaliadoId)
        .put(p.Habilidade__c, p.Nota__c == null ? 0 : Integer.valueOf(p.Nota__c));
    }
    return result;
  }
}