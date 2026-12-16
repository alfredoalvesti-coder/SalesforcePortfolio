@IsTest
private class GaleraDaRedeGroupServiceTest {
  @TestSetup
  static void assignPermset() {
    assignJogadorPermset(UserInfo.getUserId());
  }

  @IsTest
  static void createGrupo_makesCreatorOrganizador() {
    Test.startTest();
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo(
      'Rede da Praia',
      'Grupo de vôlei'
    );
    Test.stopTest();

    System.assertNotEquals(null, grupo.Id);
    System.assertEquals('Rede da Praia', grupo.Name);
    System.assert(String.isNotBlank(grupo.CodigoConvite__c));
    System.assertEquals(
      true,
      GaleraDaRedeGroupService.isCurrentUserOrganizador(grupo.Id)
    );

    List<MembroGrupo__c> membros = GaleraDaRedeGroupService.listMembros(
      grupo.Id
    );
    System.assertEquals(1, membros.size());
    System.assertEquals(
      GaleraDaRedeGroupService.PAPEL_ORGANIZADOR,
      membros[0].Papel__c
    );
  }

  @IsTest
  static void createGrupo_rejectsBlankName() {
    Boolean falhou = false;
    try {
      GaleraDaRedeGroupService.createGrupo('  ', null);
    } catch (GaleraDaRedeGroupService.GroupServiceException e) {
      falhou = true;
      System.assert(e.getMessage().contains('nome'));
    }
    System.assert(falhou, 'Era esperado erro de nome vazio');
  }

  @IsTest
  static void createGrupo_rejectsLongName() {
    Boolean falhou = false;
    String longo = 'XXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXXX';
    try {
      GaleraDaRedeGroupService.createGrupo(longo, null);
    } catch (GaleraDaRedeGroupService.GroupServiceException e) {
      falhou = true;
    }
    System.assert(falhou);
  }

  @IsTest
  static void joinByCodigo_validations() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Time A', null);
    String codigo = grupo.CodigoConvite__c;

    Boolean jaMembro = false;
    try {
      GaleraDaRedeGroupService.joinByCodigo(codigo);
    } catch (GaleraDaRedeGroupService.GroupServiceException e) {
      jaMembro = e.getMessage().contains('já faz parte');
    }
    System.assert(jaMembro);

    Boolean invalido = false;
    try {
      GaleraDaRedeGroupService.joinByCodigo('ZZZZZZZZ');
    } catch (GaleraDaRedeGroupService.GroupServiceException e) {
      invalido = true;
    }
    System.assert(invalido);

    Boolean vazio = false;
    try {
      GaleraDaRedeGroupService.joinByCodigo('  ');
    } catch (GaleraDaRedeGroupService.GroupServiceException e) {
      vazio = true;
    }
    System.assert(vazio);

