/**
 * Esvazia a lixeira dos objetos de sorteio para liberar Data Storage.
 * emptyRecycleBin não funciona na mesma transação do delete → usa Queueable.
 */
public without sharing class GaleraDaRedeRecycleBinService {
  private static Set<Id> pendingIds = new Set<Id>();
  private static Boolean jobEnqueued = false;
  private static Boolean cascadeFromSorteio = false;
  @TestVisible
  private static Boolean bypassEnqueue = false;

  public static void markCascadeFromSorteio() {
    cascadeFromSorteio = true;
  }

  public static Boolean isCascadeFromSorteio() {
    return cascadeFromSorteio;
  }

  public static void enqueue(List<SObject> rows) {
    if (rows == null || rows.isEmpty()) {
      return;
    }
    for (SObject row : rows) {
      if (row != null && row.Id != null) {
        pendingIds.add(row.Id);
      }
    }
  }

  public static void enqueueIds(Iterable<Id> ids) {
    if (ids == null) {
      return;
    }
    for (Id recordId : ids) {
      if (recordId != null) {
        pendingIds.add(recordId);
      }
    }
  }

  public static void flush() {
    flushFinal();
  }

  /**
   * Agenda um único Queueable com todos os IDs acumulados na transação.
   */
  public static void flushFinal() {
    if (bypassEnqueue || pendingIds.isEmpty() || jobEnqueued) {
      return;
    }
    List<Id> ids = new List<Id>(pendingIds);
    pendingIds.clear();
    jobEnqueued = true;
    if (
      System.isQueueable() ||
      System.isFuture() ||
      System.isBatch() ||
      System.isScheduled()
    ) {
      emptyNow(ids);
      return;
    }
    System.enqueueJob(new PurgeJob(ids));
  }

  public static Integer purgeDeletedDraws() {
    List<Id> ids = new List<Id>();
    for (Sorteio__c row : [
      SELECT Id
      FROM Sorteio__c
      WHERE IsDeleted = TRUE
      LIMIT 10000
      ALL ROWS
    ]) {
      ids.add(row.Id);
    }
    for (Time__c row : [
      SELECT Id
      FROM Time__c
      WHERE IsDeleted = TRUE
      LIMIT 10000
      ALL ROWS
    ]) {
      ids.add(row.Id);
    }
    for (IntegranteTime__c row : [
      SELECT Id
      FROM IntegranteTime__c
      WHERE IsDeleted = TRUE
      LIMIT 10000
      ALL ROWS
    ]) {
      ids.add(row.Id);
    }
    if (ids.isEmpty()) {
      return 0;
    }
    emptyNow(ids);
    return ids.size();
  }

  @TestVisible
  private static void emptyNow(List<Id> ids) {
    if (ids == null || ids.isEmpty()) {
      return;
    }
    Integer chunkSize = 200;
    for (Integer i = 0; i < ids.size(); i += chunkSize) {
      Integer last = Math.min(i + chunkSize, ids.size());
      List<Id> chunk = new List<Id>();
      for (Integer j = i; j < last; j++) {
        chunk.add(ids[j]);
      }
      try {
        Database.emptyRecycleBin(chunk);
      } catch (Exception e) {
        System.debug(
          LoggingLevel.WARN,
          'emptyRecycleBin: ' + e.getMessage()
        );
      }
    }
  }

  public class PurgeJob implements Queueable {
    private List<Id> ids;

    public PurgeJob(List<Id> ids) {
      this.ids = ids == null ? new List<Id>() : ids;
    }

    public void execute(QueueableContext qc) {
      emptyNow(ids);
      purgeDeletedDraws();
    }
  }
}
