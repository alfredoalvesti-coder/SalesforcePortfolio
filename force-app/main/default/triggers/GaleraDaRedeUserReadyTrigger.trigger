trigger GaleraDaRedeUserReadyTrigger on GaleraDaRedeUserReady__e(after insert) {
  Set<Id> userIds = new Set<Id>();
  for (GaleraDaRedeUserReady__e evt : Trigger.new) {
    if (String.isBlank(evt.UserId__c)) {
      continue;
    }
    try {
      userIds.add(Id.valueOf(evt.UserId__c));
    } catch (Exception e) {
      // Ignora Id inválido no evento.
    }
  }
  if (!userIds.isEmpty()) {
    GaleraDaRedeUserPermsetService.assignJogadorPermsetByIds(userIds);
  }
}