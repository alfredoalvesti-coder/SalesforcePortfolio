trigger GaleraDaRedeTimeTrigger on Time__c(after delete) {
  GaleraDaRedeRecycleBinService.enqueue(Trigger.old);
  // No cascade a partir do Sorteio, o flush fica para o after delete do Sorteio.
  if (!GaleraDaRedeRecycleBinService.isCascadeFromSorteio()) {
    GaleraDaRedeRecycleBinService.flushFinal();
  }
}
