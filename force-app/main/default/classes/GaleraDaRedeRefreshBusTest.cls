@IsTest
private class GaleraDaRedeRefreshBusTest {
  @IsTest
  static void publish_doesNotThrow() {
    Test.startTest();
    GaleraDaRedeRefreshBus.publish(
      GaleraDaRedeRefreshBus.TIPO_PARTIDA,
      null,
      null
    );
    Test.stopTest();
    System.assert(true, 'Publish should be best-effort');
  }
}