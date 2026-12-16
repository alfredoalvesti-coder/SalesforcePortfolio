/**
 * Sincroniza chaves externas compostas usadas nos objetos GaleraDaRede.
 */
public with sharing class GaleraDaRedeKeySync {
  public static void syncParticipacao(List<Participacao__c> rows) {
    for (Participacao__c row : rows) {
      row.PartidaJogadorKey__c = composite(row.Partida__c, row.Jogador__c);
    }
  }

  public static void syncAvaliacao(List<Avaliacao__c> rows) {
    for (Avaliacao__c row : rows) {
      if (row.Avaliador__c == null || row.Avaliado__c == null) {
        row.AvaliacaoKey__c = null;
        continue;
      }
      // Peer livre: Avaliador+Avaliado. Legado com partida mantém chave antiga.
      if (row.Partida__c != null) {
        row.AvaliacaoKey__c =
          String.valueOf(row.Partida__c) +
          '_' +
          String.valueOf(row.Avaliador__c) +
          '_' +
          String.valueOf(row.Avaliado__c);
      } else {
        row.AvaliacaoKey__c =
          'PEER_' +
          String.valueOf(row.Avaliador__c) +
          '_' +
          String.valueOf(row.Avaliado__c);
      }
    }
  }

  public static void syncPontuacao(List<PontuacaoHabilidade__c> rows) {
    for (PontuacaoHabilidade__c row : rows) {
      row.PontuacaoKey__c = composite(row.Avaliacao__c, row.Habilidade__c);
    }
  }

  public static void syncIntegrante(List<IntegranteTime__c> rows) {
    for (IntegranteTime__c row : rows) {
      row.TimeJogadorKey__c = composite(row.Time__c, row.Jogador__c);
    }
  }

  private static String composite(Id leftId, Id rightId) {
    if (leftId == null || rightId == null) {
      return null;
    }
    return String.valueOf(leftId) + '_' + String.valueOf(rightId);
  }
}