trigger GaleraDaRedeParticipacaoTrigger on Participacao__c(
  before insert,
  before update
) {
  GaleraDaRedeKeySync.syncParticipacao(Trigger.new);
}