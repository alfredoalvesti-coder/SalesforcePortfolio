trigger GaleraDaRedePontuacaoTrigger on PontuacaoHabilidade__c(
  before insert,
  before update
) {
  GaleraDaRedeKeySync.syncPontuacao(Trigger.new);
}