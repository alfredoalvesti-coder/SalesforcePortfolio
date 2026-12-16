/**
 * Partidas e participações GaleraDaRede (Fase 4).
 */
public with sharing class GaleraDaRedeMatchService {
  public class MatchServiceException extends Exception {
  }

  public static final String ST_RASCUNHO = 'Rascunho';
  public static final String ST_ABERTA = 'Aberta';
  public static final String ST_ENCERRADA = 'Encerrada';
  public static final String ST_CANCELADA = 'Cancelada';
  public static final String PART_INSCRITO = 'Inscrito';
  public static final String PART_PRESENTE = 'Presente';
  public static final String PART_AUSENTE = 'Ausente';
  public static final String PART_CANCELADO = 'Cancelado';

  public static Partida__c createPartida(
    Id grupoId,
    Datetime dataHora,
    String local,
    Decimal maxJogadores, // mantido na assinatura; capacidade vem do grupo
    String observacoes,
    Datetime dataHoraFim
  ) {
    assertMembro(grupoId);
    if (dataHora == null) {
      throw new MatchServiceException(
        'Informe data e hora de início da partida.'
      );
    }
    assertIntervaloValido(dataHora, dataHoraFim);
    // Capacidade da partida = máximo de membros do grupo escolhido.
    Grupo__c grupo = GaleraDaRedeGroupService.getGrupo(grupoId);
    Decimal capacidade = GaleraDaRedeGroupService.resolveMaxMembros(
      grupo.MaxMembros__c
    );
    Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    Partida__c partida = new Partida__c(
      Grupo__c = grupoId,
      DataHora__c = dataHora,
      DataHoraFim__c = dataHoraFim,
      Local__c = blankToNull(local, 120),
      MaxJogadores__c = capacidade,
      Observacoes__c = blankToNull(observacoes, 1000),
      Status__c = ST_RASCUNHO,
      CriadoPorJogador__c = me.Id
    );
    insert as user partida;
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTIDA,
      grupoId,
      partida.Id
    );
    return queryPartida(partida.Id);
  }

  public static Partida__c updatePartida(
    Id partidaId,
    Datetime dataHora,
    String local,
    String observacoes,
    Datetime dataHoraFim
  ) {
    Partida__c partida = queryPartida(partidaId);
    assertPodeAdministrarPartida(partida);
    if (partida.Status__c == ST_CANCELADA) {
      throw new MatchServiceException(
        'Não é possível editar uma partida cancelada.'
      );
    }
    if (dataHora == null) {
      throw new MatchServiceException(
        'Informe data e hora de início da partida.'
      );
    }
    assertIntervaloValido(dataHora, dataHoraFim);
    // Capacidade continua alinhada ao máximo do grupo.
    Grupo__c grupo = GaleraDaRedeGroupService.getGrupo(partida.Grupo__c);
    Decimal capacidade = GaleraDaRedeGroupService.resolveMaxMembros(
      grupo.MaxMembros__c
    );
    Integer inscritos = countParticipacoesAtivas(new Set<Id>{ partidaId })
      .get(partidaId);
    if (inscritos == null) {
      inscritos = 0;
    }
    if (capacidade < inscritos) {
      throw new MatchServiceException(
        'O grupo tem capacidade ' +
          capacidade +
          ', mas a partida já tem ' +
          inscritos +
          ' inscritos.'
      );
    }
    partida.DataHora__c = dataHora;
    partida.DataHoraFim__c = dataHoraFim;
    partida.Local__c = blankToNull(local, 120);
    partida.Observacoes__c = blankToNull(observacoes, 1000);
    partida.MaxJogadores__c = capacidade;
    update as user partida;
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTIDA,
      partida.Grupo__c,
      partida.Id
    );
    return queryPartida(partida.Id);
  }

  public static Partida__c abrirInscricoes(Id partidaId) {
    Partida__c partida = queryPartida(partidaId);
    assertPodeAdministrarPartida(partida);
    // Rascunho: primeira abertura. Encerrada/Cancelada: reabrir.
    if (
      partida.Status__c != ST_RASCUNHO &&
      partida.Status__c != ST_ABERTA &&
      partida.Status__c != ST_ENCERRADA &&
      partida.Status__c != ST_CANCELADA
    ) {
      throw new MatchServiceException(
        'Não é possível abrir esta partida no status atual.'
      );
    }
    update as user new Partida__c(Id = partida.Id, Status__c = ST_ABERTA);
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTIDA,
      partida.Grupo__c,
      partida.Id
    );
    return queryPartida(partida.Id);
  }

  public static Partida__c encerrarPartida(Id partidaId) {
    Partida__c partida = queryPartida(partidaId);
    assertPodeAdministrarPartida(partida);
    if (partida.Status__c == ST_CANCELADA) {
      throw new MatchServiceException(
        'Partida cancelada não pode ser encerrada.'
      );
    }
    update as user new Partida__c(Id = partida.Id, Status__c = ST_ENCERRADA);
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTIDA,
      partida.Grupo__c,
      partida.Id
    );
    return queryPartida(partida.Id);
  }

  public static Partida__c cancelarPartida(Id partidaId) {
    Partida__c partida = queryPartida(partidaId);
    assertPodeAdministrarPartida(partida);
    if (partida.Status__c == ST_CANCELADA) {
      throw new MatchServiceException('Partida já está cancelada.');
    }
    update as user new Partida__c(Id = partida.Id, Status__c = ST_CANCELADA);
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTIDA,
      partida.Grupo__c,
      partida.Id
    );
    return queryPartida(partida.Id);
  }

  public static void excluirPartida(Id partidaId) {
    Partida__c partida = queryPartida(partidaId);
    assertPodeAdministrarPartida(partida);
    Id grupoId = partida.Grupo__c;

    // Lookups Restrict em Avaliacao/Sorteio impedem apagar a partida
    // se houver filhos; Master-Detail (Pontuacao/Time/Integrante) cascateia.
    List<Avaliacao__c> avaliacoes = [
      SELECT Id
      FROM Avaliacao__c
      WHERE Partida__c = :partidaId
      WITH SYSTEM_MODE
    ];
    if (!avaliacoes.isEmpty()) {
      delete as system avaliacoes;
    }

    List<Sorteio__c> sorteios = [
      SELECT Id
      FROM Sorteio__c
      WHERE Partida__c = :partidaId
      WITH SYSTEM_MODE
    ];
    if (!sorteios.isEmpty()) {
      delete as system sorteios;
    }

    List<Participacao__c> partes = [
      SELECT Id
      FROM Participacao__c
      WHERE Partida__c = :partidaId
      WITH SYSTEM_MODE
    ];
    if (!partes.isEmpty()) {
      delete as system partes;
    }
    delete as system partida;
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTIDA,
      grupoId,
      null
    );
  }

  public static Boolean isCurrentUserCriador(Partida__c partida) {
    if (partida == null || partida.CriadoPorJogador__c == null) {
      return false;
    }
    Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    return partida.CriadoPorJogador__c == me.Id;
  }

  public static List<Partida__c> listMinhasPartidas() {
    MatchPage page = listMinhasPartidasPaged(null, null, null, 1, 100);
    return page.records;
  }

  public class MatchPage {
    public List<Partida__c> records;
    public Integer totalCount;
    public Integer pageNumber;
    public Integer pageSize;
    public Boolean hasMore;
    public Map<Id, Integer> ocupacaoByPartida;
  }

  public class ParticipantPage {
    public List<Participacao__c> records;
    public Integer totalCount;
    public Integer pageNumber;
    public Integer pageSize;
    public Boolean hasMore;
  }

  public static MatchPage listMinhasPartidasPaged(
    Id grupoIdFilter,
    String statusFilter,
    String searchTerm,
    Integer pageNumber,
    Integer pageSize
  ) {
    Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    Set<Id> grupoIds = myGrupoIds(me.Id);
    if (grupoIdFilter != null) {
      // Qualquer logado pode ver partidas de um grupo ativo; criar/entrar ainda exige membro.
      GaleraDaRedeGroupService.getGrupo(grupoIdFilter);
      grupoIds = new Set<Id>{ grupoIdFilter };
    }
    MatchPage empty = new MatchPage();
    empty.records = new List<Partida__c>();
    empty.totalCount = 0;
    empty.pageNumber = 1;
    empty.pageSize = normalizePageSize(pageSize);
    empty.hasMore = false;
    empty.ocupacaoByPartida = new Map<Id, Integer>();
    if (grupoIds.isEmpty()) {
      return empty;
    }

    Integer size = normalizePageSize(pageSize);
    Integer page = pageNumber == null || pageNumber < 1 ? 1 : pageNumber;
    String status = normalizeStatusFilter(statusFilter);
    String likeTerm = buildLikeTerm(searchTerm);

    List<Partida__c> allRows = queryPartidasForGrupos(
      grupoIds,
      status,
      likeTerm
    );
    MatchPage result = new MatchPage();
    result.totalCount = allRows.size();
    result.pageNumber = page;
    result.pageSize = size;
    result.records = slicePartidas(allRows, page, size);
    result.hasMore =
      (page - 1) * size + result.records.size() < result.totalCount;
    Set<Id> pageIds = new Set<Id>();
    for (Partida__c p : result.records) {
      pageIds.add(p.Id);
    }
    result.ocupacaoByPartida = countParticipacoesAtivas(pageIds);
    return result;
  }

  public static Partida__c getPartida(Id partidaId) {
    Partida__c partida = queryPartida(partidaId);
    assertMembro(partida.Grupo__c);
    return partida;
  }

  public static List<Participacao__c> listParticipacoes(Id partidaId) {
    return listParticipacoesPaged(partidaId, null, null, 1, 200).records;
  }

  public static ParticipantPage listParticipacoesPaged(
    Id partidaId,
    String statusFilter,
    String searchTerm,
    Integer pageNumber,
    Integer pageSize
  ) {
    Partida__c partida = getPartida(partidaId);
    Integer size = normalizePageSize(pageSize);
    Integer page = pageNumber == null || pageNumber < 1 ? 1 : pageNumber;
    String likeTerm = buildLikeTerm(searchTerm);
    String status = String.isBlank(statusFilter) ? null : statusFilter.trim();

    List<Participacao__c> allRows;
    if (likeTerm == null && status == null) {
      allRows = [
        SELECT
          Id,
          Status__c,
          Jogador__c,
          Jogador__r.Apelido__c,
          Jogador__r.NomeCompleto__c,
          Jogador__r.FotoDocumentId__c
        FROM Participacao__c
        WHERE Partida__c = :partida.Id AND Status__c != :PART_CANCELADO
        WITH SYSTEM_MODE
        ORDER BY Jogador__r.Apelido__c ASC
        LIMIT 2000
      ];
    } else if (likeTerm != null && status == null) {
      allRows = [
        SELECT
          Id,
          Status__c,
          Jogador__c,
          Jogador__r.Apelido__c,
          Jogador__r.NomeCompleto__c,
          Jogador__r.FotoDocumentId__c
        FROM Participacao__c
        WHERE
          Partida__c = :partida.Id
          AND Status__c != :PART_CANCELADO
          AND (Jogador__r.Apelido__c LIKE :likeTerm
          OR Jogador__r.NomeCompleto__c LIKE :likeTerm)
        WITH SYSTEM_MODE
        ORDER BY Jogador__r.Apelido__c ASC
        LIMIT 2000
      ];
    } else if (likeTerm == null) {
      allRows = [
        SELECT
          Id,
          Status__c,
          Jogador__c,
          Jogador__r.Apelido__c,
          Jogador__r.NomeCompleto__c,
          Jogador__r.FotoDocumentId__c
        FROM Participacao__c
        WHERE Partida__c = :partida.Id AND Status__c = :status
        WITH SYSTEM_MODE
        ORDER BY Jogador__r.Apelido__c ASC
        LIMIT 2000
      ];
    } else {
      allRows = [
        SELECT
          Id,
          Status__c,
          Jogador__c,
          Jogador__r.Apelido__c,
          Jogador__r.NomeCompleto__c,
          Jogador__r.FotoDocumentId__c
        FROM Participacao__c
        WHERE
          Partida__c = :partida.Id
          AND Status__c = :status
          AND (Jogador__r.Apelido__c LIKE :likeTerm
          OR Jogador__r.NomeCompleto__c LIKE :likeTerm)
        WITH SYSTEM_MODE
        ORDER BY Jogador__r.Apelido__c ASC
        LIMIT 2000
      ];
    }

    ParticipantPage result = new ParticipantPage();
    result.totalCount = allRows.size();
    result.pageNumber = page;
    result.pageSize = size;
    result.records = sliceParticipacoes(allRows, page, size);
    result.hasMore =
      (page - 1) * size + result.records.size() < result.totalCount;
    return result;
  }

  public static Map<Id, Integer> countParticipacoesAtivas(Set<Id> partidaIds) {
    Map<Id, Integer> result = new Map<Id, Integer>();
    if (partidaIds == null || partidaIds.isEmpty()) {
      return result;
    }
    for (Id pId : partidaIds) {
      result.put(pId, 0);
    }
    for (AggregateResult ar : [
      SELECT Partida__c pId, COUNT(Id) cnt
      FROM Participacao__c
      WHERE Partida__c IN :partidaIds AND Status__c != :PART_CANCELADO
      WITH SYSTEM_MODE
      GROUP BY Partida__c
    ]) {
      result.put((Id) ar.get('pId'), Integer.valueOf(ar.get('cnt')));
    }
    return result;
  }

  private static Set<Id> myGrupoIds(Id jogadorId) {
    Set<Id> grupoIds = new Set<Id>();
    for (MembroGrupo__c m : [
      SELECT Grupo__c
      FROM MembroGrupo__c
      WHERE Jogador__c = :jogadorId AND Ativo__c = TRUE
      WITH USER_MODE
    ]) {
      grupoIds.add(m.Grupo__c);
    }
    return grupoIds;
  }

  private static List<Partida__c> queryPartidasForGrupos(
    Set<Id> grupoIds,
    String status,
    String likeTerm
  ) {
    if (status == null && likeTerm == null) {
      return [
        SELECT
          Id,
          Name,
          Grupo__c,
          Grupo__r.Name,
          Local__c,
          DataHora__c,
          DataHoraFim__c,
          Status__c,
          MaxJogadores__c,
          Observacoes__c,
          CriadoPorJogador__c
        FROM Partida__c
        WHERE Grupo__c IN :grupoIds
        WITH SYSTEM_MODE
        ORDER BY DataHora__c DESC
        LIMIT 2000
      ];
    }
    if (status != null && likeTerm == null) {
      return [
        SELECT
          Id,
          Name,
          Grupo__c,
          Grupo__r.Name,
          Local__c,
          DataHora__c,
          DataHoraFim__c,
          Status__c,
          MaxJogadores__c,
          Observacoes__c,
          CriadoPorJogador__c
        FROM Partida__c
        WHERE Grupo__c IN :grupoIds AND Status__c = :status
        WITH SYSTEM_MODE
        ORDER BY DataHora__c DESC
        LIMIT 2000
      ];
    }
    if (status == null) {
      return [
        SELECT
          Id,
          Name,
          Grupo__c,
          Grupo__r.Name,
          Local__c,
          DataHora__c,
          DataHoraFim__c,
          Status__c,
          MaxJogadores__c,
          Observacoes__c,
          CriadoPorJogador__c
        FROM Partida__c
        WHERE
          Grupo__c IN :grupoIds
          AND (Name LIKE :likeTerm
          OR Local__c LIKE :likeTerm
          OR Grupo__r.Name LIKE :likeTerm)
        WITH SYSTEM_MODE
        ORDER BY DataHora__c DESC
        LIMIT 2000
      ];
    }
    return [
      SELECT
        Id,
        Name,
        Grupo__c,
        Grupo__r.Name,
        Local__c,
        DataHora__c,
        DataHoraFim__c,
        Status__c,
        MaxJogadores__c,
        Observacoes__c,
        CriadoPorJogador__c
      FROM Partida__c
      WHERE
        Grupo__c IN :grupoIds
        AND Status__c = :status
        AND (Name LIKE :likeTerm
        OR Local__c LIKE :likeTerm
        OR Grupo__r.Name LIKE :likeTerm)
      WITH SYSTEM_MODE
      ORDER BY DataHora__c DESC
      LIMIT 2000
    ];
  }

  private static String normalizeStatusFilter(String statusFilter) {
    if (
      String.isBlank(statusFilter) ||
      statusFilter.trim().equalsIgnoreCase('ALL')
    ) {
      return null;
    }
    String s = statusFilter.trim();
    if (
      s == ST_RASCUNHO ||
      s == ST_ABERTA ||
      s == ST_ENCERRADA ||
      s == ST_CANCELADA
    ) {
      return s;
    }
    return null;
  }

  private static Integer normalizePageSize(Integer pageSize) {
    if (pageSize == null || pageSize < 1) {
      return 12;
    }
    return Math.min(pageSize, 50);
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

  private static List<Partida__c> slicePartidas(
    List<Partida__c> rows,
    Integer page,
    Integer size
  ) {
    List<Partida__c> pageRows = new List<Partida__c>();
    Integer offsetRows = (page - 1) * size;
    for (
      Integer i = offsetRows; i < rows.size() && pageRows.size() < size; i++
    ) {
      pageRows.add(rows[i]);
    }
    return pageRows;
  }

  private static List<Participacao__c> sliceParticipacoes(
    List<Participacao__c> rows,
    Integer page,
    Integer size
  ) {
    List<Participacao__c> pageRows = new List<Participacao__c>();
    Integer offsetRows = (page - 1) * size;
    for (
      Integer i = offsetRows; i < rows.size() && pageRows.size() < size; i++
    ) {
      pageRows.add(rows[i]);
    }
    return pageRows;
  }

  public class EligibleMember {
    public Id jogadorId;
    public String apelido;
    public String nomeCompleto;
  }

  public static List<EligibleMember> listMembrosElegiveis(
    Id partidaId,
    String searchTerm
  ) {
    Partida__c partida = queryPartida(partidaId);
    assertPodeAdministrarPartida(partida);

    Set<Id> jaInscritos = new Set<Id>();
    for (Participacao__c part : [
      SELECT Jogador__c
      FROM Participacao__c
      WHERE Partida__c = :partidaId AND Status__c != :PART_CANCELADO
      WITH USER_MODE
    ]) {
      jaInscritos.add(part.Jogador__c);
    }

    String term = String.isBlank(searchTerm) ? null : searchTerm.trim();
    String likeTerm = term == null ? null : '%' + term + '%';
    List<MembroGrupo__c> membros;
    if (likeTerm == null) {
      membros = [
        SELECT Jogador__c, Jogador__r.Apelido__c, Jogador__r.NomeCompleto__c
        FROM MembroGrupo__c
        WHERE Grupo__c = :partida.Grupo__c AND Ativo__c = TRUE
        WITH USER_MODE
        ORDER BY
          Jogador__r.NomeCompleto__c ASC NULLS LAST,
          Jogador__r.Apelido__c ASC
        LIMIT 200
      ];
    } else {
      membros = [
        SELECT Jogador__c, Jogador__r.Apelido__c, Jogador__r.NomeCompleto__c
        FROM MembroGrupo__c
        WHERE
          Grupo__c = :partida.Grupo__c
          AND Ativo__c = TRUE
          AND (Jogador__r.Apelido__c LIKE :likeTerm
          OR Jogador__r.NomeCompleto__c LIKE :likeTerm)
        WITH USER_MODE
        ORDER BY
          Jogador__r.NomeCompleto__c ASC NULLS LAST,
          Jogador__r.Apelido__c ASC
        LIMIT 200
      ];
    }

    List<EligibleMember> elegiveis = new List<EligibleMember>();
    for (MembroGrupo__c membro : membros) {
      if (jaInscritos.contains(membro.Jogador__c)) {
        continue;
      }
      EligibleMember row = new EligibleMember();
      row.jogadorId = membro.Jogador__c;
      row.apelido = membro.Jogador__r.Apelido__c;
      row.nomeCompleto = membro.Jogador__r.NomeCompleto__c;
      elegiveis.add(row);
    }
    return elegiveis;
  }

  public static Participacao__c adicionarParticipante(
    Id partidaId,
    Id jogadorId
  ) {
    Partida__c partida = queryPartida(partidaId);
    assertPodeAdministrarPartida(partida);
    if (partida.Status__c != ST_ABERTA) {
      throw new MatchServiceException(
        'Só é possível adicionar participantes em partidas abertas.'
      );
    }
    if (jogadorId == null) {
      throw new MatchServiceException('Jogador inválido.');
    }
    Integer membroAtivo = [
      SELECT COUNT()
      FROM MembroGrupo__c
      WHERE
        Grupo__c = :partida.Grupo__c
        AND Jogador__c = :jogadorId
        AND Ativo__c = TRUE
      WITH USER_MODE
    ];
    if (membroAtivo == 0) {
      throw new MatchServiceException(
        'Jogador não faz parte do grupo desta partida.'
      );
    }
    return upsertInscricao(
      partida,
      jogadorId,
      'Jogador já está inscrito nesta partida.'
    );
  }

  public static void removerParticipante(Id participacaoId) {
    if (participacaoId == null) {
      throw new MatchServiceException('Participação inválida.');
    }
    List<Participacao__c> rows = [
      SELECT Id, Status__c, Partida__c, Jogador__c
      FROM Participacao__c
      WHERE Id = :participacaoId
      WITH USER_MODE
      LIMIT 1
    ];
    if (rows.isEmpty()) {
      throw new MatchServiceException('Participação inválida.');
    }
    Participacao__c part = rows[0];
    Partida__c partida = queryPartida(part.Partida__c);
    assertPodeAdministrarPartida(partida);
    if (partida.Status__c != ST_ABERTA) {
      throw new MatchServiceException(
        'Só é possível remover participantes em partidas abertas.'
      );
    }
    if (part.Status__c == PART_CANCELADO) {
      throw new MatchServiceException('Participante já foi removido.');
    }
    update as user new Participacao__c(
      Id = part.Id,
      Status__c = PART_CANCELADO
    );
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTICIPACAO,
      partida.Grupo__c,
      partida.Id
    );
  }

  public static void adicionarParticipantes(Id partidaId, List<Id> jogadorIds) {
    Partida__c partida = queryPartida(partidaId);
    assertPodeAdministrarPartida(partida);
    if (partida.Status__c != ST_ABERTA) {
      throw new MatchServiceException(
        'Só é possível adicionar participantes em partidas abertas.'
      );
    }
    Set<Id> ids = new Set<Id>();
    if (jogadorIds != null) {
      for (Id jogadorId : jogadorIds) {
        if (jogadorId != null) {
          ids.add(jogadorId);
        }
      }
    }
    if (ids.isEmpty()) {
      throw new MatchServiceException('Selecione ao menos um jogador.');
    }

    Set<Id> membros = new Set<Id>();
    for (MembroGrupo__c membro : [
      SELECT Jogador__c
      FROM MembroGrupo__c
      WHERE
        Grupo__c = :partida.Grupo__c
        AND Jogador__c IN :ids
        AND Ativo__c = TRUE
      WITH USER_MODE
    ]) {
      membros.add(membro.Jogador__c);
    }
    if (membros.size() != ids.size()) {
      throw new MatchServiceException(
        'Jogador não faz parte do grupo desta partida.'
      );
    }

    Map<Id, Participacao__c> porJogador = new Map<Id, Participacao__c>();
    for (Participacao__c existente : [
      SELECT Id, Status__c, Jogador__c
      FROM Participacao__c
      WHERE Partida__c = :partidaId AND Jogador__c IN :ids
      WITH USER_MODE
    ]) {
      porJogador.put(existente.Jogador__c, existente);
    }

    List<Participacao__c> reativar = new List<Participacao__c>();
    List<Participacao__c> criar = new List<Participacao__c>();
    for (Id jogadorId : ids) {
      Participacao__c existente = porJogador.get(jogadorId);
      if (existente != null && existente.Status__c != PART_CANCELADO) {
        throw new MatchServiceException(
          'Jogador já está inscrito nesta partida.'
        );
      }
      if (existente != null) {
        reativar.add(
          new Participacao__c(Id = existente.Id, Status__c = PART_INSCRITO)
        );
      } else {
        criar.add(
          new Participacao__c(
            Partida__c = partidaId,
            Jogador__c = jogadorId,
            Status__c = PART_INSCRITO
          )
        );
      }
    }

    if (partida.MaxJogadores__c != null) {
      Integer ativos = [
        SELECT COUNT()
        FROM Participacao__c
        WHERE Partida__c = :partidaId AND Status__c != :PART_CANCELADO
        WITH USER_MODE
      ];
      if (ativos + ids.size() > Integer.valueOf(partida.MaxJogadores__c)) {
        throw new MatchServiceException('Partida lotada.');
      }
    }

    if (!reativar.isEmpty()) {
      update as user reativar;
    }
    if (!criar.isEmpty()) {
      insert as user criar;
    }
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTICIPACAO,
      partida.Grupo__c,
      partida.Id
    );
  }

  public static void removerParticipantes(List<Id> participacaoIds) {
    Set<Id> ids = new Set<Id>();
    if (participacaoIds != null) {
      for (Id participacaoId : participacaoIds) {
        if (participacaoId != null) {
          ids.add(participacaoId);
        }
      }
    }
    if (ids.isEmpty()) {
      throw new MatchServiceException('Selecione ao menos um participante.');
    }
    List<Participacao__c> rows = [
      SELECT Id, Status__c, Partida__c
      FROM Participacao__c
      WHERE Id IN :ids
      WITH USER_MODE
    ];
    if (rows.size() != ids.size()) {
      throw new MatchServiceException('Participação inválida.');
    }
    Id partidaId = rows[0].Partida__c;
    List<Participacao__c> updates = new List<Participacao__c>();
    for (Participacao__c part : rows) {
      if (part.Partida__c != partidaId) {
        throw new MatchServiceException('Participação inválida.');
      }
      if (part.Status__c == PART_CANCELADO) {
        throw new MatchServiceException('Participante já foi removido.');
      }
      updates.add(
        new Participacao__c(Id = part.Id, Status__c = PART_CANCELADO)
      );
    }
    Partida__c partida = queryPartida(partidaId);
    assertPodeAdministrarPartida(partida);
    if (partida.Status__c != ST_ABERTA) {
      throw new MatchServiceException(
        'Só é possível remover participantes em partidas abertas.'
      );
    }
    update as user updates;
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTICIPACAO,
      partida.Grupo__c,
      partida.Id
    );
  }

  public static Participacao__c entrarNaPartida(Id partidaId) {
    Partida__c partida = queryPartida(partidaId);
    assertMembro(partida.Grupo__c);
    if (partida.Status__c != ST_ABERTA) {
      throw new MatchServiceException(
        'Inscrições disponíveis só em partidas abertas.'
      );
    }
    Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    return upsertInscricao(
      partida,
      me.Id,
      'Você já está inscrito nesta partida.'
    );
  }

  private static Participacao__c upsertInscricao(
    Partida__c partida,
    Id jogadorId,
    String alreadyMsg
  ) {
    Id partidaId = partida.Id;
    List<Participacao__c> existentes = [
      SELECT Id, Status__c, Partida__c, Jogador__c
      FROM Participacao__c
      WHERE Partida__c = :partidaId AND Jogador__c = :jogadorId
      WITH USER_MODE
      LIMIT 1
    ];
    if (!existentes.isEmpty()) {
      if (existentes[0].Status__c != PART_CANCELADO) {
        throw new MatchServiceException(alreadyMsg);
      }
      update as user new Participacao__c(
        Id = existentes[0].Id,
        Status__c = PART_INSCRITO
      );
      existentes[0].Status__c = PART_INSCRITO;
      GaleraDaRedeRefreshBus.publish(
        GaleraDaRedeRefreshBus.TIPO_PARTICIPACAO,
        partida.Grupo__c,
        partidaId
      );
      return existentes[0];
    }

    if (partida.MaxJogadores__c != null) {
      Integer ativos = [
        SELECT COUNT()
        FROM Participacao__c
        WHERE Partida__c = :partidaId AND Status__c != :PART_CANCELADO
        WITH USER_MODE
      ];
      if (ativos >= Integer.valueOf(partida.MaxJogadores__c)) {
        throw new MatchServiceException('Partida lotada.');
      }
    }

    Participacao__c nova = new Participacao__c(
      Partida__c = partidaId,
      Jogador__c = jogadorId,
      Status__c = PART_INSCRITO
    );
    insert as user nova;
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTICIPACAO,
      partida.Grupo__c,
      partidaId
    );
    return nova;
  }

  public static void sairDaPartida(Id partidaId) {
    Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    List<Participacao__c> existentes = [
      SELECT Id, Status__c
      FROM Participacao__c
      WHERE Partida__c = :partidaId AND Jogador__c = :me.Id
      WITH USER_MODE
      LIMIT 1
    ];
    if (existentes.isEmpty() || existentes[0].Status__c == PART_CANCELADO) {
      throw new MatchServiceException('Você não está inscrito nesta partida.');
    }
    Partida__c partida = queryPartida(partidaId);
    if (partida.Status__c == ST_ENCERRADA) {
      throw new MatchServiceException('Partida já encerrada.');
    }
    update as user new Participacao__c(
      Id = existentes[0].Id,
      Status__c = PART_CANCELADO
    );
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTICIPACAO,
      partida.Grupo__c,
      partidaId
    );
  }

  public static Participacao__c setPresenca(Id participacaoId, String status) {
    if (
      status != PART_PRESENTE &&
      status != PART_AUSENTE &&
      status != PART_INSCRITO
    ) {
      throw new MatchServiceException('Status de presença inválido.');
    }
    Participacao__c part = [
      SELECT Id, Partida__c, Status__c
      FROM Participacao__c
      WHERE Id = :participacaoId
      WITH USER_MODE
      LIMIT 1
    ];
    Partida__c partida = queryPartida(part.Partida__c);
    assertOrganizador(partida.Grupo__c);
    update as user new Participacao__c(Id = part.Id, Status__c = status);
    part.Status__c = status;
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTICIPACAO,
      partida.Grupo__c,
      partida.Id
    );
    return part;
  }

  private static void assertOrganizador(Id grupoId) {
    if (!GaleraDaRedeGroupService.isCurrentUserOrganizador(grupoId)) {
      throw new MatchServiceException(
        'Apenas organizadores podem administrar partidas deste grupo.'
      );
    }
  }

  private static void assertPodeAdministrarPartida(Partida__c partida) {
    if (partida == null) {
      throw new MatchServiceException('Partida inválida.');
    }
    if (isCurrentUserCriador(partida)) {
      return;
    }
    if (GaleraDaRedeGroupService.isCurrentUserOrganizador(partida.Grupo__c)) {
      return;
    }
    throw new MatchServiceException(
      'Apenas quem criou a partida ou um organizador do grupo pode administrá-la.'
    );
  }

  private static void assertMembro(Id grupoId) {
    if (!GaleraDaRedeGroupService.isCurrentUserMember(grupoId)) {
      throw new MatchServiceException('Você não faz parte deste grupo.');
    }
  }

  private static Partida__c queryPartida(Id partidaId) {
    if (partidaId == null) {
      throw new MatchServiceException('Partida inválida.');
    }
    List<Partida__c> rows = [
      SELECT
        Id,
        Name,
        Grupo__c,
        Grupo__r.Name,
        Local__c,
        DataHora__c,
        DataHoraFim__c,
        Status__c,
        MaxJogadores__c,
        Observacoes__c,
        CriadoPorJogador__c
      FROM Partida__c
      WHERE Id = :partidaId
      WITH SYSTEM_MODE
      LIMIT 1
    ];
    if (rows.isEmpty()) {
      throw new MatchServiceException('Partida inválida.');
    }
    return rows[0];
  }

  private static void assertIntervaloValido(
    Datetime dataHoraInicio,
    Datetime dataHoraFim
  ) {
    if (dataHoraFim == null) {
      throw new MatchServiceException('Informe a hora de fim da partida.');
    }
    if (dataHoraFim.getTime() <= dataHoraInicio.getTime()) {
      throw new MatchServiceException(
        'A hora de fim deve ser depois da hora de início.'
      );
    }
  }

  private static String blankToNull(String value, Integer maxLen) {
    if (value == null) {
      return null;
    }
    String limpa = value.trim();
    if (limpa.length() == 0) {
      return null;
    }
    return limpa.left(maxLen);
  }
}
