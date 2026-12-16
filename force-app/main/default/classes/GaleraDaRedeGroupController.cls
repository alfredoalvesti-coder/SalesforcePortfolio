/**
 * Controller AuraEnabled — grupos e organizadores GaleraDaRede.
 */
public with sharing class GaleraDaRedeGroupController {
  public class MemberPreviewDto {
    @AuraEnabled
    public String initial;
    @AuraEnabled
    public String apelido;
  }

  public class GroupSummaryDto {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String name;
    @AuraEnabled
    public String descricao;
    @AuraEnabled
    public String papel;
    @AuraEnabled
    public String codigoConvite;
    @AuraEnabled
    public Boolean isOrganizador;
    @AuraEnabled
    public Boolean isMembro;
    @AuraEnabled
    public Integer memberCount;
    @AuraEnabled
    public Integer maxMembros;
    @AuraEnabled
    public List<MemberPreviewDto> previewMembers;
  }

  public class MemberPageDto {
    @AuraEnabled
    public List<MemberDto> records;
    @AuraEnabled
    public Integer totalCount;
    @AuraEnabled
    public Integer pageNumber;
    @AuraEnabled
    public Integer pageSize;
    @AuraEnabled
    public Boolean hasMore;
  }

  public class GroupHeaderDto {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String name;
    @AuraEnabled
    public String descricao;
    @AuraEnabled
    public String codigoConvite;
    @AuraEnabled
    public Boolean isOrganizador;
    @AuraEnabled
    public Boolean isMembro;
    @AuraEnabled
    public Boolean isCriador;
    @AuraEnabled
    public Integer memberCount;
    @AuraEnabled
    public Integer maxMembros;
  }

  public class MemberDto {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public Id jogadorId;
    @AuraEnabled
    public String apelido;
    @AuraEnabled
    public String nomeCompleto;
    @AuraEnabled
    public String papel;
    @AuraEnabled
    public String fotoUrl;
    @AuraEnabled
    public Boolean isMe;
  }

  public class GroupDetailDto {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String name;
    @AuraEnabled
    public String descricao;
    @AuraEnabled
    public String codigoConvite;
    @AuraEnabled
    public Boolean isOrganizador;
    @AuraEnabled
    public List<MemberDto> members;
  }

  @AuraEnabled(cacheable=false)
  public static List<GroupSummaryDto> listMyGroups() {
    try {
      List<Grupo__c> grupos = GaleraDaRedeGroupService.listActiveGrupos();
      Set<Id> grupoIds = new Set<Id>();
      for (Grupo__c grupo : grupos) {
        grupoIds.add(grupo.Id);
      }
      Map<Id, MembroGrupo__c> minhaMembresia = GaleraDaRedeGroupService.mapMinhaMembresiaByGrupo(
        grupoIds
      );
      Map<Id, Integer> counts = GaleraDaRedeGroupService.countMembrosByGrupo(
        grupoIds
      );
      Map<Id, List<MemberPreviewDto>> previews = loadMemberPreviews(grupoIds);
      List<GroupSummaryDto> result = new List<GroupSummaryDto>();
      for (Grupo__c grupo : grupos) {
        GroupSummaryDto dto = new GroupSummaryDto();
        dto.id = grupo.Id;
        dto.name = grupo.Name;
        dto.descricao = grupo.Descricao__c;
        MembroGrupo__c membro = minhaMembresia.get(grupo.Id);
        dto.isMembro = membro != null;
        dto.papel = membro != null ? membro.Papel__c : null;
        dto.isOrganizador =
          membro != null &&
          membro.Papel__c == GaleraDaRedeGroupService.PAPEL_ORGANIZADOR;
        dto.codigoConvite = dto.isOrganizador ? grupo.CodigoConvite__c : null;
        dto.memberCount = counts.containsKey(grupo.Id) ? counts.get(grupo.Id) : 0;
        dto.maxMembros = GaleraDaRedeGroupService.resolveMaxMembros(
          grupo.MaxMembros__c
        );
        dto.previewMembers = previews.containsKey(grupo.Id)
          ? previews.get(grupo.Id)
          : new List<MemberPreviewDto>();
        result.add(dto);
      }
      return result;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  private static Map<Id, List<MemberPreviewDto>> loadMemberPreviews(
    Set<Id> grupoIds
  ) {
    Map<Id, List<MemberPreviewDto>> byGrupo = new Map<Id, List<MemberPreviewDto>>();
    if (grupoIds == null || grupoIds.isEmpty()) {
      return byGrupo;
    }
    for (Id gId : grupoIds) {
      byGrupo.put(gId, new List<MemberPreviewDto>());
    }
    for (MembroGrupo__c row : [
      SELECT
        Grupo__c,
        Jogador__r.Apelido__c,
        Jogador__r.NomeCompleto__c
      FROM MembroGrupo__c
      WHERE Grupo__c IN :grupoIds AND Ativo__c = TRUE
      WITH SYSTEM_MODE
      ORDER BY CreatedDate ASC
    ]) {
      List<MemberPreviewDto> bucket = byGrupo.get(row.Grupo__c);
      if (bucket == null || bucket.size() >= 4) {
        continue;
      }
      MemberPreviewDto preview = new MemberPreviewDto();
      preview.apelido = String.isNotBlank(row.Jogador__r.Apelido__c)
        ? row.Jogador__r.Apelido__c
        : row.Jogador__r.NomeCompleto__c;
      preview.initial = initialFromName(preview.apelido);
      bucket.add(preview);
    }
    return byGrupo;
  }

  private static String initialFromName(String name) {
    if (String.isBlank(name)) {
      return '?';
    }
    return name.trim().substring(0, 1).toUpperCase();
  }

  @AuraEnabled
  public static GroupHeaderDto getGroupHeader(Id grupoId) {
    try {
      Grupo__c grupo = GaleraDaRedeGroupService.getGrupo(grupoId);
      Boolean isOrg = GaleraDaRedeGroupService.isCurrentUserOrganizador(
        grupoId
      );
      Boolean isMember = GaleraDaRedeGroupService.isCurrentUserMember(grupoId);
      GroupHeaderDto dto = new GroupHeaderDto();
      dto.id = grupo.Id;
      dto.name = grupo.Name;
      dto.descricao = grupo.Descricao__c;
      dto.isOrganizador = isOrg;
      dto.isMembro = isMember;
      dto.isCriador = GaleraDaRedeGroupService.isCurrentUserCriador(grupoId);
      dto.codigoConvite = isOrg ? grupo.CodigoConvite__c : null;
      dto.memberCount = GaleraDaRedeGroupService.countMembrosAtivos(grupoId);
      dto.maxMembros = GaleraDaRedeGroupService.resolveMaxMembros(
        grupo.MaxMembros__c
      );
      return dto;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void deleteGroup(Id grupoId) {
    try {
      GaleraDaRedeGroupService.excluirGrupo(grupoId);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static MemberPageDto listMembersPaged(
    Id grupoId,
    String searchTerm,
    Integer pageNumber,
    Integer pageSize
  ) {
    try {
      GaleraDaRedeGroupService.MemberPage page = GaleraDaRedeGroupService.listMembrosPaged(
        grupoId,
        searchTerm,
        pageNumber,
        pageSize
      );
      Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
      MemberPageDto dto = new MemberPageDto();
      dto.totalCount = page.totalCount;
      dto.pageNumber = page.pageNumber;
      dto.pageSize = page.pageSize;
      dto.hasMore = page.hasMore;
      dto.records = new List<MemberDto>();
      for (MembroGrupo__c membro : page.records) {
        dto.records.add(toMemberDto(membro, me.Id));
      }
      return dto;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static GroupSummaryDto createGroup(
    String nome,
    String descricao,
    Decimal maxMembros
  ) {
    try {
      Grupo__c grupo = GaleraDaRedeGroupService.createGrupo(
        nome,
        descricao,
        maxMembros
      );
      GroupSummaryDto dto = new GroupSummaryDto();
      dto.id = grupo.Id;
      dto.name = grupo.Name;
      dto.descricao = grupo.Descricao__c;
      dto.papel = GaleraDaRedeGroupService.PAPEL_ORGANIZADOR;
      dto.isOrganizador = true;
      dto.isMembro = true;
      dto.codigoConvite = grupo.CodigoConvite__c;
      dto.maxMembros = GaleraDaRedeGroupService.resolveMaxMembros(
        grupo.MaxMembros__c
      );
      dto.memberCount = 1;
      return dto;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static GroupHeaderDto updateGroupMaxMembros(
    Id grupoId,
    Decimal maxMembros
  ) {
    try {
      Grupo__c grupo = GaleraDaRedeGroupService.updateMaxMembros(
        grupoId,
        maxMembros
      );
      return getGroupHeader(grupo.Id);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static GroupSummaryDto joinByCode(String codigo) {
    try {
      MembroGrupo__c membro = GaleraDaRedeGroupService.joinByCodigo(codigo);
      Grupo__c grupo = GaleraDaRedeGroupService.getGrupoForJoin(membro.Grupo__c);
      GroupSummaryDto dto = new GroupSummaryDto();
      dto.id = grupo.Id;
      dto.name = grupo.Name;
      dto.descricao = grupo.Descricao__c;
      dto.papel = membro.Papel__c;
      dto.isOrganizador =
        membro.Papel__c == GaleraDaRedeGroupService.PAPEL_ORGANIZADOR;
      dto.codigoConvite = dto.isOrganizador ? grupo.CodigoConvite__c : null;
      return dto;
    } catch (Exception e) {
      throw auraError(safeMessage(e));
    }
  }

  @AuraEnabled
  public static GroupDetailDto getGroupDetail(Id grupoId) {
    try {
      Grupo__c grupo = GaleraDaRedeGroupService.getGrupo(grupoId);
      Boolean isOrg = GaleraDaRedeGroupService.isCurrentUserOrganizador(
        grupoId
      );
      Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();

      GroupDetailDto detail = new GroupDetailDto();
      detail.id = grupo.Id;
      detail.name = grupo.Name;
      detail.descricao = grupo.Descricao__c;
      detail.isOrganizador = isOrg;
      detail.codigoConvite = isOrg ? grupo.CodigoConvite__c : null;
      detail.members = new List<MemberDto>();

      for (
        MembroGrupo__c membro : GaleraDaRedeGroupService.listMembros(grupoId)
      ) {
        detail.members.add(toMemberDto(membro, me.Id));
      }
      return detail;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void leaveGroup(Id grupoId) {
    try {
      GaleraDaRedeGroupService.leaveGrupo(grupoId);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static MemberDto setMemberRole(Id membroId, String papel) {
    try {
      MembroGrupo__c updated = GaleraDaRedeGroupService.setPapel(
        membroId,
        papel
      );
      MembroGrupo__c full = [
        SELECT
          Id,
          Papel__c,
          Jogador__c,
          Jogador__r.Apelido__c,
          Jogador__r.NomeCompleto__c,
          Jogador__r.FotoDocumentId__c
        FROM MembroGrupo__c
        WHERE Id = :updated.Id
        WITH USER_MODE
        LIMIT 1
      ];
      Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
      MemberDto dto = new MemberDto();
      dto.id = full.Id;
      dto.jogadorId = full.Jogador__c;
      dto.apelido = full.Jogador__r.Apelido__c;
      dto.nomeCompleto = full.Jogador__r.NomeCompleto__c;
      dto.papel = full.Papel__c;
      dto.isMe = full.Jogador__c == me.Id;
      dto.fotoUrl = String.isBlank(full.Jogador__r.FotoDocumentId__c)
        ? null
        : GaleraDaRedePlayerService.buildFotoUrl(
            full.Jogador__r.FotoDocumentId__c
          );
      return dto;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static String regenerateInviteCode(Id grupoId) {
    try {
      return GaleraDaRedeGroupService.regenerateInviteCode(grupoId);
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  private static MemberDto toMemberDto(MembroGrupo__c membro, Id meId) {
    MemberDto dto = new MemberDto();
    dto.id = membro.Id;
    dto.jogadorId = membro.Jogador__c;
    dto.apelido = membro.Jogador__r.Apelido__c;
    dto.nomeCompleto = membro.Jogador__r.NomeCompleto__c;
    dto.papel = membro.Papel__c;
    dto.isMe = membro.Jogador__c == meId;
    dto.fotoUrl = String.isBlank(membro.Jogador__r.FotoDocumentId__c)
      ? null
      : GaleraDaRedePlayerService.buildFotoUrl(
          membro.Jogador__r.FotoDocumentId__c
        );
    return dto;
  }

  private static String safeMessage(Exception e) {
    if (e instanceof GaleraDaRedeGroupService.GroupServiceException) {
      return e.getMessage();
    }
    if (e instanceof GaleraDaRedePlayerService.PlayerServiceException) {
      return e.getMessage();
    }
    if (e instanceof AuraHandledException) {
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

  private static AuraHandledException auraError(String message) {
    AuraHandledException ex = new AuraHandledException(message);
    ex.setMessage(message);
    return ex;
  }
}