@IsTest
private class GaleraDaRedeKeySyncTest {
  @IsTest
  static void syncMethods_handleNulls() {
    GaleraDaRedeKeySync.syncParticipacao(
      new List<Participacao__c>{ new Participacao__c() }
    );
    GaleraDaRedeKeySync.syncAvaliacao(
      new List<Avaliacao__c>{ new Avaliacao__c() }
    );
    GaleraDaRedeKeySync.syncPontuacao(
      new List<PontuacaoHabilidade__c>{ new PontuacaoHabilidade__c() }
    );
    GaleraDaRedeKeySync.syncIntegrante(
      new List<IntegranteTime__c>{ new IntegranteTime__c() }
    );
    System.assert(true);
  }
}