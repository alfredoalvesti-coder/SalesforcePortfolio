/**
 * Sorteio "limpo"/anulado vira hard delete; após delete esvazia a lixeira (async).
 */
public without sharing class GaleraDaRedeSorteioTriggerHandler {
  private static Boolean deletingAnulados = false;

  public static void beforeDelete(List<Sorteio__c> oldRows) {
    GaleraDaRedeRecycleBinService.markCascadeFromSorteio();
    GaleraDaRedeRecycleBinService.enqueue(oldRows);
  }

  public static void afterUpdate(
    List<Sorteio__c> news,
    Map<Id, Sorteio__c> oldMap
  ) {
    if (deletingAnulados || news == null || oldMap == null) {
      return;
    }
    List<Sorteio__c> toDelete = new List<Sorteio__c>();
    for (Sorteio__c row : news) {
      Sorteio__c prior = oldMap.get(row.Id);
      if (
        prior != null &&
        row.Status__c == 'Anulado' &&
        prior.Status__c != 'Anulado'
      ) {
        toDelete.add(new Sorteio__c(Id = row.Id));
      }
    }
    if (toDelete.isEmpty()) {
      return;
    }
    deletingAnulados = true;
    try {
      delete toDelete;
    } finally {
      deletingAnulados = false;
    }
  }

  public static void afterDelete(List<Sorteio__c> oldRows) {
    GaleraDaRedeRecycleBinService.enqueue(oldRows);
    GaleraDaRedeRecycleBinService.flushFinal();
  }
}
