trigger GaleraDaRedeSorteioTrigger on Sorteio__c(
  before delete,
  after update,
  after delete
) {
  if (Trigger.isBefore && Trigger.isDelete) {
    GaleraDaRedeSorteioTriggerHandler.beforeDelete(Trigger.old);
  }
  if (Trigger.isAfter && Trigger.isUpdate) {
    GaleraDaRedeSorteioTriggerHandler.afterUpdate(Trigger.new, Trigger.oldMap);
  }
  if (Trigger.isAfter && Trigger.isDelete) {
    GaleraDaRedeSorteioTriggerHandler.afterDelete(Trigger.old);
  }
}
