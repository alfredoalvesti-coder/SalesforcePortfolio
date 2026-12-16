/**
 * Publica sinais de atualização para a UI GaleraDaRede.
 */
public without sharing class GaleraDaRedeRefreshBus {
  public static final String TIPO_GRUPO = 'Grupo';
  public static final String TIPO_MEMBRO = 'Membro';
  public static final String TIPO_PARTIDA = 'Partida';
  public static final String TIPO_PARTICIPACAO = 'Participacao';
  public static final String TIPO_AVALIACAO = 'Avaliacao';

  public static void publish(String tipo, Id grupoId, Id partidaId) {
    try {
      EventBus.publish(
        new GaleraDaRede_Refresh__e(
          Tipo__c = tipo,
          GrupoId__c = grupoId == null ? null : String.valueOf(grupoId),
          PartidaId__c = partidaId == null ? null : String.valueOf(partidaId)
        )
      );
    } catch (Exception e) {
      // Não bloqueia a operação de negócio se o evento falhar.
    }
  }
}