/**
 * Controller unificado — partidas, avaliações e sorteio.
 */
public with sharing class GaleraDaRedeMatchHubController {
  public class MatchDto {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String codigo;
    @AuraEnabled
    public Id grupoId;
    @AuraEnabled
    public String grupoName;
    @AuraEnabled
    public String local;
    @AuraEnabled
    public Datetime dataHora;
    @AuraEnabled
    public Datetime dataHoraFim;
    @AuraEnabled
    public String status;
    @AuraEnabled
    public Decimal maxJogadores;
    @AuraEnabled
    public String observacoes;
    @AuraEnabled
    public Boolean isOrganizador;
    @AuraEnabled
    public Boolean isCriador;
    @AuraEnabled
    public Boolean canManage;
    @AuraEnabled
    public Integer ocupacao;
    @AuraEnabled
    public String ocupacaoLabel;
  }

  public class ParticipantDto {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public Id jogadorId;
    @AuraEnabled
    public String apelido;
    @AuraEnabled
    public String nomeCompleto;
    @AuraEnabled
    public String displayName;
    @AuraEnabled
    public String status;
    @AuraEnabled
    public Boolean isMe;
    @AuraEnabled
    public String fotoUrl;
  }

  public class MatchDetailDto {
    @AuraEnabled
    public MatchDto match;
    @AuraEnabled
    public List<ParticipantDto> participants;
    @AuraEnabled
    public DrawDto draw;
  }

  public class MatchPageDto {
    @AuraEnabled
    public List<MatchDto> records;
    @AuraEnabled
    public Integer totalCount;
    @AuraEnabled
    public Integer pageNumber;
    @AuraEnabled
    public Integer pageSize;
    @AuraEnabled
    public Boolean hasMore;
  }

  public class ParticipantPageDto {
    @AuraEnabled
    public List<ParticipantDto> records;
    @AuraEnabled
    public Integer totalCount;
    @AuraEnabled
    public Integer pageNumber;
    @AuraEnabled
    public Integer pageSize;
    @AuraEnabled
    public Boolean hasMore;
  }

  public class MemberPreviewDto {
    @AuraEnabled
    public String initial;
    @AuraEnabled
    public String apelido;
  }

  public class EligibleMemberDto {
    @AuraEnabled
    public Id jogadorId;
    @AuraEnabled
    public String apelido;
    @AuraEnabled
    public String nomeCompleto;
    @AuraEnabled
    public String displayName;
    @AuraEnabled
    public String initial;
  }

  public class MatchHeaderDto {
    @AuraEnabled
    public MatchDto match;
    @AuraEnabled
    public DrawDto draw;
    @AuraEnabled
    public Boolean iAmInscrito;
    @AuraEnabled
    public List<MemberPreviewDto> previewParticipants;
  }

  public class SkillScoreDto {
    @AuraEnabled
    public Id habilidadeId { get; set; }
    @AuraEnabled
    public Integer nota { get; set; }
  }

  public class TeamMemberDto {
    @AuraEnabled
    public Id jogadorId;
    @AuraEnabled
    public String apelido;
    @AuraEnabled
    public String displayName;
    @AuraEnabled
    public String funcao;
    @AuraEnabled
    public String timeName;
    @AuraEnabled
    public Decimal rating;
    @AuraEnabled
    public Boolean ratingProvisional;
    @AuraEnabled
    public Boolean jogaFixoRede;
    @AuraEnabled
    public Boolean cobreRede;
    @AuraEnabled
    public String lado;
    @AuraEnabled
    public String fotoUrl;
  }

  public class DrawTeamDto {
    @AuraEnabled
    public String name;
    @AuraEnabled
    public List<TeamMemberDto> members;
    @AuraEnabled
    public Decimal media;
    @AuraEnabled
    public Integer redeCount;
    @AuraEnabled
    public Integer playerCount;
  }

  public class DrawDto {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String codigo;
    @AuraEnabled
    public String status;
    @AuraEnabled
    public String observacoes;
    @AuraEnabled
    public List<TeamMemberDto> members;
    @AuraEnabled
    public List<DrawTeamDto> teams;
    @AuraEnabled
    public List<TeamMemberDto> reservas;
    @AuraEnabled
    public List<String> alertas;
    @AuraEnabled
    public Integer teamCount;
    @AuraEnabled
    public Integer titularCount;
    @AuraEnabled
    public Integer reservaCount;
    @AuraEnabled
    public Decimal mediaGeral;
    @AuraEnabled
    public Decimal diffMedias;
    @AuraEnabled
    public Integer timesComRede;
  }

  @AuraEnabled
  public static List<MatchDto> listMyMatches() {
    try {
      MatchPageDto page = listMyMatchesPaged(null, null, null, 1, 100);
      return page.records;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static MatchPageDto listMyMatchesPaged(
    Id grupoId,
    String statusFilter,
    String searchTerm,
    Integer pageNumber,
    Integer pageSize
  ) {
    try {
      GaleraDaRedeMatchService.MatchPage page = GaleraDaRedeMatchService.listMinhasPartidasPaged(
        grupoId,
        statusFilter,
        searchTerm,
        pageNumber,
        pageSize
      );
      MatchPageDto dto = new MatchPageDto();
      dto.totalCount = page.totalCount;
      dto.pageNumber = page.pageNumber;
      dto.pageSize = page.pageSize;
      dto.hasMore = page.hasMore;
      dto.records = new List<MatchDto>();
      for (Partida__c p : page.records) {
        Integer ocup = page.ocupacaoByPartida.containsKey(p.Id)
          ? page.ocupacaoByPartida.get(p.Id)
          : 0;
        dto.records.add(toMatchDto(p, ocup));
      }
      return dto;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static MatchHeaderDto getMatchHeader(Id partidaId) {
    try {
      Partida__c partida = GaleraDaRedeMatchService.getPartida(partidaId);
      Map<Id, Integer> ocup = GaleraDaRedeMatchService.countParticipacoesAtivas(
        new Set<Id>{ partidaId }
      );
      MatchHeaderDto dto = new MatchHeaderDto();
      dto.match = toMatchDto(
        partida,
        ocup.containsKey(partidaId) ? ocup.get(partidaId) : 0
      );
      dto.draw = toDrawDto(GaleraDaRedeDrawService.getLatestSorteio(partidaId));
      Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
      dto.iAmInscrito =
        [
          SELECT COUNT()
          FROM Participacao__c
          WHERE
            Partida__c = :partidaId
            AND Jogador__c = :me.Id
            AND Status__c != :GaleraDaRedeMatchService.PART_CANCELADO
          WITH SYSTEM_MODE
        ] > 0;
      dto.previewParticipants = loadParticipantPreviews(partidaId);
      return dto;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static ParticipantPageDto listParticipantsPaged(
    Id partidaId,
    String statusFilter,
    String searchTerm,
    Integer pageNumber,
    Integer pageSize
  ) {
    try {
      GaleraDaRedeMatchService.ParticipantPage page = GaleraDaRedeMatchService.listParticipacoesPaged(
        partidaId,
        statusFilter,
        searchTerm,
        pageNumber,
        pageSize
      );
      Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
      ParticipantPageDto dto = new ParticipantPageDto();
      dto.totalCount = page.totalCount;
      dto.pageNumber = page.pageNumber;
      dto.pageSize = page.pageSize;
      dto.hasMore = page.hasMore;
      dto.records = new List<ParticipantDto>();
      for (Participacao__c part : page.records) {
        dto.records.add(toParticipantDto(part, me.Id));
      }
      return dto;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static MatchDto createMatch(
    Id grupoId,
    String dataHoraIso,
    String local,
    Decimal maxJogadores,
    String observacoes,
    String dataHoraFimIso
  ) {
    try {
      return toMatchDto(
        GaleraDaRedeMatchService.createPartida(
          grupoId,
          parseDataHora(dataHoraIso),
          local,
          maxJogadores,
          observacoes,
          parseDataHora(dataHoraFimIso)
        )
      );
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static MatchDto updateMatch(
    Id partidaId,
    String dataHoraIso,
    String local,
    String observacoes,
    String dataHoraFimIso
  ) {
    try {
      return toMatchDto(
        GaleraDaRedeMatchService.updatePartida(
          partidaId,
          parseDataHora(dataHoraIso),
          local,
          observacoes,
          parseDataHora(dataHoraFimIso)
        )
      );
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void deleteMatch(Id partidaId) {
    try {
      GaleraDaRedeMatchService.excluirPartida(partidaId);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static MatchDetailDto getMatchDetail(Id partidaId) {
    try {
      MatchDetailDto detail = new MatchDetailDto();
      Partida__c partida = GaleraDaRedeMatchService.getPartida(partidaId);
      Map<Id, Integer> ocup = GaleraDaRedeMatchService.countParticipacoesAtivas(
        new Set<Id>{ partidaId }
      );
      detail.match = toMatchDto(
        partida,
        ocup.containsKey(partidaId) ? ocup.get(partidaId) : 0
      );
      detail.participants = new List<ParticipantDto>();
      Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
      for (
        Participacao__c part : GaleraDaRedeMatchService.listParticipacoes(
          partidaId
        )
      ) {
        detail.participants.add(toParticipantDto(part, me.Id));
      }
      detail.draw = toDrawDto(
        GaleraDaRedeDrawService.getLatestSorteio(partidaId)
      );
      return detail;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static MatchDto openMatch(Id partidaId) {
    try {
      return toMatchDto(GaleraDaRedeMatchService.abrirInscricoes(partidaId));
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static MatchDto closeMatch(Id partidaId) {
    try {
      return toMatchDto(GaleraDaRedeMatchService.encerrarPartida(partidaId));
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static MatchDto cancelMatch(Id partidaId) {
    try {
      return toMatchDto(GaleraDaRedeMatchService.cancelarPartida(partidaId));
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void joinMatch(Id partidaId) {
    try {
      GaleraDaRedeMatchService.entrarNaPartida(partidaId);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static List<EligibleMemberDto> listEligibleGroupMembers(
    Id partidaId,
    String searchTerm
  ) {
    try {
      List<EligibleMemberDto> rows = new List<EligibleMemberDto>();
      for (
        GaleraDaRedeMatchService.EligibleMember member : GaleraDaRedeMatchService.listMembrosElegiveis(
          partidaId,
          searchTerm
        )
      ) {
        EligibleMemberDto dto = new EligibleMemberDto();
        dto.jogadorId = member.jogadorId;
        dto.apelido = member.apelido;
        dto.nomeCompleto = member.nomeCompleto;
        dto.displayName = resolveDisplayName(
          member.nomeCompleto,
          member.apelido
        );
        dto.initial = initialFromName(dto.displayName);
        rows.add(dto);
      }
      return rows;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void addParticipant(Id partidaId, Id jogadorId) {
    try {
      GaleraDaRedeMatchService.adicionarParticipante(partidaId, jogadorId);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void removeParticipant(Id participacaoId) {
    try {
      GaleraDaRedeMatchService.removerParticipante(participacaoId);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void addParticipants(Id partidaId, List<Id> jogadorIds) {
    try {
      GaleraDaRedeMatchService.adicionarParticipantes(partidaId, jogadorIds);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void removeParticipants(List<Id> participacaoIds) {
    try {
      GaleraDaRedeMatchService.removerParticipantes(participacaoIds);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void leaveMatch(Id partidaId) {
    try {
      GaleraDaRedeMatchService.sairDaPartida(partidaId);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void setPresence(Id participacaoId, String status) {
    try {
      GaleraDaRedeMatchService.setPresenca(participacaoId, status);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void saveRating(
    Id partidaId,
    Id avaliadoId,
    List<SkillScoreDto> scores
  ) {
    try {
      List<GaleraDaRedeRatingService.SkillScoreInput> inputs = new List<GaleraDaRedeRatingService.SkillScoreInput>();
      if (scores != null) {
        for (SkillScoreDto s : scores) {
          GaleraDaRedeRatingService.SkillScoreInput input = new GaleraDaRedeRatingService.SkillScoreInput();
          input.habilidadeId = s.habilidadeId;
          input.nota = s.nota;
          inputs.add(input);
        }
      }
      GaleraDaRedeRatingService.saveAvaliacao(partidaId, avaliadoId, inputs);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static DrawDto generateDraw(Id partidaId) {
    try {
      return toDrawDto(GaleraDaRedeDrawService.generateDraw(partidaId));
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void clearDraw(Id partidaId) {
    try {
      GaleraDaRedeDrawService.clearDraw(partidaId);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  private static List<MemberPreviewDto> loadParticipantPreviews(Id partidaId) {
    List<MemberPreviewDto> previews = new List<MemberPreviewDto>();
    if (partidaId == null) {
      return previews;
    }
    for (Participacao__c row : [
      SELECT Jogador__r.Apelido__c, Jogador__r.NomeCompleto__c
      FROM Participacao__c
      WHERE
        Partida__c = :partidaId
        AND Status__c != :GaleraDaRedeMatchService.PART_CANCELADO
      WITH SYSTEM_MODE
      ORDER BY CreatedDate ASC
      LIMIT 4
    ]) {
      MemberPreviewDto preview = new MemberPreviewDto();
      preview.apelido = resolveDisplayName(
        row.Jogador__r.NomeCompleto__c,
        row.Jogador__r.Apelido__c
      );
      preview.initial = initialFromName(preview.apelido);
      previews.add(preview);
    }
    return previews;
  }

  private static String initialFromName(String name) {
    if (String.isBlank(name)) {
      return '?';
    }
    return name.trim().substring(0, 1).toUpperCase();
  }

  private static String resolveDisplayName(
    String nomeCompleto,
    String apelido
  ) {
    if (String.isNotBlank(nomeCompleto)) {
      return nomeCompleto.trim();
    }
    if (String.isNotBlank(apelido)) {
      return apelido.trim();
    }
    return 'Jogador';
  }

  private static Datetime parseDataHora(String dataHoraIso) {
    if (String.isBlank(dataHoraIso)) {
      throw new IllegalArgumentException('Informe data e hora da partida.');
    }
    String raw = dataHoraIso.trim();
    try {
      // ISO com Z/offset (vindo do navegador via toISOString).
      if (
        raw.endsWith('Z') ||
        raw.contains('+') ||
        Pattern.compile('.*-\\d{2}:\\d{2}$').matcher(raw).matches() ||
        raw.contains('.')
      ) {
        return (Datetime) JSON.deserialize('"' + raw + '"', Datetime.class);
      }
      // Fallback datetime-local sem fuso: assume America/Sao_Paulo (UTC-3).
      String normalized = raw.replace('T', ' ');
      if (normalized.length() == 16) {
        normalized += ':00';
      }
      List<String> parts = normalized.split('[\\s\\-:]');
      if (parts.size() < 5) {
        throw new IllegalArgumentException(
          'Data e hora inválidas. Use o seletor de data/hora.'
        );
      }
      Integer year = Integer.valueOf(parts[0]);
      Integer month = Integer.valueOf(parts[1]);
      Integer day = Integer.valueOf(parts[2]);
      Integer hour = Integer.valueOf(parts[3]);
      Integer minute = Integer.valueOf(parts[4]);
      Integer second = parts.size() > 5 ? Integer.valueOf(parts[5]) : 0;
      return Datetime.newInstanceGmt(year, month, day, hour, minute, second)
        .addHours(3);
    } catch (IllegalArgumentException e) {
      throw e;
    } catch (Exception e) {
      throw new IllegalArgumentException(
        'Data e hora inválidas. Use o seletor de data/hora.'
      );
    }
  }

  private static MatchDto toMatchDto(Partida__c p) {
    return toMatchDto(p, null);
  }

  private static MatchDto toMatchDto(Partida__c p, Integer ocupacao) {
    MatchDto dto = new MatchDto();
    dto.id = p.Id;
    dto.codigo = p.Name;
    dto.grupoId = p.Grupo__c;
    dto.grupoName = p.Grupo__r != null ? p.Grupo__r.Name : null;
    dto.local = p.Local__c;
    dto.dataHora = p.DataHora__c;
    dto.dataHoraFim = p.DataHoraFim__c;
    dto.status = p.Status__c;
    dto.maxJogadores = p.MaxJogadores__c;
    dto.observacoes = p.Observacoes__c;
    dto.isOrganizador = GaleraDaRedeGroupService.isCurrentUserOrganizador(
      p.Grupo__c
    );
    dto.isCriador = GaleraDaRedeMatchService.isCurrentUserCriador(p);
    dto.canManage = dto.isCriador || dto.isOrganizador;
    dto.ocupacao = ocupacao == null ? 0 : ocupacao;
    if (p.MaxJogadores__c != null) {
      dto.ocupacaoLabel =
        String.valueOf(dto.ocupacao) +
        '/' +
        String.valueOf(Integer.valueOf(p.MaxJogadores__c));
    } else {
      dto.ocupacaoLabel = String.valueOf(dto.ocupacao) + ' inscritos';
    }
    return dto;
  }

  private static ParticipantDto toParticipantDto(
    Participacao__c part,
    Id meId
  ) {
    ParticipantDto dto = new ParticipantDto();
    dto.id = part.Id;
    dto.jogadorId = part.Jogador__c;
    dto.apelido = part.Jogador__r.Apelido__c;
    dto.nomeCompleto = part.Jogador__r.NomeCompleto__c;
    dto.displayName = resolveDisplayName(
      part.Jogador__r.NomeCompleto__c,
      part.Jogador__r.Apelido__c
    );
    dto.status = part.Status__c;
    dto.isMe = part.Jogador__c == meId;
    try {
      dto.fotoUrl = String.isBlank(part.Jogador__r.FotoDocumentId__c)
        ? null
        : GaleraDaRedePlayerService.buildFotoUrl(
            part.Jogador__r.FotoDocumentId__c
          );
    } catch (Exception e) {
      dto.fotoUrl = null;
    }
    return dto;
  }

  private static DrawDto toDrawDto(Sorteio__c sorteio) {
    if (sorteio == null) {
      return null;
    }
    DrawDto dto = new DrawDto();
    dto.id = sorteio.Id;
    dto.codigo = sorteio.Name;
    dto.status = sorteio.Status__c;
    dto.observacoes = sorteio.Observacoes__c;
    dto.members = new List<TeamMemberDto>();
    dto.teams = new List<DrawTeamDto>();
    dto.reservas = new List<TeamMemberDto>();
    dto.alertas = new List<String>();

    List<IntegranteTime__c> integrantes = GaleraDaRedeDrawService.listIntegrantes(
      sorteio.Id
    );
    Set<Id> jogadorIds = new Set<Id>();
    for (IntegranteTime__c i : integrantes) {
      jogadorIds.add(i.Jogador__c);
    }
    for (
      GaleraDaRedeDrawService.PlayerSeed r : GaleraDaRedeDrawService.listReservasForSorteio(
        sorteio.Partida__c,
        sorteio.Id
      )
    ) {
      jogadorIds.add(r.jogadorId);
    }
    Map<Id, Decimal> ratings = GaleraDaRedeRatingService.averageRatingsForPlayers(
      jogadorIds
    );
    Map<Id, Integer> ratingCounts = ratingCountsForPlayers(jogadorIds);

    Map<String, DrawTeamDto> teamsByName = new Map<String, DrawTeamDto>();
    for (IntegranteTime__c i : integrantes) {
      TeamMemberDto m = toDrawMemberDto(
        i.Jogador__c,
        i.Jogador__r.Apelido__c,
        i.Jogador__r.NomeCompleto__c,
        i.Jogador__r.FuncaoPrincipal__c,
        i.Jogador__r.JogaFixoRede__c,
        i.Jogador__r.LadoPreferido__c,
        i.Jogador__r.FotoDocumentId__c,
        i.Time__r.Name,
        ratings,
        ratingCounts
      );
      dto.members.add(m);
      if (!teamsByName.containsKey(m.timeName)) {
        DrawTeamDto team = new DrawTeamDto();
        team.name = m.timeName;
        team.members = new List<TeamMemberDto>();
        teamsByName.put(m.timeName, team);
        dto.teams.add(team);
      }
      teamsByName.get(m.timeName).members.add(m);
    }

    for (DrawTeamDto team : dto.teams) {
      Decimal sum = 0;
      Integer rede = 0;
      for (TeamMemberDto m : team.members) {
        sum += m.rating == null ? 3 : m.rating;
        if (m.jogaFixoRede == true) {
          rede++;
        }
      }
      team.playerCount = team.members.size();
      team.redeCount = rede;
      team.media = team.members.isEmpty()
        ? 0
        : (sum / team.members.size()).setScale(2);
    }

    for (
      GaleraDaRedeDrawService.PlayerSeed r : GaleraDaRedeDrawService.listReservasForSorteio(
        sorteio.Partida__c,
        sorteio.Id
      )
    ) {
      dto.reservas.add(
        toDrawMemberDto(
          r.jogadorId,
          r.apelido,
          r.displayName,
          r.funcaoPrincipal,
          r.jogaFixoRede,
          null,
          r.fotoDocumentId,
          null,
          ratings,
          ratingCounts
        )
      );
    }

    dto.teamCount = dto.teams.size();
    dto.titularCount = dto.members.size();
    dto.reservaCount = dto.reservas.size();
    Decimal mediaSum = 0;
    Decimal minMedia = null;
    Decimal maxMedia = null;
    Integer comRede = 0;
    for (DrawTeamDto team : dto.teams) {
      mediaSum += team.media;
      if (minMedia == null || team.media < minMedia)
        minMedia = team.media;
      if (maxMedia == null || team.media > maxMedia)
        maxMedia = team.media;
      if (team.redeCount != null && team.redeCount > 0) {
        comRede++;
      }
    }
    dto.mediaGeral = dto.teams.isEmpty()
      ? 0
      : (mediaSum / dto.teams.size()).setScale(2);
    dto.diffMedias = (minMedia == null) ? 0 : (maxMedia - minMedia).setScale(2);
    dto.timesComRede = comRede;
    if (dto.teamCount > 0 && comRede < dto.teamCount) {
      dto.alertas.add(
        'Atenção: ' +
          (dto.teamCount - comRede) +
          ' equipe(s) sem jogador fixo na rede.'
      );
    }
    return dto;
  }

  private static TeamMemberDto toDrawMemberDto(
    Id jogadorId,
    String apelido,
    String nomeCompleto,
    String funcaoPrincipal,
    Boolean jogaFixoRede,
    String lado,
    String fotoDocumentId,
    String timeName,
    Map<Id, Decimal> ratings,
    Map<Id, Integer> ratingCounts
  ) {
    TeamMemberDto m = new TeamMemberDto();
    m.jogadorId = jogadorId;
    m.apelido = apelido;
    m.displayName = resolveDisplayName(nomeCompleto, apelido);
    m.funcao = GaleraDaRedePlayerService.labelFuncao(funcaoPrincipal);
    m.timeName = timeName;
    m.jogaFixoRede = jogaFixoRede == true;
    m.cobreRede =
      m.jogaFixoRede ||
      funcaoPrincipal == GaleraDaRedePlayerService.FUNCAO_LEVANTADOR;
    m.lado = lado;
    m.rating = ratings.containsKey(jogadorId) ? ratings.get(jogadorId) : 3;
    Integer count = ratingCounts.containsKey(jogadorId)
      ? ratingCounts.get(jogadorId)
      : 0;
    m.ratingProvisional = count == 0;
    try {
      m.fotoUrl = String.isBlank(fotoDocumentId)
        ? null
        : GaleraDaRedePlayerService.buildFotoUrl(fotoDocumentId);
    } catch (Exception e) {
      m.fotoUrl = null;
    }
    return m;
  }

  private static Map<Id, Integer> ratingCountsForPlayers(Set<Id> jogadorIds) {
    Map<Id, Integer> result = new Map<Id, Integer>();
    if (jogadorIds == null || jogadorIds.isEmpty()) {
      return result;
    }
    for (Id jId : jogadorIds) {
      result.put(jId, 0);
    }
    for (AggregateResult ar : [
      SELECT Avaliacao__r.Avaliado__c jogadorId, COUNT(Id) cnt
      FROM PontuacaoHabilidade__c
      WHERE
        Avaliacao__r.Ativo__c = TRUE
        AND Avaliacao__r.Avaliado__c IN :jogadorIds
      WITH SYSTEM_MODE
      GROUP BY Avaliacao__r.Avaliado__c
    ]) {
      result.put((Id) ar.get('jogadorId'), (Integer) ar.get('cnt'));
    }
    return result;
  }

  private static String safeMessage(Exception e) {
    if (
      e instanceof GaleraDaRedeMatchService.MatchServiceException ||
      e instanceof GaleraDaRedeRatingService.RatingServiceException ||
      e instanceof GaleraDaRedeDrawService.DrawServiceException ||
      e instanceof GaleraDaRedeGroupService.GroupServiceException ||
      e instanceof GaleraDaRedePlayerService.PlayerServiceException
    ) {
      return e.getMessage();
    }
    if (e instanceof AuraHandledException || e instanceof IllegalArgumentException) {
      return e.getMessage();
    }
    if (e instanceof DmlException && String.isNotBlank(e.getDmlMessage(0))) {
      return e.getDmlMessage(0);
    }
    if (String.isNotBlank(e.getMessage())) {
      return e.getMessage();
    }
    return 'Não foi possível concluir a operação. Tente novamente.';
  }
}
