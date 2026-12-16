@IsTest
private class GaleraDaRedeHabilidadeSeedTest {
  @IsTest
  static void ensureDefaultSkills_createsSixAndIsIdempotent() {
    Test.startTest();
    List<Habilidade__c> primeira = GaleraDaRedeHabilidadeSeed.ensureDefaultSkills();
    List<Habilidade__c> segunda = GaleraDaRedeHabilidadeSeed.ensureDefaultSkills();
    Test.stopTest();

    System.assertEquals(6, primeira.size());
    System.assertEquals(6, segunda.size());
    System.assertEquals(
      6,
      [SELECT COUNT() FROM Habilidade__c WHERE Ativo__c = TRUE]
    );

    Set<String> codigos = new Set<String>();
    for (Habilidade__c h : primeira) {
      codigos.add(h.Codigo__c);
    }
    System.assert(
      codigos.containsAll(
        new Set<String>{
          'SAQUE',
          'RECEPCAO',
          'LEVANTAMENTO',
          'ATAQUE',
          'BLOQUEIO',
          'DEFESA'
        }
      )
    );
  }
}