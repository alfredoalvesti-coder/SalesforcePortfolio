@IsTest
private class GaleraDaRedeGroupControllerTest {
  @TestSetup
  static void assignPermset() {
    PermissionSet ps = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'GaleraDaRede_Jogador'
      LIMIT 1
    ];
    List<PermissionSetAssignment> existing = [
      SELECT Id
      FROM PermissionSetAssignment
      WHERE AssigneeId = :UserInfo.getUserId() AND PermissionSetId = :ps.Id
      LIMIT 1
    ];
    if (existing.isEmpty()) {
      insert new PermissionSetAssignment(
        AssigneeId = UserInfo.getUserId(),
        PermissionSetId = ps.Id
      );
    }
  }

  @IsTest
  static void createAndListGroups_roundTrip() {
    Test.startTest();
    GaleraDaRedeGroupController.GroupSummaryDto created = GaleraDaRedeGroupController.createGroup('Controller Group', 'Detalhe'
    , null);
    List<GaleraDaRedeGroupController.GroupSummaryDto> listagem = GaleraDaRedeGroupController.listMyGroups();
    Test.stopTest();

    System.assertNotEquals(null, created.id);
    System.assertEquals(true, created.isOrganizador);
    System.assert(listagem.size() >= 1);
    GaleraDaRedeGroupController.GroupSummaryDto mine;
    for (GaleraDaRedeGroupController.GroupSummaryDto row : listagem) {
      if (row.id == created.id) {
        mine = row;
        break;
      }
    }
    System.assertNotEquals(null, mine);
    System.assertEquals(true, mine.isMembro);
    System.assertEquals(20, mine.maxMembros);
    System.assertEquals(1, mine.memberCount);
    System.assertNotEquals(null, mine.previewMembers);
    System.assertEquals(1, mine.previewMembers.size());
    System.assert(
      String.isNotBlank(mine.previewMembers[0].initial),
      'Inicial do membro deve vir preenchida'
    );

    GaleraDaRedeGroupController.GroupHeaderDto header = GaleraDaRedeGroupController.getGroupHeader(
      created.id
    );
    System.assertEquals(1, header.memberCount);
    System.assertEquals(true, header.isCriador);
    GaleraDaRedeGroupController.MemberPageDto members = GaleraDaRedeGroupController.listMembersPaged(
      created.id,
      null,
      1,
      12
    );
    System.assertEquals(1, members.totalCount);
    GaleraDaRedeGroupController.deleteGroup(created.id);
    Boolean stillListed = false;
    for (
      GaleraDaRedeGroupController.GroupSummaryDto row : GaleraDaRedeGroupController.listMyGroups()
    ) {
      if (row.id == created.id) {
        stillListed = true;
        break;
      }
    }
    System.assertEquals(
      false,
      stillListed,
      'Grupo excluído não deve listar'
    );
  }

  @IsTest
  static void getGroupDetail_returnsMembers() {
    GaleraDaRedeGroupController.GroupSummaryDto created = GaleraDaRedeGroupController.createGroup('Detalhe', null
    , null);

    Test.startTest();
    GaleraDaRedeGroupController.GroupDetailDto detail = GaleraDaRedeGroupController.getGroupDetail(
      created.id
    );
    Test.stopTest();

    System.assertEquals(created.id, detail.id);
    System.assertEquals(true, detail.isOrganizador);
    System.assertEquals(1, detail.members.size());
    System.assertEquals(true, detail.members[0].isMe);
  }

  @IsTest
  static void joinByCode_rejectsWhenAlreadyMember() {
    GaleraDaRedeGroupController.GroupSummaryDto created = GaleraDaRedeGroupController.createGroup('Join', null
    , null);
    Boolean falhou = false;
    try {
      GaleraDaRedeGroupController.joinByCode(created.codigoConvite);
    } catch (AuraHandledException e) {
      falhou = true;
    }
    System.assert(falhou);
  }

  @IsTest
  static void regenerateInviteCode_viaController() {
    GaleraDaRedeGroupController.GroupSummaryDto created = GaleraDaRedeGroupController.createGroup('Regen', null
    , null);
    String antigo = created.codigoConvite;

    Test.startTest();
    String novo = GaleraDaRedeGroupController.regenerateInviteCode(created.id);
    Test.stopTest();

    System.assertNotEquals(antigo, novo);
  }

  @IsTest
  static void leaveGroup_blocksLastOrganizador() {
    GaleraDaRedeGroupController.GroupSummaryDto created = GaleraDaRedeGroupController.createGroup('Leave', null
    , null);
    Boolean falhou = false;
    try {
      GaleraDaRedeGroupController.leaveGroup(created.id);
    } catch (AuraHandledException e) {
      falhou = true;
    }
    System.assert(falhou);
  }

  @IsTest
  static void createGroup_rejectsBlank() {
    Boolean falhou = false;
    try {
      GaleraDaRedeGroupController.createGroup('', null, null);
    } catch (AuraHandledException e) {
      falhou = true;
    }
    System.assert(falhou);
  }

  @IsTest
  static void setMemberRole_promotesSecondMember() {
    GaleraDaRedeGroupController.GroupSummaryDto created = GaleraDaRedeGroupController.createGroup('Roles', null
    , null);
    Jogador__c outro = insertSecondaryJogador();
    insert new MembroGrupo__c(
      Grupo__c = created.id,
      Jogador__c = outro.Id,
      Papel__c = GaleraDaRedeGroupService.PAPEL_MEMBRO,
      Ativo__c = true
    );

    Id membroId = [
      SELECT Id
      FROM MembroGrupo__c
      WHERE
        Grupo__c = :created.id
        AND Jogador__c = :outro.Id
      LIMIT 1
    ]
    .Id;

    Test.startTest();
    GaleraDaRedeGroupController.MemberDto updated = GaleraDaRedeGroupController.setMemberRole(
      membroId,
      GaleraDaRedeGroupService.PAPEL_ORGANIZADOR
    );
    Test.stopTest();

    System.assertEquals(
      GaleraDaRedeGroupService.PAPEL_ORGANIZADOR,
      updated.papel
    );
    System.assertEquals(false, updated.isMe);
  }

  @IsTest
  static void joinByCode_succeedsForNewMemberViaServicePath() {
    // Cobre join bem-sucedido no controller com usuário corrente
    // saindo e reentrando após ter outro organizador.
    GaleraDaRedeGroupController.GroupSummaryDto created = GaleraDaRedeGroupController.createGroup('Rejoin', null
    , null);
    Jogador__c outro = insertSecondaryJogador();
    insert new MembroGrupo__c(
      Grupo__c = created.id,
      Jogador__c = outro.Id,
      Papel__c = GaleraDaRedeGroupService.PAPEL_ORGANIZADOR,
      Ativo__c = true
    );

    GaleraDaRedeGroupController.leaveGroup(created.id);

    Test.startTest();
    GaleraDaRedeGroupController.GroupSummaryDto rejoined = GaleraDaRedeGroupController.joinByCode(
      created.codigoConvite
    );
    Test.stopTest();

    System.assertEquals(created.id, rejoined.id);
    System.assertEquals(false, rejoined.isOrganizador);
  }

  private static Jogador__c insertSecondaryJogador() {
    User outro = createSecondaryUser();
    Jogador__c jogador = new Jogador__c(
      Apelido__c = 'OutroCtrl',
      NomeCompleto__c = 'Outro Controller',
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
      Alias = 'gdr3',
      Email = 'gdr3' + stamp + '@example.com',
      EmailEncodingKey = 'UTF-8',
      LastName = 'GrupoTres',
      LanguageLocaleKey = 'pt_BR',
      LocaleSidKey = 'pt_BR',
      ProfileId = UserInfo.getProfileId(),
      TimeZoneSidKey = 'America/Sao_Paulo',
      UserName = 'gdr3' + stamp + '@example.com'
    );
    insert u;
    return u;
  }
}