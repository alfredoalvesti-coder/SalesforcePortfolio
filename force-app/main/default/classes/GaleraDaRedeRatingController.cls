/**
 * Controller AuraEnabled — avaliações livres GaleraDaRede.
 */
public with sharing class GaleraDaRedeRatingController {
  public class SkillScoreDto {
    @AuraEnabled
    public Id habilidadeId { get; set; }
    @AuraEnabled
    public Integer nota { get; set; }
  }

  @AuraEnabled(cacheable=true)
  public static Integer countPending() {
    try {
      return GaleraDaRedeRatingService.countPendentes();
    } catch (Exception e) {
      throw auraError(safeMessage(e));
    }
  }

  @AuraEnabled
  public static GaleraDaRedeRatingService.PlayerPageDto listPlayersPaged(
    String searchTerm,
    String filterStatus,
    Integer pageNumber,
    Integer pageSize
  ) {
    try {
      return GaleraDaRedeRatingService.listJogadoresParaAvaliarPaged(
        searchTerm,
        filterStatus,
        pageNumber,
        pageSize
      );
    } catch (Exception e) {
      throw auraError(safeMessage(e));
    }
  }

  @AuraEnabled
  public static List<GaleraDaRedeRatingService.PlayerRateDto> listPlayers() {
    try {
      return GaleraDaRedeRatingService.listJogadoresParaAvaliar();
    } catch (Exception e) {
      throw auraError(safeMessage(e));
    }
  }

  @AuraEnabled
  public static void savePeerRating(Id avaliadoId, List<SkillScoreDto> scores) {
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
      GaleraDaRedeRatingService.saveAvaliacaoLivre(avaliadoId, inputs);
    } catch (Exception e) {
      throw auraError(safeMessage(e));
    }
  }

  private static String safeMessage(Exception e) {
    if (e instanceof GaleraDaRedeRatingService.RatingServiceException) {
      return e.getMessage();
    }
    if (e instanceof GaleraDaRedePlayerService.PlayerServiceException) {
      return e.getMessage();
    }
    if (e instanceof AuraHandledException) {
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