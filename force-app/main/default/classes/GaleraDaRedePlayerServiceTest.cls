@IsTest
private class GaleraDaRedePlayerServiceTest {
  @IsTest
  static void ensureJogadorForCurrentUser_isIdempotent() {
    Test.startTest();
    Jogador__c primeiro = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    Jogador__c segundo = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    Test.stopTest();

    System.assertNotEquals(null, primeiro.Id);
    System.assertEquals(primeiro.Id, segundo.Id);
    System.assertEquals(UserInfo.getUserId(), primeiro.User__c);
    System.assert(String.isNotBlank(primeiro.Apelido__c));

    Integer countJogadores = [
      SELECT COUNT()
      FROM Jogador__c
      WHERE User__c = :UserInfo.getUserId()
    ];
    System.assertEquals(1, countJogadores);
  }

  @IsTest
  static void trigger_blocksDuplicateUserInSameTransaction() {
    Id userId = UserInfo.getUserId();
    Jogador__c base = new Jogador__c(
      Apelido__c = 'Base',
      User__c = userId,
      Ativo__c = true
    );
    insert base;

    Boolean falhou = false;
    try {
      insert new Jogador__c(
        Apelido__c = 'Duplicado',
        User__c = userId,
        Ativo__c = true
      );
    } catch (DmlException e) {
      falhou = true;
      System.assert(
        e.getMessage().contains('jogador') ||
        e.getMessage().contains('DUPLICATE') ||
        e.getMessage().contains('unique'),
        e.getMessage()
      );
    }
    System.assert(falhou, 'Era esperado erro de unicidade de User__c');
  }

  @IsTest
  static void resolveApelido_usesFirstNameWhenPresent() {
    User u = new User(FirstName = 'Ana', LastName = 'Silva');
    System.assertEquals('Ana', GaleraDaRedePlayerService.resolveApelido(u));
    System.assertEquals(
      'Silva',
      GaleraDaRedePlayerService.resolveApelido(new User(LastName = 'Silva'))
    );
    System.assertEquals(
      'Jogador',
      GaleraDaRedePlayerService.resolveApelido(new User())
    );
  }

  @IsTest
  static void trigger_updateKeepsUserKeyAndRejectsNullUser() {
    Jogador__c jogador = new Jogador__c(
      Apelido__c = 'UpdateBase',
      User__c = UserInfo.getUserId(),
      Ativo__c = true
    );
    insert jogador;

    jogador.Apelido__c = 'UpdateOk';
    update jogador;

    Jogador__c atualizado = [
      SELECT Apelido__c, UserKey__c, User__c
      FROM Jogador__c
      WHERE Id = :jogador.Id
    ];
    System.assertEquals('UpdateOk', atualizado.Apelido__c);
    System.assertEquals(String.valueOf(UserInfo.getUserId()), atualizado.UserKey__c);

    Boolean falhou = false;
    try {
      atualizado.User__c = null;
      update atualizado;
    } catch (DmlException e) {
      falhou = true;
      System.assert(
        e.getMessage().contains('usuário') ||
          e.getMessage().contains('usuario'),
        e.getMessage()
      );
    }
    System.assert(falhou, 'Era esperado erro ao limpar User__c');
  }

  @IsTest
  static void ensureJogadorForUser_rejectsNull() {
    Boolean falhou = false;
    try {
      GaleraDaRedePlayerService.ensureJogadorForUser(null);
    } catch (GaleraDaRedePlayerService.PlayerServiceException e) {
      falhou = true;
    }
    System.assert(falhou, 'Era esperado erro para userId nulo');
  }

  @IsTest
  static void updateCurrentProfile_andBuildFotoUrl() {
    GaleraDaRedePlayerService.ensureJogadorForCurrentUser();

    Test.startTest();
    Jogador__c atualizado = GaleraDaRedePlayerService.updateCurrentProfile(
      'Zeca',
      'Jose Silva',
      'Esquerdo',
      new List<String>{ 'Libero', 'Ponteiro' },
      'Libero',
      false
    );
    Test.stopTest();

    System.assertEquals('Zeca', atualizado.Apelido__c);
    System.assertEquals('Jose Silva', atualizado.NomeCompleto__c);
    System.assertEquals('Esquerdo', atualizado.LadoPreferido__c);
    System.assertEquals('Libero', atualizado.FuncaoPrincipal__c);
    System.assert(
      atualizado.Funcoes__c.contains('Libero') &&
        atualizado.Funcoes__c.contains('Ponteiro')
    );
    System.assertEquals(false, atualizado.JogaFixoRede__c);
    System.assertEquals(
      null,
      GaleraDaRedePlayerService.buildFotoUrl(null)
    );
  }

  @IsTest
  static void syncFotoFromExistingContentLink() {
    Jogador__c jogador = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();

    ContentVersion version = new ContentVersion(
      Title = 'FotoSync',
      PathOnClient = 'foto-sync.jpg',
      VersionData = Blob.valueOf('fake-image'),
      IsMajorVersion = true
    );
    insert version;
    Id docId = [
      SELECT ContentDocumentId
      FROM ContentVersion
      WHERE Id = :version.Id
    ]
    .ContentDocumentId;

    insert new ContentDocumentLink(
      ContentDocumentId = docId,
      LinkedEntityId = jogador.Id,
      ShareType = 'V',
      Visibility = 'AllUsers'
    );

    Test.startTest();
    Jogador__c sincronizado = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    String url = GaleraDaRedePlayerService.buildFotoUrl(
      sincronizado.FotoDocumentId__c
    );
    Test.stopTest();

    System.assertEquals(String.valueOf(docId), sincronizado.FotoDocumentId__c);
    System.assertNotEquals(null, url);
    System.assert(url.contains('renditionDownload') || url.contains('download'));
  }
}