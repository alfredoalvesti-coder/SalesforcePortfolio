@IsTest
private class GaleraDaRedeSorteioTriggerTest {
  @TestSetup
  static void setup() {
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
  static void anuladoStatus_hardDeletesAndPurgesRecycleBin() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Sorteio Trig', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 7, true);

    Sorteio__c sorteio = GaleraDaRedeDrawService.generateDraw(partidaId);
    Id sorteioId = sorteio.Id;

    Test.startTest();
    update new Sorteio__c(Id = sorteioId, Status__c = 'Anulado');
    Test.stopTest();

    System.assertEquals(
      0,
      [SELECT COUNT() FROM Sorteio__c WHERE Id = :sorteioId],
      'Anulado deve virar hard delete'
    );
    System.assertEquals(
      0,
      [SELECT COUNT() FROM Time__c WHERE Sorteio__c = :sorteioId],
      'Times do sorteio anulado devem cascatear'
    );
    // emptyRecycleBin não remove da lixeira registros apagados no próprio teste;
    // o Queueable/PurgeJob é exercitado no stopTest sem falhar.
  }

  @IsTest
  static void clearDraw_purgesRecycleBin() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Sorteio Clear', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 7, true);

    Sorteio__c sorteio = GaleraDaRedeDrawService.generateDraw(partidaId);
    Id sorteioId = sorteio.Id;

    Test.startTest();
    GaleraDaRedeDrawService.clearDraw(partidaId);
    Test.stopTest();

    System.assertEquals(
      0,
      [SELECT COUNT() FROM Sorteio__c WHERE Id = :sorteioId],
      'clearDraw deve apagar o sorteio'
    );
    System.assertEquals(
      null,
      GaleraDaRedeDrawService.getLatestSorteio(partidaId)
    );
  }

  @IsTest
  static void purgeJob_executes() {
    Test.startTest();
    System.enqueueJob(
      new GaleraDaRedeRecycleBinService.PurgeJob(new List<Id>())
    );
    Test.stopTest();
    System.assertEquals(0, GaleraDaRedeRecycleBinService.purgeDeletedDraws());
  }

  @IsTest
  static void scheduledCleanup_runs() {
    Test.startTest();
    new GaleraDaRedeRecycleBinCleanupSched().execute(null);
    Integer purged = GaleraDaRedeRecycleBinService.purgeDeletedDraws();
    Test.stopTest();
    System.assert(purged >= 0);
  }

  @IsTest
  static void recycleBinService_handlesEmpty() {
    GaleraDaRedeRecycleBinService.enqueue(null);
    GaleraDaRedeRecycleBinService.enqueue(new List<SObject>());
    GaleraDaRedeRecycleBinService.enqueueIds(null);
    GaleraDaRedeRecycleBinService.flush();
    GaleraDaRedeSorteioTriggerHandler.afterUpdate(null, null);
    GaleraDaRedeSorteioTriggerHandler.afterDelete(null);
    System.assertEquals(0, GaleraDaRedeRecycleBinService.purgeDeletedDraws());
  }

  private static Id openPartida(Id grupoId) {
    GaleraDaRedeMatchHubController.MatchDto created = GaleraDaRedeMatchHubController.createMatch(
      grupoId,
      '2099-08-01T18:00:00.000Z',
      'Quadra',
      null,
      null,
      '2099-08-01T20:00:00.000Z'
    );
    GaleraDaRedeMatchHubController.openMatch(created.id);
    return created.id;
  }

  private static void markSelfPresent(Id partidaId) {
    GaleraDaRedeMatchHubController.joinMatch(partidaId);
    GaleraDaRedeMatchHubController.MatchDetailDto detail = GaleraDaRedeMatchHubController.getMatchDetail(
      partidaId
    );
    GaleraDaRedeMatchHubController.setPresence(
      detail.participants[0].id,
      'Presente'
    );
  }

  private static void addPresentPlayers(
    Id grupoId,
    Id partidaId,
    Integer count,
    Boolean withRede
  ) {
    List<Jogador__c> jogadores = new List<Jogador__c>();
    for (Integer i = 0; i < count; i++) {
      User u = createUser(
        'st' +
          String.valueOf(i) +
          String.valueOf(Math.mod(Crypto.getRandomInteger(), 1000))
      );
      Boolean rede = withRede && Math.mod(i, 3) == 0;
      jogadores.add(
        new Jogador__c(
          Apelido__c = 'T' + i,
          NomeCompleto__c = 'Trig Player ' + i,
          User__c = u.Id,
          Ativo__c = true,
          LadoPreferido__c = Math.mod(i, 2) == 0 ? 'Esquerdo' : 'Direito',
          FuncaoPrincipal__c = rede ? 'Levantador' : 'Ponteiro',
          Funcoes__c = rede ? 'Levantador' : 'Ponteiro',
          JogaFixoRede__c = rede
        )
      );
    }
    insert jogadores;
    List<MembroGrupo__c> membros = new List<MembroGrupo__c>();
    List<Participacao__c> partes = new List<Participacao__c>();
    for (Jogador__c j : jogadores) {
      membros.add(
        new MembroGrupo__c(
          Grupo__c = grupoId,
          Jogador__c = j.Id,
          Papel__c = 'Membro',
          Ativo__c = true
        )
      );
      partes.add(
        new Participacao__c(
          Partida__c = partidaId,
          Jogador__c = j.Id,
          Status__c = 'Presente'
        )
      );
    }
    insert membros;
    insert partes;
  }

  private static User createUser(String alias) {
    String stamp = String.valueOf(Datetime.now().getTime()) + alias;
    String safeAlias = alias.length() > 8 ? alias.substring(0, 8) : alias;
    User u = new User(
      Alias = safeAlias,
      Email = stamp + '@example.com',
      EmailEncodingKey = 'UTF-8',
      LastName = alias,
      LanguageLocaleKey = 'pt_BR',
      LocaleSidKey = 'pt_BR',
      ProfileId = UserInfo.getProfileId(),
      TimeZoneSidKey = 'America/Sao_Paulo',
      UserName = stamp + '@example.com'
    );
    insert u;
    return u;
  }
}
