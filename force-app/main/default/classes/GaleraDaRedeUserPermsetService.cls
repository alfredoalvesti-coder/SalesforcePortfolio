/**
 * Atribui GaleraDaRede_Jogador a usuários da comunidade.
 * Self-reg roda como Guest (sem Assign Permission Sets): publica Platform Event
 * e o trigger do evento atribui o permset como Automated Process.
 */
public without sharing class GaleraDaRedeUserPermsetService {
  public static final String PERMSET_API_NAME = 'GaleraDaRede_Jogador';
  public static final Set<String> COMMUNITY_USER_TYPES = new Set<String>{
    'CspLitePortal',
    'CustomerSuccess',
    'PowerCustomerSuccess'
  };

  public static void assignJogadorPermsetAsync(List<User> users) {
    if (users == null || users.isEmpty()) {
      return;
    }
    List<GaleraDaRedeUserReady__e> events = new List<GaleraDaRedeUserReady__e>();
    for (User u : users) {
      if (u == null || u.Id == null) {
        continue;
      }
      // Self-reg: UserType às vezes ainda vem nulo no after insert.
      if (
        String.isNotBlank(u.UserType) &&
        !COMMUNITY_USER_TYPES.contains(u.UserType)
      ) {
        continue;
      }
      events.add(new GaleraDaRedeUserReady__e(UserId__c = String.valueOf(u.Id)));
    }
    if (events.isEmpty()) {
      return;
    }
    // API 67+: EventBus.publish padrão é USER_MODE. No self-reg o ator é Guest
    // sem Create no PE → publish falha em silêncio e o user fica sem permset.
    // SYSTEM_MODE publica como Automated Process.
    List<Database.SaveResult> results = EventBus.publishWithAccessLevel(
      events,
      AccessLevel.SYSTEM_MODE
    );
    for (Database.SaveResult sr : results) {
      if (!sr.isSuccess()) {
        for (Database.Error err : sr.getErrors()) {
          System.debug(
            LoggingLevel.ERROR,
            'GaleraDaRede UserReady publish failed: ' + err.getMessage()
          );
        }
      }
    }
  }

  @TestVisible
  private static Boolean ensureRequestedThisTxn = false;

  /**
   * Republica o evento de atribuição do permset (1x por transação).
   * Cobre self-reg sem PSA e login antes do evento ter processado.
   */
  public static void ensureCurrentUserHasJogadorPermset() {
    if (ensureRequestedThisTxn) {
      return;
    }
    Id userId = UserInfo.getUserId();
    if (userId == null || !COMMUNITY_USER_TYPES.contains(UserInfo.getUserType())) {
      return;
    }
    ensureRequestedThisTxn = true;
    assignJogadorPermsetAsync(new List<User>{ new User(Id = userId) });
  }

  public static void assignJogadorPermsetByIds(Set<Id> userIds) {
    if (userIds == null || userIds.isEmpty()) {
      return;
    }

    // Inclui inativos: no self-reg o user pode nascer inativo e depois ativar.
    List<User> communityUsers = [
      SELECT Id, IsActive, UserType, Name, FirstName, ContactId
      FROM User
      WHERE Id IN :userIds AND UserType IN :COMMUNITY_USER_TYPES
    ];
    if (communityUsers.isEmpty()) {
      return;
    }

    List<PermissionSet> permsets = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = :PERMSET_API_NAME
      LIMIT 1
    ];
    if (permsets.isEmpty()) {
      return;
    }
    Id permsetId = permsets[0].Id;

    Set<Id> candidateIds = new Set<Id>();
    for (User u : communityUsers) {
      candidateIds.add(u.Id);
    }

    Set<Id> alreadyAssigned = new Set<Id>();
    for (PermissionSetAssignment psa : [
      SELECT AssigneeId
      FROM PermissionSetAssignment
      WHERE PermissionSetId = :permsetId AND AssigneeId IN :candidateIds
    ]) {
      alreadyAssigned.add(psa.AssigneeId);
    }

    List<PermissionSetAssignment> toInsert = new List<PermissionSetAssignment>();
    for (Id userId : candidateIds) {
      if (alreadyAssigned.contains(userId)) {
        continue;
      }
      toInsert.add(
        new PermissionSetAssignment(
          AssigneeId = userId,
          PermissionSetId = permsetId
        )
      );
    }
    if (!toInsert.isEmpty()) {
      insert toInsert;
    }

    ensureJogadoresForUsers(communityUsers);
  }

  private static void ensureJogadoresForUsers(List<User> communityUsers) {
    if (communityUsers == null || communityUsers.isEmpty()) {
      return;
    }
    Set<Id> userIds = new Set<Id>();
    for (User u : communityUsers) {
      userIds.add(u.Id);
    }
    Set<Id> existing = new Set<Id>();
    for (Jogador__c j : [
      SELECT User__c
      FROM Jogador__c
      WHERE User__c IN :userIds
      WITH SYSTEM_MODE
    ]) {
      existing.add(j.User__c);
    }

    List<Jogador__c> toCreate = new List<Jogador__c>();
    for (User u : communityUsers) {
      if (existing.contains(u.Id)) {
        continue;
      }
      String apelido = String.isNotBlank(u.FirstName)
        ? u.FirstName
        : (String.isNotBlank(u.Name) ? u.Name.left(80) : 'Jogador');
      toCreate.add(
        new Jogador__c(
          Apelido__c = apelido,
          NomeCompleto__c = u.Name,
          User__c = u.Id,
          Contact__c = u.ContactId,
          LadoPreferido__c = 'Ambos',
          Ativo__c = true
        )
      );
    }
    if (!toCreate.isEmpty()) {
      insert as system toCreate;
    }
  }
}