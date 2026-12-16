/**
 * Job diário: esvazia a lixeira de Sorteio/Time/Integrante (libera storage).
 * Agendar uma vez: System.schedule('Galera Recycle Bin', '0 0 3 * * ?', new GaleraDaRedeRecycleBinCleanupSched());
 */
public without sharing class GaleraDaRedeRecycleBinCleanupSched implements Schedulable {
  public void execute(SchedulableContext sc) {
    GaleraDaRedeRecycleBinService.purgeDeletedDraws();
  }
}
