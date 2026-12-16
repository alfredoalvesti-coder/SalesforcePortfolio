/**
 * Controller AuraEnabled — Home e perfil GaleraDaRede.
 */
public with sharing class GaleraDaRedePlayerController {
  public class PlayerDto {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String codigo;
    @AuraEnabled
    public String apelido;
    @AuraEnabled
    public String nomeCompleto;
    @AuraEnabled
    public String ladoPreferido;
    @AuraEnabled
    public List<String> funcoes;
    @AuraEnabled
    public String funcaoPrincipal;
    @AuraEnabled
    public String funcaoPrincipalLabel;
    @AuraEnabled
    public Boolean jogaFixoRede;
    @AuraEnabled
    public Boolean ativo;
    @AuraEnabled
    public String fotoDocumentId;
    @AuraEnabled
    public String fotoUrl;
    @AuraEnabled
    public Decimal mediaGeral;
    @AuraEnabled
    public String mediaGeralLabel;
    @AuraEnabled
    public Integer totalNotas;
    @AuraEnabled
    public Boolean hasScores;
  }

  public class SkillDto {
    @AuraEnabled
    public Id id;
    @AuraEnabled
    public String name;
    @AuraEnabled
    public String codigo;
    @AuraEnabled
    public Integer ordem;
    @AuraEnabled
    public String descricao;
    @AuraEnabled
    public Decimal media;
    @AuraEnabled
    public String mediaLabel;
    @AuraEnabled
    public Boolean hasScore;
  }

  public class HomePayload {
    @AuraEnabled
    public PlayerDto player;
    @AuraEnabled
    public List<SkillDto> skills;
    @AuraEnabled
    public Integer pendingRatingsCount;
  }

  @AuraEnabled
  public static HomePayload getHomePayload() {
    try {
      Jogador__c jogador = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
      Map<Id, Decimal> skillAvg = GaleraDaRedeRatingService.skillAveragesForPlayer(
        jogador.Id
      );
      Integer totalNotas = GaleraDaRedeRatingService.ratingCountForPlayer(
        jogador.Id
      );

      HomePayload payload = new HomePayload();
      payload.player = toPlayerDto(jogador, skillAvg, totalNotas);
      payload.skills = toSkillDtos(
        GaleraDaRedePlayerService.listActiveHabilidades(),
        skillAvg
      );
      payload.pendingRatingsCount = GaleraDaRedeRatingService.countPendentes();
      return payload;
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static PlayerDto saveProfile(
    String apelido,
    String nomeCompleto,
    String ladoPreferido,
    List<String> funcoes,
    String funcaoPrincipal,
    Boolean jogaFixoRede
  ) {
    try {
      return toPlayerDto(
        GaleraDaRedePlayerService.updateCurrentProfile(
          apelido,
          nomeCompleto,
          ladoPreferido,
          funcoes,
          funcaoPrincipal,
          jogaFixoRede
        )
      );
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  @AuraEnabled
  public static PlayerDto saveFoto(Id contentDocumentId) {
    try {
      return toPlayerDto(
        GaleraDaRedePlayerService.setFotoForCurrentUser(contentDocumentId)
      );
    } catch (Exception e) {
      throw new AuraHandledException(safeMessage(e));
    }
  }

  private static PlayerDto toPlayerDto(Jogador__c jogador) {
    return toPlayerDto(jogador, new Map<Id, Decimal>(), 0);
  }

  private static PlayerDto toPlayerDto(
    Jogador__c jogador,
    Map<Id, Decimal> skillAvg,
    Integer totalNotas
  ) {
    PlayerDto dto = new PlayerDto();
    dto.id = jogador.Id;
    dto.codigo = jogador.Name;
    dto.apelido = jogador.Apelido__c;
    dto.nomeCompleto = jogador.NomeCompleto__c;
    dto.ladoPreferido = jogador.LadoPreferido__c;
    dto.funcoes = GaleraDaRedePlayerService.parseFuncoes(jogador.Funcoes__c);
    dto.funcaoPrincipal = jogador.FuncaoPrincipal__c;
    dto.funcaoPrincipalLabel = GaleraDaRedePlayerService.labelFuncao(
      jogador.FuncaoPrincipal__c
    );
    dto.jogaFixoRede = jogador.JogaFixoRede__c == true;
    dto.ativo = jogador.Ativo__c;
    dto.fotoDocumentId = jogador.FotoDocumentId__c;
    dto.fotoUrl = String.isBlank(jogador.FotoDocumentId__c)
      ? null
      : GaleraDaRedePlayerService.buildFotoUrl(jogador.FotoDocumentId__c);
    dto.totalNotas = totalNotas == null ? 0 : totalNotas;
    dto.hasScores = dto.totalNotas > 0;
    if (dto.hasScores && skillAvg != null && !skillAvg.isEmpty()) {
      Decimal soma = 0;
      Integer n = 0;
      for (Decimal m : skillAvg.values()) {
        soma += m;
        n++;
      }
      dto.mediaGeral = n == 0 ? null : (soma / n).setScale(1);
      dto.mediaGeralLabel = dto.mediaGeral == null
        ? null
        : String.valueOf(dto.mediaGeral);
    } else {
      dto.mediaGeral = null;
      dto.mediaGeralLabel = null;
    }
    return dto;
  }

  private static List<SkillDto> toSkillDtos(
    List<Habilidade__c> skills,
    Map<Id, Decimal> skillAvg
  ) {
    List<SkillDto> result = new List<SkillDto>();
    for (Habilidade__c skill : skills) {
      SkillDto dto = new SkillDto();
      dto.id = skill.Id;
      dto.name = skill.Name;
      dto.codigo = skill.Codigo__c;
      dto.ordem = skill.Ordem__c == null
        ? null
        : Integer.valueOf(skill.Ordem__c);
      dto.descricao = skill.Descricao__c;
      if (skillAvg != null && skillAvg.containsKey(skill.Id)) {
        dto.media = skillAvg.get(skill.Id).setScale(1);
        dto.mediaLabel = String.valueOf(dto.media);
        dto.hasScore = true;
      } else {
        dto.media = null;
        dto.mediaLabel = null;
        dto.hasScore = false;
      }
      result.add(dto);
    }
    return result;
  }

  private static String safeMessage(Exception e) {
    if (e instanceof GaleraDaRedePlayerService.PlayerServiceException) {
      return e.getMessage();
    }
    if (e instanceof AuraHandledException) {
      return e.getMessage();
    }
    return 'Não foi possível concluir a operação. Tente novamente.';
  }
}