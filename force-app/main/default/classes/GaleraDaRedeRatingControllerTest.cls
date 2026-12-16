@IsTest
private class GaleraDaRedeRatingControllerTest {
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
    GaleraDaRedeHabilidadeSeed.ensureDefaultSkills();
  }

  @IsTest
  static void listPagedAndSavePeerRating() {
    GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    User outro = createUser('rate2');
    Jogador__c j2 = new Jogador__c(
      Apelido__c = 'Alvo',
      NomeCompleto__c = 'Alvo Rate',
      User__c = outro.Id,
      LadoPreferido__c = 'Ambos',
      Ativo__c = true
    );
    insert j2;

    List<Habilidade__c> skills = GaleraDaRedePlayerService.listActiveHabilidades();
    System.assert(skills.size() >= 2, 'Habilidades seed');

    Test.startTest();
    System.assert(
      GaleraDaRedeRatingController.countPending() >= 1,
      'Deve haver pendentes'
    );

    GaleraDaRedeRatingService.PlayerPageDto page = GaleraDaRedeRatingController.listPlayersPaged(
      'Alvo',
      'PENDING',
      1,
      12
    );
    System.assertEquals(1, page.totalCount);
    System.assertEquals(1, page.records.size());

    GaleraDaRedeRatingController.SkillScoreDto score1 = new GaleraDaRedeRatingController.SkillScoreDto();
    score1.habilidadeId = skills[0].Id;
    score1.nota = 5;
    GaleraDaRedeRatingController.SkillScoreDto score2 = new GaleraDaRedeRatingController.SkillScoreDto();
    score2.habilidadeId = skills[1].Id;
    score2.nota = 3;
    GaleraDaRedeRatingController.savePeerRating(
      j2.Id,
      new List<GaleraDaRedeRatingController.SkillScoreDto>{ score1, score2 }
    );

    score1.nota = 4;
    GaleraDaRedeRatingController.savePeerRating(
      j2.Id,
      new List<GaleraDaRedeRatingController.SkillScoreDto>{ score1 }
    );

    GaleraDaRedeRatingService.PlayerPageDto rated = GaleraDaRedeRatingController.listPlayersPaged(
      null,
      'RATED',
      1,
      12
    );
    System.assert(rated.totalCount >= 1);
    System.assert(
      !GaleraDaRedeRatingController.listPlayers().isEmpty(),
      'Lista legada deve retornar jogadores'
    );
    GaleraDaRedeRatingService.PlayerPageDto todos = GaleraDaRedeRatingController.listPlayersPaged(
      '',
      'ALL',
      1,
      5
    );
    System.assert(todos.pageSize <= 5);

    Map<Id, Decimal> mediaGeral = GaleraDaRedeRatingService.averageRatingsForPlayers(
      new Set<Id>{ j2.Id }
    );
    System.assert(mediaGeral.containsKey(j2.Id));
    System.assert(GaleraDaRedeRatingService.ratingCountForPlayer(j2.Id) >= 1);
    System.assert(
      GaleraDaRedeRatingService.skillAveragesForPlayer(j2.Id)
        .containsKey(skills[0].Id)
    );

    GaleraDaRedePlayerController.HomePayload home = GaleraDaRedePlayerController.getHomePayload();
    System.assertNotEquals(null, home.pendingRatingsCount);
    Test.stopTest();
  }

  @IsTest
  static void savePeerRating_rejectsSelfAndBadNota() {
    Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    List<Habilidade__c> skills = GaleraDaRedePlayerService.listActiveHabilidades();
    GaleraDaRedeRatingController.SkillScoreDto score = new GaleraDaRedeRatingController.SkillScoreDto();
    score.habilidadeId = skills[0].Id;
    score.nota = 5;

    Boolean selfFail = false;
    try {
      GaleraDaRedeRatingController.savePeerRating(
        me.Id,
        new List<GaleraDaRedeRatingController.SkillScoreDto>{ score }
      );
    } catch (AuraHandledException e) {
      selfFail = true;
    }
    System.assert(selfFail, 'Autoavaliação deve falhar');

    // Clone com mesmo e-mail (portal + admin) também não pode ser avaliado.
    User twin = createUser('ratetwin');
    twin.Email = UserInfo.getUserEmail();
    update twin;
    Jogador__c twinJog = new Jogador__c(
      Apelido__c = 'EuClone',
      NomeCompleto__c = 'Eu Clone',
      User__c = twin.Id,
      LadoPreferido__c = 'Ambos',
      Ativo__c = true
    );
    insert twinJog;
    Boolean twinFail = false;
    try {
      GaleraDaRedeRatingController.savePeerRating(
        twinJog.Id,
        new List<GaleraDaRedeRatingController.SkillScoreDto>{ score }
      );
    } catch (AuraHandledException e) {
      twinFail = true;
    }
    System.assert(twinFail, 'Clone com mesmo e-mail deve falhar');
    GaleraDaRedeRatingService.PlayerPageDto twins = GaleraDaRedeRatingController.listPlayersPaged(
      'Eu Clone',
      'ALL',
      1,
      12
    );
    System.assertEquals(
      0,
      twins.totalCount,
      'Clone com mesmo e-mail não deve aparecer na lista'
    );

    User outro = createUser('rate3');
    Jogador__c j2 = new Jogador__c(
      Apelido__c = 'Alvo2',
      User__c = outro.Id,
      LadoPreferido__c = 'Ambos',
      Ativo__c = true
    );
    insert j2;
    score.nota = 9;
    Boolean notaFail = false;
    try {
      GaleraDaRedeRatingController.savePeerRating(
        j2.Id,
        new List<GaleraDaRedeRatingController.SkillScoreDto>{ score }
      );
    } catch (AuraHandledException e) {
      notaFail = true;
    }
    System.assert(notaFail, 'Nota inválida deve falhar');

    Boolean emptyFail = false;
    try {
      GaleraDaRedeRatingController.savePeerRating(
        j2.Id,
        new List<GaleraDaRedeRatingController.SkillScoreDto>()
      );
    } catch (AuraHandledException e) {
      emptyFail = true;
    }
    System.assert(emptyFail);
  }

  @IsTest
  static void keySync_peerAndPartidaPaths() {
    Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
    User outro = createUser('ratek');
    Jogador__c j2 = new Jogador__c(
      Apelido__c = 'KeyAlvo',
      User__c = outro.Id,
      LadoPreferido__c = 'Ambos',
      Ativo__c = true
    );
    insert j2;

    Avaliacao__c peer = new Avaliacao__c(
      Avaliador__c = me.Id,
      Avaliado__c = j2.Id,
      Partida__c = null,
      Ativo__c = true
    );
    GaleraDaRedeKeySync.syncAvaliacao(new List<Avaliacao__c>{ peer });
    System.assert(
      peer.AvaliacaoKey__c != null && peer.AvaliacaoKey__c.startsWith('PEER_')
    );

    Avaliacao__c semIds = new Avaliacao__c();
    GaleraDaRedeKeySync.syncAvaliacao(new List<Avaliacao__c>{ semIds });
    System.assertEquals(null, semIds.AvaliacaoKey__c);

    Grupo__c g = GaleraDaRedeGroupService.createGrupo('Key Sync G', null);
    Partida__c partida = new Partida__c(
      Grupo__c = g.Id,
      DataHora__c = Datetime.now().addDays(1),
      Status__c = 'Rascunho',
      MaxJogadores__c = 8,
      CriadoPorJogador__c = me.Id
    );
    insert partida;

    Avaliacao__c comPartida = new Avaliacao__c(
      Avaliador__c = me.Id,
      Avaliado__c = j2.Id,
      Partida__c = partida.Id,
      Ativo__c = true
    );
    GaleraDaRedeKeySync.syncAvaliacao(new List<Avaliacao__c>{ comPartida });
    System.assert(
      comPartida.AvaliacaoKey__c != null &&
        !comPartida.AvaliacaoKey__c.startsWith('PEER_')
    );

    Participacao__c part = new Participacao__c(
      Partida__c = partida.Id,
      Jogador__c = j2.Id,
      Status__c = 'Inscrito'
    );
    GaleraDaRedeKeySync.syncParticipacao(new List<Participacao__c>{ part });
    System.assertNotEquals(null, part.PartidaJogadorKey__c);

    GaleraDaRedeKeySync.syncPontuacao(
      new List<PontuacaoHabilidade__c>{ new PontuacaoHabilidade__c() }
    );
    GaleraDaRedeKeySync.syncIntegrante(
      new List<IntegranteTime__c>{ new IntegranteTime__c() }
    );
  }

  private static User createUser(String alias) {
    String stamp = String.valueOf(Datetime.now().getTime());
    User u = new User(
      Alias = alias.left(8),
      Email = alias + stamp + '@example.com',
      EmailEncodingKey = 'UTF-8',
      LastName = alias,
      LanguageLocaleKey = 'pt_BR',
      LocaleSidKey = 'pt_BR',
      ProfileId = UserInfo.getProfileId(),
      TimeZoneSidKey = 'America/Sao_Paulo',
      UserName = alias + stamp + '@example.com'
    );
    insert u;
    return u;
  }
}