    System.assertEquals(
      codigo,
      GaleraDaRedeGroupService.sanitizeInviteCode('  ' + codigo.toLowerCase() + ' ')
    );
  }

  @IsTest
  static void joinByCodigo_otherUserJoinsByInvite() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Convite Cross', null);
    String codigo = grupo.CodigoConvite__c;
    User outroUser = createSecondaryUser();
    // Permset (setup) separado do DML de Jogador (non-setup).
    System.runAs(new User(Id = UserInfo.getUserId())) {
      assignJogadorPermset(outroUser.Id);
    }
    insert new Jogador__c(
      Apelido__c = 'Convidado',
      NomeCompleto__c = 'Convidado Cross',
      User__c = outroUser.Id,
      LadoPreferido__c = 'Ambos',
      Ativo__c = true
    );

    Test.startTest();
    System.runAs(outroUser) {
      MembroGrupo__c membro = GaleraDaRedeGroupService.joinByCodigo(codigo);
      System.assertEquals(grupo.Id, membro.Grupo__c);
      System.assertEquals(true, membro.Ativo__c);
      System.assertEquals(
        GaleraDaRedeGroupService.PAPEL_MEMBRO,
        membro.Papel__c
      );
      System.assertEquals(
        1,
        GaleraDaRedeGroupService.listMinhasMembresias().size()
      );
    }
    Test.stopTest();
  }

  @IsTest
  static void secondMember_promoteDemoteLeaveAndRejoin() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Dupla', 'desc');
    String codigo = grupo.CodigoConvite__c;
    Jogador__c outro = insertSecondaryJogador();

    insert new MembroGrupo__c(
      Grupo__c = grupo.Id,
      Jogador__c = outro.Id,
      Papel__c = GaleraDaRedeGroupService.PAPEL_MEMBRO,
      Ativo__c = true
    );

    MembroGrupo__c membroOutro = [
      SELECT Id, Papel__c, Ativo__c, Grupo__c, Jogador__c
      FROM MembroGrupo__c
      WHERE Grupo__c = :grupo.Id AND Jogador__c = :outro.Id
      LIMIT 1
    ];

    Test.startTest();
    MembroGrupo__c promovido = GaleraDaRedeGroupService.setPapel(
      membroOutro.Id,
      GaleraDaRedeGroupService.PAPEL_ORGANIZADOR
    );
    System.assertEquals(
      GaleraDaRedeGroupService.PAPEL_ORGANIZADOR,
      promovido.Papel__c
    );

    MembroGrupo__c rebaixado = GaleraDaRedeGroupService.setPapel(
      membroOutro.Id,
      GaleraDaRedeGroupService.PAPEL_MEMBRO
    );
    System.assertEquals(
      GaleraDaRedeGroupService.PAPEL_MEMBRO,
      rebaixado.Papel__c
    );

    // Cobertura beforeUpdate do trigger.
    rebaixado.Ativo__c = true;
    update rebaixado;

    GaleraDaRedeGroupService.setPapel(
      membroOutro.Id,
      GaleraDaRedeGroupService.PAPEL_ORGANIZADOR
    );
    GaleraDaRedeGroupService.leaveGrupo(grupo.Id);
    Test.stopTest();

    List<MembroGrupo__c> minhas = [
      SELECT Ativo__c
      FROM MembroGrupo__c
      WHERE
        Grupo__c = :grupo.Id
        AND Jogador__r.User__c = :UserInfo.getUserId()
    ];
    System.assertEquals(false, minhas[0].Ativo__c);

    MembroGrupo__c reativado = GaleraDaRedeGroupService.joinByCodigo(codigo);
    System.assertEquals(true, reativado.Ativo__c);
    System.assertEquals(
      GaleraDaRedeGroupService.PAPEL_MEMBRO,
      reativado.Papel__c
    );
  }

  @IsTest
  static void setPapel_rejectsInvalidAndLastOrganizador() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Solo', null);
    MembroGrupo__c eu = [
      SELECT Id
      FROM MembroGrupo__c
      WHERE Grupo__c = :grupo.Id
      LIMIT 1
    ];

    Boolean papelInvalido = false;
    try {
      GaleraDaRedeGroupService.setPapel(eu.Id, 'Capitao');
    } catch (GaleraDaRedeGroupService.GroupServiceException e) {
      papelInvalido = true;
    }
    System.assert(papelInvalido);

    Boolean ultimoOrg = false;
    try {
      GaleraDaRedeGroupService.setPapel(
        eu.Id,
        GaleraDaRedeGroupService.PAPEL_MEMBRO
      );
    } catch (GaleraDaRedeGroupService.GroupServiceException e) {
      ultimoOrg = true;
    }
    System.assert(ultimoOrg);

    Boolean membroInvalido = false;
    try {
      GaleraDaRedeGroupService.setPapel(
        null,
        GaleraDaRedeGroupService.PAPEL_MEMBRO
      );
    } catch (GaleraDaRedeGroupService.GroupServiceException e) {
      membroInvalido = true;
    }
    System.assert(membroInvalido);
  }

  @IsTest
  static void leaveGrupo_blocksLastOrganizador() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Solo Org', null);
    Boolean falhou = false;
    try {
      GaleraDaRedeGroupService.leaveGrupo(grupo.Id);
    } catch (GaleraDaRedeGroupService.GroupServiceException e) {
      falhou = true;
    }
    System.assert(falhou, 'Último organizador não deve sair');
  }

  @IsTest
  static void maxMembros_createUpdateAndCapacity() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Capacidade', null, 2);
    System.assertEquals(2, Integer.valueOf(grupo.MaxMembros__c));

    Grupo__c updated = GaleraDaRedeGroupService.updateMaxMembros(grupo.Id, 3);
    System.assertEquals(3, Integer.valueOf(updated.MaxMembros__c));

    Boolean baixoDemais = false;
    try {
      GaleraDaRedeGroupService.updateMaxMembros(grupo.Id, 0);
    } catch (GaleraDaRedeGroupService.GroupServiceException e) {
      baixoDemais = true;
    }
    System.assert(baixoDemais);

    Jogador__c j2 = insertSecondaryJogador();
    insert new MembroGrupo__c(
      Grupo__c = grupo.Id,
      Jogador__c = j2.Id,
      Papel__c = GaleraDaRedeGroupService.PAPEL_MEMBRO,
      Ativo__c = true
    );
    GaleraDaRedeGroupService.updateMaxMembros(grupo.Id, 2);

    User u3 = createSecondaryUser();
    System.runAs(new User(Id = UserInfo.getUserId())) {
      assignJogadorPermset(u3.Id);
    }
    insert new Jogador__c(
      Apelido__c = 'Terceiro',
      NomeCompleto__c = 'Terceiro Cap',
      User__c = u3.Id,
      LadoPreferido__c = 'Ambos',
      Ativo__c = true
    );

    System.runAs(u3) {
      Boolean cheio = false;
      try {
        GaleraDaRedeGroupService.joinByCodigo(grupo.CodigoConvite__c);
      } catch (GaleraDaRedeGroupService.GroupServiceException e) {
        cheio = e.getMessage().contains('cheio');
      }
      System.assert(cheio, 'Grupo com 2/2 não deve aceitar novo membro');
    }
  }

  @IsTest
  static void regenerateInviteCode_changesCode() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Convite', null);
    String antigo = grupo.CodigoConvite__c;

    Test.startTest();
    String novo = GaleraDaRedeGroupService.regenerateInviteCode(grupo.Id);
    Test.stopTest();

    System.assertNotEquals(antigo, novo);
    System.assertEquals(8, novo.length());
    System.assertEquals(
      grupo.Id,
      GaleraDaRedeGroupService.getGrupo(grupo.Id).Id
    );
  }

  @IsTest
  static void listMinhasMembresias_returnsCreated() {
    GaleraDaRedeGroupService.createGrupo('Lista', 'desc');
    List<MembroGrupo__c> listagem = GaleraDaRedeGroupService.listMinhasMembresias();
    System.assertEquals(1, listagem.size());
    System.assertEquals('Lista', listagem[0].Grupo__r.Name);
  }

  @IsTest
  static void isCurrentUserOrganizador_falseWhenOutside() {
    System.assertEquals(
      false,
      GaleraDaRedeGroupService.isCurrentUserOrganizador('001000000000000AAA')
    );
  }

  @IsTest
  static void triggerHandler_coversNullKeys() {
    GaleraDaRedeMembroGrupoTriggerHandler.beforeInsert(
      new List<MembroGrupo__c>{ new MembroGrupo__c() }
    );
    GaleraDaRedeMembroGrupoTriggerHandler.beforeUpdate(
      new List<MembroGrupo__c>{ new MembroGrupo__c() }
    );
  }

  private static void assignJogadorPermset(Id userId) {
    PermissionSet ps = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'GaleraDaRede_Jogador'
      LIMIT 1
    ];
    List<PermissionSetAssignment> existing = [
      SELECT Id
      FROM PermissionSetAssignment
      WHERE AssigneeId = :userId AND PermissionSetId = :ps.Id
      LIMIT 1
    ];
    if (existing.isEmpty()) {
      insert new PermissionSetAssignment(
        AssigneeId = userId,
        PermissionSetId = ps.Id
      );
    }
  }

  private static Jogador__c insertSecondaryJogador() {
    User outro = createSecondaryUser();
    Jogador__c jogador = new Jogador__c(
      Apelido__c = 'Outro',
      NomeCompleto__c = 'Outro Jogador',
      User__c = outro.Id,
      LadoPreferido__c = 'Ambos',
      Ativo__c = true
    );
    insert jogador;
    return jogador;
  }

  private static User createSecondaryUser() {
    String stamp = String.valueOf(Datetime.now().getTime());
    User u = new User(
      Alias = 'gdr2',
      Email = 'gdr2' + stamp + '@example.com',
      EmailEncodingKey = 'UTF-8',
      LastName = 'GrupoDois',
      LanguageLocaleKey = 'pt_BR',
      LocaleSidKey = 'pt_BR',
      ProfileId = UserInfo.getProfileId(),
      TimeZoneSidKey = 'America/Sao_Paulo',
      UserName = 'gdr2' + stamp + '@example.com'
    );
    insert u;
    return u;
  }
}