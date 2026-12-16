trigger GaleraDaRedeAvaliacaoTrigger on Avaliacao__c(before insert, before update) {
  GaleraDaRedeKeySync.syncAvaliacao(Trigger.new);
}