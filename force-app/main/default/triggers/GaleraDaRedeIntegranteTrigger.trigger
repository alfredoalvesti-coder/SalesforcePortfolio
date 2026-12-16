trigger GaleraDaRedeIntegranteTrigger on IntegranteTime__c(
  before insert,
  before update,
  after delete
) {
  if (Trigger.isBefore && (Trigger.isInsert || Trigger.isUpdate)) {
    GaleraDaRedeKeySync.syncIntegrante(Trigger.new);
  }
  if (Trigger.isAfter && Trigger.isDelete) {
    // Só acumula IDs; Time/Sorteio fazem o flush no fim do cascade.
    GaleraDaRedeRecycleBinService.enqueue(Trigger.old);
  }
}
