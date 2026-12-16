trigger GaleraDaRedeMembroGrupoTrigger on MembroGrupo__c(
  before insert,
  before update
) {
  if (Trigger.isBefore && Trigger.isInsert) {
    GaleraDaRedeMembroGrupoTriggerHandler.beforeInsert(Trigger.new);
  }
  if (Trigger.isBefore && Trigger.isUpdate) {
    GaleraDaRedeMembroGrupoTriggerHandler.beforeUpdate(Trigger.new);
  }
}