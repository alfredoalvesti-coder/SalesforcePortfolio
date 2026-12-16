trigger GaleraDaRedeUserTrigger on User(after insert, after update) {
  if (Trigger.isAfter && Trigger.isInsert) {
    GaleraDaRedeUserTriggerHandler.afterInsert(Trigger.new);
  }
  if (Trigger.isAfter && Trigger.isUpdate) {
    GaleraDaRedeUserTriggerHandler.afterUpdate(Trigger.new, Trigger.oldMap);
  }
}