@IsTest
private class GaleraDaRedePlayerControllerTest {
  @IsTest
  static void getHomePayload_returnsPlayerAndSkills() {
    GaleraDaRedeHabilidadeSeed.ensureDefaultSkills();

    Test.startTest();
    GaleraDaRedePlayerController.HomePayload payload = GaleraDaRedePlayerController.getHomePayload();
    Test.stopTest();

    System.assertNotEquals(null, payload.player);
    System.assertNotEquals(null, payload.player.id);
    System.assert(String.isNotBlank(payload.player.apelido));
    System.assertEquals(6, payload.skills.size());
  }

  @IsTest
  static void saveProfile_updatesFields() {
    Test.startTest();
    GaleraDaRedePlayerController.PlayerDto dto = GaleraDaRedePlayerController.saveProfile(
      'Netinho',
      'Alfredo Alves',
      'Direito',
      new List<String>{ 'Levantador', 'Ponteiro' },
      'Levantador',
      true
    );
    Test.stopTest();

    System.assertEquals('Netinho', dto.apelido);
    System.assertEquals('Alfredo Alves', dto.nomeCompleto);
    System.assertEquals('Direito', dto.ladoPreferido);
    System.assertEquals(2, dto.funcoes.size());
    System.assertEquals('Levantador', dto.funcaoPrincipal);
    System.assertEquals(true, dto.jogaFixoRede);
  }

  @IsTest
  static void saveProfile_rejectsBlankApelido() {
    Boolean falhou = false;
    try {
      GaleraDaRedePlayerController.saveProfile(
        '  ',
        'Nome',
        'Ambos',
        new List<String>{ 'Ponteiro' },
        'Ponteiro',
        false
      );
    } catch (AuraHandledException e) {
      // Em testes, getMessage() de AuraHandledException costuma ser genérico.
      falhou = true;
    }
    System.assert(falhou, 'Era esperado erro de apelido vazio');
  }

  @IsTest
  static void saveProfile_rejectsMissingFuncao() {
    Boolean falhou = false;
    try {
      GaleraDaRedePlayerController.saveProfile(
        'SemFuncao',
        'Nome',
        'Ambos',
        new List<String>(),
        null,
        false
      );
    } catch (AuraHandledException e) {
      falhou = true;
    }
    System.assert(falhou, 'Era esperado erro de funções vazias');
  }

  @IsTest
  static void saveProfile_rejectsPrincipalForaDaLista() {
    Boolean falhou = false;
    try {
      GaleraDaRedePlayerController.saveProfile(
        'Invalido',
        'Nome',
        'Ambos',
        new List<String>{ 'Libero' },
        'Levantador',
        false
      );
    } catch (AuraHandledException e) {
      falhou = true;
    }
    System.assert(falhou, 'Era esperado erro de função principal incompatível');
  }

  @IsTest
  static void saveFoto_linksContentDocument() {
    GaleraDaRedePlayerService.ensureJogadorForCurrentUser();

    ContentVersion version = new ContentVersion(
      Title = 'FotoTeste',
      PathOnClient = 'foto-teste.jpg',
      VersionData = Blob.valueOf('fake-image-bytes'),
      IsMajorVersion = true
    );
    insert version;

    Id docId = [
      SELECT ContentDocumentId
      FROM ContentVersion
      WHERE Id = :version.Id
    ]
    .ContentDocumentId;

    Test.startTest();
    GaleraDaRedePlayerController.PlayerDto dto = GaleraDaRedePlayerController.saveFoto(
      docId
    );
    Test.stopTest();

    System.assertEquals(String.valueOf(docId), dto.fotoDocumentId);
    System.assertNotEquals(null, dto.fotoUrl, 'fotoUrl deveria ser preenchida');
    System.assert(
      dto.fotoUrl.contains('renditionDownload') ||
        dto.fotoUrl.contains('document/download'),
      dto.fotoUrl
    );
  }
}