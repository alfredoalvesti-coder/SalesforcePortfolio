trigger GaleraDaRedeJogadorTrigger on Jogador__c(
  before insert,
  before update
) {
  if (Trigger.isBefore && Trigger.isInsert) {
    GaleraDaRedeJogadorTriggerHandler.beforeInsert(Trigger.new);
  }
  if (Trigger.isBefore && Trigger.isUpdate) {
    GaleraDaRedeJogadorTriggerHandler.beforeUpdate(
      Trigger.new,
      Trigger.oldMap
    );
  }
}