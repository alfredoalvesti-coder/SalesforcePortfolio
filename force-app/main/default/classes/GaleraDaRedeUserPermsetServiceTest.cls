@IsTest
private class GaleraDaRedeUserPermsetServiceTest {
  @IsTest
  static void assignJogadorPermset_assignsCommunityUser() {
    User communityUser = createCommunityUser('gdru1');

    Test.startTest();
    insert communityUser;
    Test.getEventBus().deliver();
    Test.stopTest();

    List<PermissionSetAssignment> assignments = [
      SELECT Id
      FROM PermissionSetAssignment
      WHERE
        AssigneeId = :communityUser.Id
        AND PermissionSet.Name = :GaleraDaRedeUserPermsetService.PERMSET_API_NAME
    ];
    System.assertEquals(
      1,
      assignments.size(),
      'Usuário comunitário novo deve receber o permset'
    );
    System.assertEquals(
      1,
      [
        SELECT COUNT()
        FROM Jogador__c
        WHERE User__c = :communityUser.Id AND Ativo__c = TRUE
      ],
      'Usuário comunitário novo deve ganhar Jogador__c'
    );
  }

  @IsTest
  static void assignJogadorPermset_isIdempotent() {
    User communityUser = createCommunityUser('gdru2');

    Test.startTest();
    insert communityUser;
    Test.getEventBus().deliver();
    Test.stopTest();

    GaleraDaRedeUserPermsetService.assignJogadorPermsetByIds(
      new Set<Id>{ communityUser.Id }
    );

    System.assertEquals(
      1,
      [
        SELECT COUNT()
        FROM PermissionSetAssignment
        WHERE
          AssigneeId = :communityUser.Id
          AND PermissionSet.Name = :GaleraDaRedeUserPermsetService.PERMSET_API_NAME
      ]
    );
  }

  @IsTest
  static void ensureCurrentUser_publishesWhenMissing() {
    User communityUser = createCommunityUser('gdru3');
    insert communityUser;

    // Remove PSA se o trigger já atribuiu, para forçar o ensure.
    List<PermissionSetAssignment> existing = [
      SELECT Id
      FROM PermissionSetAssignment
      WHERE
        AssigneeId = :communityUser.Id
        AND PermissionSet.Name = :GaleraDaRedeUserPermsetService.PERMSET_API_NAME
    ];
    if (!existing.isEmpty()) {
      delete existing;
    }

    GaleraDaRedeUserPermsetService.ensureRequestedThisTxn = false;
    Test.startTest();
    System.runAs(communityUser) {
      GaleraDaRedeUserPermsetService.ensureCurrentUserHasJogadorPermset();
    }
    Test.getEventBus().deliver();
    Test.stopTest();

    System.assertEquals(
      1,
      [
        SELECT COUNT()
        FROM PermissionSetAssignment
        WHERE
          AssigneeId = :communityUser.Id
          AND PermissionSet.Name = :GaleraDaRedeUserPermsetService.PERMSET_API_NAME
      ],
      'ensure deve republicar e atribuir o permset'
    );
  }

  @IsTest
  static void afterUpdate_reativacaoAtribuiPermset() {
    User communityUser = createCommunityUser('gdru4');
    insert communityUser;
    Test.getEventBus().deliver();

    // Remove PSA e desativa para simular reativação.
    List<PermissionSetAssignment> existing = [
      SELECT Id
      FROM PermissionSetAssignment
      WHERE
        AssigneeId = :communityUser.Id
        AND PermissionSet.Name = :GaleraDaRedeUserPermsetService.PERMSET_API_NAME
    ];
    if (!existing.isEmpty()) {
      delete existing;
    }
    communityUser.IsActive = false;
    update communityUser;

    Test.startTest();
    communityUser.IsActive = true;
    update communityUser;
    Test.getEventBus().deliver();
    Test.stopTest();

    System.assertEquals(
      1,
      [
        SELECT COUNT()
        FROM PermissionSetAssignment
        WHERE
          AssigneeId = :communityUser.Id
          AND PermissionSet.Name = :GaleraDaRedeUserPermsetService.PERMSET_API_NAME
      ],
      'Reativação deve atribuir o permset'
    );
  }

  @IsTest
  static void queueable_andHandler_edges() {
    User created = createCommunityUser('gdru5');
    insert created;
    User communityUser = [
      SELECT Id, IsActive, ContactId, UserType
      FROM User
      WHERE Id = :created.Id
    ];

    Test.startTest();
    GaleraDaRedeUserTriggerHandler.afterInsert(new List<User>());
    GaleraDaRedeUserTriggerHandler.afterInsert(null);
    GaleraDaRedeUserTriggerHandler.afterUpdate(
      new List<User>{ communityUser },
      new Map<Id, User>{
        communityUser.Id => new User(
          Id = communityUser.Id,
          IsActive = false,
          ContactId = null
        )
      }
    );
    System.enqueueJob(
      new GaleraDaRedeUserBootstrapQueueable(new Set<Id>{ communityUser.Id })
    );
    System.enqueueJob(new GaleraDaRedeUserBootstrapQueueable(null));
    EventBus.publish(
      new List<GaleraDaRedeUserReady__e>{
        new GaleraDaRedeUserReady__e(UserId__c = String.valueOf(communityUser.Id)),
        new GaleraDaRedeUserReady__e(UserId__c = 'INVALID_ID_VALUE!!!')
      }
    );
    Test.getEventBus().deliver();
    Test.stopTest();

    System.assert(
      [
        SELECT COUNT()
        FROM PermissionSetAssignment
        WHERE
          AssigneeId = :communityUser.Id
          AND PermissionSet.Name = :GaleraDaRedeUserPermsetService.PERMSET_API_NAME
      ] >= 1
    );
  }

  private static User createCommunityUser(String aliasPrefix) {
    String stamp = String.valueOf(Datetime.now().getTime());
    Account acc = new Account(Name = 'GaleraDaRede Test ' + stamp);
    insert acc;
    Contact contact = new Contact(
      LastName = aliasPrefix,
      AccountId = acc.Id,
      Email = aliasPrefix + stamp + '@example.com'
    );
    insert contact;

    Profile communityProfile = [
      SELECT Id
      FROM Profile
      WHERE Name = 'External Apps Login User'
      LIMIT 1
    ];

    return new User(
      Alias = aliasPrefix.left(8),
      Email = aliasPrefix + stamp + '@example.com',
      EmailEncodingKey = 'UTF-8',
      LastName = aliasPrefix,
      LanguageLocaleKey = 'pt_BR',
      LocaleSidKey = 'pt_BR',
      ProfileId = communityProfile.Id,
      TimeZoneSidKey = 'America/Sao_Paulo',
      UserName = aliasPrefix + stamp + '@example.com',
      ContactId = contact.Id
    );
  }
}