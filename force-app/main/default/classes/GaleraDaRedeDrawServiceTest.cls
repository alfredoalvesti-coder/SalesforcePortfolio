@IsTest
private class GaleraDaRedeDrawServiceTest {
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
  static void rejectsFewerThanEightPresent() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw Mini', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 6, false);

    Boolean failed = false;
    try {
      GaleraDaRedeDrawService.generateDraw(partidaId);
    } catch (GaleraDaRedeDrawService.DrawServiceException e) {
      failed = true;
    }
    System.assert(failed, '7 presentes devem falhar');
  }

  @IsTest
  static void eightPresent_twoTeamsOfFour() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw 8', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 7, true);

    Test.startTest();
    GaleraDaRedeDrawService.DrawBundle bundle = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    Test.stopTest();

    System.assertEquals(2, bundle.teams.size());
    System.assertEquals(0, bundle.reservas.size());
    assertValidTeams(bundle);
  }

  @IsTest
  static void ninePresent_oneReserve() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw 9', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 8, true);

    GaleraDaRedeDrawService.DrawBundle bundle = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    System.assertEquals(2, bundle.teams.size());
    System.assertEquals(1, bundle.reservas.size());
    assertValidTeams(bundle);
  }

  @IsTest
  static void sixteenPresent_fourTeams() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw 16', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 15, true);

    GaleraDaRedeDrawService.DrawBundle bundle = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    System.assertEquals(4, bundle.teams.size());
    System.assertEquals(0, bundle.reservas.size());
    assertValidTeams(bundle);
  }

  @IsTest
  static void seventeenPresent_oneReserve() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw 17', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 16, false);

    GaleraDaRedeDrawService.DrawBundle bundle = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    System.assertEquals(4, bundle.teams.size());
    System.assertEquals(1, bundle.reservas.size());
    assertValidTeams(bundle);
  }

  @IsTest
  static void twentyPresent_fiveTeams() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw 20', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 19, true);

    GaleraDaRedeDrawService.DrawBundle bundle = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    System.assertEquals(5, bundle.teams.size());
    assertValidTeams(bundle);
  }

  @IsTest
  static void repeatedDraw_changesTeammates() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw Random', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 11, true);

    Test.startTest();
    GaleraDaRedeDrawService.DrawBundle primeiro = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    Test.stopTest();
    GaleraDaRedeDrawService.DrawBundle segundo = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );

    assertValidTeams(primeiro);
    assertValidTeams(segundo);
    System.assertNotEquals(
      teamSignature(primeiro),
      teamSignature(segundo),
      'Sorteios seguidos devem mudar os companheiros de time'
    );
  }

  @IsTest
  static void netPlayers_spreadUntilEveryTeamHasOne() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw Rede', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 7, true);

    Test.startTest();
    GaleraDaRedeDrawService.DrawBundle bundle = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    Test.stopTest();

    for (GaleraDaRedeDrawService.TeamBucket team : bundle.teams) {
      System.assert(team.hasRede(), 'Cada time deve ter um fixo de rede');
    }
  }

  @IsTest
  static void averagesStayCloseWhenRatingsDiffer() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw Balance', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 7, false);

    List<Participacao__c> parts = [
      SELECT Jogador__c
      FROM Participacao__c
      WHERE Partida__c = :partidaId
    ];
    Habilidade__c hab = new Habilidade__c(
      Name = 'Saque Balance',
      Codigo__c = 'BAL' + String.valueOf(Math.abs(Crypto.getRandomInteger())),
      Ativo__c = true
    );
    insert hab;
    Id avaliador = parts[0].Jogador__c;
    List<Avaliacao__c> avs = new List<Avaliacao__c>();
    List<Integer> notas = new List<Integer>();
    Integer n = 0;
    for (Participacao__c p : parts) {
      if (p.Jogador__c == avaliador) {
        continue;
      }
      avs.add(
        new Avaliacao__c(
          Avaliador__c = avaliador,
          Avaliado__c = p.Jogador__c,
          Ativo__c = true,
          Partida__c = partidaId
        )
      );
      notas.add(Math.mod(n, 2) == 0 ? 5 : 1);
      n++;
    }
    insert avs;
    List<PontuacaoHabilidade__c> pontos = new List<PontuacaoHabilidade__c>();
    for (Integer i = 0; i < avs.size(); i++) {
      pontos.add(
        new PontuacaoHabilidade__c(
          Avaliacao__c = avs[i].Id,
          Habilidade__c = hab.Id,
          Nota__c = notas[i]
        )
      );
    }
    insert pontos;

    Test.startTest();
    GaleraDaRedeDrawService.DrawBundle bundle = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    Test.stopTest();

    assertValidTeams(bundle);
    System.assert(
      bundle.diffMedias <= 0.5,
      'Médias deveriam ficar próximas, diff=' + bundle.diffMedias
    );
  }

  @IsTest
  static void ludimilaNeverWithAlfredo_eachTeamHasCasaDeUm() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw Par', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 7, false);

    Jogador__c eu = [
      SELECT Id
      FROM Jogador__c
      WHERE User__c = :UserInfo.getUserId()
      LIMIT 1
    ];
    eu.Apelido__c = 'Alfredo';
    eu.NomeCompleto__c = 'Alfredo Alves';
    Jogador__c ludimila = [
      SELECT Id
      FROM Jogador__c
      WHERE Id != :eu.Id
      LIMIT 1
    ];
    ludimila.Apelido__c = 'Ludimila';
    ludimila.NomeCompleto__c = 'Ludimila Lu';
    Jogador__c outraBaixa = [
      SELECT Id
      FROM Jogador__c
      WHERE Id != :eu.Id AND Id != :ludimila.Id
      LIMIT 1
    ];
    update new List<Jogador__c>{ eu, ludimila };

    List<Participacao__c> parts = [
      SELECT Jogador__c
      FROM Participacao__c
      WHERE Partida__c = :partidaId
    ];
    Id avaliador;
    for (Participacao__c p : parts) {
      if (
        p.Jogador__c != eu.Id &&
        p.Jogador__c != ludimila.Id &&
        p.Jogador__c != outraBaixa.Id
      ) {
        avaliador = p.Jogador__c;
        break;
      }
    }
    Habilidade__c hab = new Habilidade__c(
      Name = 'Saque Par',
      Codigo__c = 'PAR' + String.valueOf(Math.abs(Crypto.getRandomInteger())),
      Ativo__c = true
    );
    insert hab;
    List<Avaliacao__c> avs = new List<Avaliacao__c>{
      new Avaliacao__c(
        Avaliador__c = avaliador,
        Avaliado__c = ludimila.Id,
        Ativo__c = true,
        Partida__c = partidaId
      ),
      new Avaliacao__c(
        Avaliador__c = avaliador,
        Avaliado__c = outraBaixa.Id,
        Ativo__c = true,
        Partida__c = partidaId
      ),
      new Avaliacao__c(
        Avaliador__c = avaliador,
        Avaliado__c = eu.Id,
        Ativo__c = true,
        Partida__c = partidaId
      )
    };
    insert avs;
    insert new List<PontuacaoHabilidade__c>{
      new PontuacaoHabilidade__c(
        Avaliacao__c = avs[0].Id,
        Habilidade__c = hab.Id,
        Nota__c = 1
      ),
      new PontuacaoHabilidade__c(
        Avaliacao__c = avs[1].Id,
        Habilidade__c = hab.Id,
        Nota__c = 1
      ),
      new PontuacaoHabilidade__c(
        Avaliacao__c = avs[2].Id,
        Habilidade__c = hab.Id,
        Nota__c = 4
      )
    };

    Test.startTest();
    GaleraDaRedeDrawService.DrawBundle bundle = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    Test.stopTest();

    assertValidTeams(bundle);
    for (GaleraDaRedeDrawService.TeamBucket team : bundle.teams) {
      System.assert(team.hasCasaDeUm(), 'Cada time precisa de alguém na casa de 1');
      Boolean juntos = false;
      Boolean temLudimila = false;
      Boolean temAlfredo = false;
      for (GaleraDaRedeDrawService.PlayerSeed p : team.members) {
        if (p.isLudimila()) {
          temLudimila = true;
        }
        if (p.isAlfredo()) {
          temAlfredo = true;
        }
      }
      juntos = temLudimila && temAlfredo;
      System.assert(!juntos, 'Ludimila não pode cair com Alfredo');
    }
  }

  @IsTest
  static void alfredoNeverWithSabrinaOrKauane() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw Sem Sabrina', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 15, false);

    Jogador__c eu = [
      SELECT Id
      FROM Jogador__c
      WHERE User__c = :UserInfo.getUserId()
      LIMIT 1
    ];
    eu.Apelido__c = 'Alfredo';
    eu.NomeCompleto__c = 'Alfredo Alves';
    List<Jogador__c> outras = [
      SELECT Id
      FROM Jogador__c
      WHERE Id != :eu.Id
      LIMIT 3
    ];
    outras[0].Apelido__c = 'Sabrina';
    outras[0].NomeCompleto__c = 'Sabrina Lima';
    outras[1].Apelido__c = 'Kauanne';
    outras[1].NomeCompleto__c = 'Kauanne Costa';
    outras[2].Apelido__c = 'Ludimila';
    outras[2].NomeCompleto__c = 'Ludimila Lu';
    update new List<Jogador__c>{ eu, outras[0], outras[1], outras[2] };

    Test.startTest();
    GaleraDaRedeDrawService.DrawBundle bundle = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    Test.stopTest();

    assertValidTeams(bundle);
    for (GaleraDaRedeDrawService.TeamBucket team : bundle.teams) {
      Boolean temAlfredo = false;
      Boolean temSabrina = false;
      Boolean temKauane = false;
      Boolean temLudimila = false;
      for (GaleraDaRedeDrawService.PlayerSeed p : team.members) {
        if (p.isAlfredo()) {
          temAlfredo = true;
        }
        if (p.isSabrina()) {
          temSabrina = true;
        }
        if (p.isKauane()) {
          temKauane = true;
        }
        if (p.isLudimila()) {
          temLudimila = true;
        }
      }
      Integer separadas = 0;
      if (temSabrina) {
        separadas++;
      }
      if (temKauane) {
        separadas++;
      }
      if (temLudimila) {
        separadas++;
      }
      System.assert(separadas <= 1, 'Sabrina, Kauane e Ludimila ficam em times diferentes');
      System.assert(
        !(temAlfredo && separadas > 0),
        'Alfredo não pode cair com Sabrina, Kauane ou Ludimila'
      );
    }
  }

  @IsTest
  static void noRedePlayers_stillDrawsWithAlert() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw NoRede', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 7, false);

    GaleraDaRedeDrawService.DrawBundle bundle = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    System.assertEquals(2, bundle.teams.size());
    System.assert(!bundle.alertas.isEmpty(), 'Deve alertar falta de rede');
    assertValidTeams(bundle);
  }

  @IsTest
  static void replaceDraw_keepsLatestOnly() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw Replace', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 7, true);

    Sorteio__c first = GaleraDaRedeDrawService.generateDraw(partidaId);
    Sorteio__c second = GaleraDaRedeDrawService.generateDraw(partidaId);

    System.assertNotEquals(first.Id, second.Id);
    System.assertEquals(
      0,
      [SELECT COUNT() FROM Sorteio__c WHERE Id = :first.Id],
      'Sorteio anterior deve ser apagado (hard delete)'
    );
    System.assertEquals(
      'Gerado',
      [SELECT Status__c FROM Sorteio__c WHERE Id = :second.Id].Status__c
    );
    System.assertEquals(
      0,
      [
        SELECT COUNT()
        FROM IntegranteTime__c
        WHERE Time__r.Sorteio__c = :first.Id
      ],
      'Integrantes do sorteio anterior devem cascatear'
    );
  }

  @IsTest
  static void clearDraw_deletesActiveSorteio() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw Clear', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 7, true);

    Sorteio__c sorteio = GaleraDaRedeDrawService.generateDraw(partidaId);
    System.assertEquals(
      'Gerado',
      [SELECT Status__c FROM Sorteio__c WHERE Id = :sorteio.Id].Status__c
    );

    GaleraDaRedeDrawService.clearDraw(partidaId);

    System.assertEquals(
      0,
      [SELECT COUNT() FROM Sorteio__c WHERE Id = :sorteio.Id],
      'clearDraw deve apagar o sorteio'
    );
    System.assertEquals(
      null,
      GaleraDaRedeDrawService.getLatestSorteio(partidaId)
    );
  }

  @IsTest
  static void luanaNeverWithBrendo_luanaMotaAllowed() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw Luana', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 7, true);

    Jogador__c eu = [
      SELECT Id
      FROM Jogador__c
      WHERE User__c = :UserInfo.getUserId()
      LIMIT 1
    ];
    List<Jogador__c> outros = [
      SELECT Id
      FROM Jogador__c
      WHERE Id != :eu.Id
      LIMIT 3
    ];
    outros[0].Apelido__c = 'Lu Kessia';
    outros[0].NomeCompleto__c = 'Luana';
    outros[1].Apelido__c = 'Brendo';
    outros[1].NomeCompleto__c = 'Brendo Evangelista';
    outros[2].Apelido__c = 'Luana';
    outros[2].NomeCompleto__c = 'Luana Mota';
    update outros;

    GaleraDaRedeDrawService.PlayerSeed luana = new GaleraDaRedeDrawService.PlayerSeed();
    luana.displayName = 'Luana';
    luana.apelido = 'Lu Kessia';
    GaleraDaRedeDrawService.PlayerSeed mota = new GaleraDaRedeDrawService.PlayerSeed();
    mota.displayName = 'Luana Mota';
    mota.apelido = 'Luana';
    GaleraDaRedeDrawService.PlayerSeed brendo = new GaleraDaRedeDrawService.PlayerSeed();
    brendo.displayName = 'Brendo Evangelista';
    brendo.apelido = 'Brendo';

    System.assert(luana.isLuana(), 'Lu Kessia / Luana deve ser Luana');
    System.assert(!luana.isLuanaMota(), 'Luana não é Luana Mota');
    System.assert(mota.isLuanaMota(), 'Luana Mota identificada');
    System.assert(!mota.isLuana(), 'Luana Mota não entra na regra Luana');
    System.assertEquals(2, luana.conflictWeight(brendo));
    System.assertEquals(0, mota.conflictWeight(brendo));

    Test.startTest();
    GaleraDaRedeDrawService.DrawBundle bundle = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    Test.stopTest();

    assertValidTeams(bundle);
    for (GaleraDaRedeDrawService.TeamBucket team : bundle.teams) {
      Boolean temLuana = false;
      Boolean temBrendo = false;
      for (GaleraDaRedeDrawService.PlayerSeed p : team.members) {
        if (p.isLuana()) {
          temLuana = true;
        }
        if (p.isBrendo()) {
          temBrendo = true;
        }
      }
      System.assert(
        !(temLuana && temBrendo),
        'Luana não pode cair com Brendo'
      );
    }
  }

  @IsTest
  static void gabrielNeverWithSamuelFotografo_samuelBrenoAllowed() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw Gabriel', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 7, true);

    Jogador__c eu = [
      SELECT Id
      FROM Jogador__c
      WHERE User__c = :UserInfo.getUserId()
      LIMIT 1
    ];
    List<Jogador__c> outros = [
      SELECT Id
      FROM Jogador__c
      WHERE Id != :eu.Id
      LIMIT 3
    ];
    outros[0].Apelido__c = 'Gabriel';
    outros[0].NomeCompleto__c = 'Gabriel Andrade';
    outros[1].Apelido__c = 'Samuel';
    outros[1].NomeCompleto__c = 'Samuel Fotografo';
    outros[2].Apelido__c = 'Samuel';
    outros[2].NomeCompleto__c = 'Samuel Breno';
    update outros;

    GaleraDaRedeDrawService.PlayerSeed gabriel = new GaleraDaRedeDrawService.PlayerSeed();
    gabriel.displayName = 'Gabriel Andrade';
    gabriel.apelido = 'Gabriel';
    GaleraDaRedeDrawService.PlayerSeed foto = new GaleraDaRedeDrawService.PlayerSeed();
    foto.displayName = 'Samuel Fotografo';
    foto.apelido = 'Samuel';
    GaleraDaRedeDrawService.PlayerSeed breno = new GaleraDaRedeDrawService.PlayerSeed();
    breno.displayName = 'Samuel Breno';
    breno.apelido = 'Samuel';

    System.assert(gabriel.isGabriel());
    System.assert(foto.isSamuelFotografo(), 'Samuel Fotografo identificado');
    System.assert(
      !breno.isSamuelFotografo(),
      'Samuel Breno não entra na regra'
    );
    System.assertEquals(2, gabriel.conflictWeight(foto));
    System.assertEquals(0, gabriel.conflictWeight(breno));

    Test.startTest();
    GaleraDaRedeDrawService.DrawBundle bundle = GaleraDaRedeDrawService.generateDrawBundle(
      partidaId
    );
    Test.stopTest();

    assertValidTeams(bundle);
    for (GaleraDaRedeDrawService.TeamBucket team : bundle.teams) {
      Boolean temGabriel = false;
      Boolean temFoto = false;
      for (GaleraDaRedeDrawService.PlayerSeed p : team.members) {
        if (p.isGabriel()) {
          temGabriel = true;
        }
        if (p.isSamuelFotografo()) {
          temFoto = true;
        }
      }
      System.assert(
        !(temGabriel && temFoto),
        'Gabriel não pode cair com Samuel Fotografo'
      );
    }
  }

  @IsTest
  static void nonOrganizer_cannotDraw() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Draw Auth', null);
    Id partidaId = openPartida(grupo.Id);
    markSelfPresent(partidaId);
    addPresentPlayers(grupo.Id, partidaId, 7, true);

    User outsider = createUser('drawout');
    PermissionSet ps = [
      SELECT Id
      FROM PermissionSet
      WHERE Name = 'GaleraDaRede_Jogador'
      LIMIT 1
    ];
    // Separar DML de setup (PSA) do DML de custom objects já feitos acima.
    System.runAs(new User(Id = UserInfo.getUserId())) {
      insert new PermissionSetAssignment(
        AssigneeId = outsider.Id,
        PermissionSetId = ps.Id
      );
    }
    Jogador__c j = new Jogador__c(
      Apelido__c = 'Out',
      User__c = outsider.Id,
      Ativo__c = true,
      LadoPreferido__c = 'Ambos'
    );
    insert j;
    insert new MembroGrupo__c(
      Grupo__c = grupo.Id,
      Jogador__c = j.Id,
      Papel__c = 'Membro',
      Ativo__c = true
    );

    Boolean failed = false;
    System.runAs(outsider) {
      try {
        GaleraDaRedeDrawService.generateDraw(partidaId);
      } catch (Exception e) {
        failed = true;
      }
    }
    System.assert(failed, 'Membro comum não pode sortear');
  }

  private static String teamSignature(
    GaleraDaRedeDrawService.DrawBundle bundle
  ) {
    List<String> times = new List<String>();
    for (GaleraDaRedeDrawService.TeamBucket team : bundle.teams) {
      List<String> ids = new List<String>();
      for (GaleraDaRedeDrawService.PlayerSeed p : team.members) {
        ids.add(String.valueOf(p.jogadorId));
      }
      ids.sort();
      times.add(String.join(ids, ','));
    }
    times.sort();
    return String.join(times, '|');
  }

  private static void assertValidTeams(
    GaleraDaRedeDrawService.DrawBundle bundle
  ) {
    Set<Id> seen = new Set<Id>();
    for (GaleraDaRedeDrawService.TeamBucket team : bundle.teams) {
      System.assertEquals(4, team.members.size());
      for (GaleraDaRedeDrawService.PlayerSeed p : team.members) {
        System.assert(!seen.contains(p.jogadorId), 'Duplicado');
        seen.add(p.jogadorId);
      }
    }
    for (GaleraDaRedeDrawService.PlayerSeed r : bundle.reservas) {
      System.assert(!seen.contains(r.jogadorId), 'Reserva também titular');
    }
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
      User u = createUser('dp' + String.valueOf(i) + String.valueOf(Math.mod(Crypto.getRandomInteger(), 1000)));
      Boolean rede = withRede && Math.mod(i, 3) == 0;
      jogadores.add(
        new Jogador__c(
          Apelido__c = 'D' + i,
          NomeCompleto__c = 'Draw Player ' + i,
          User__c = u.Id,
          Ativo__c = true,
          LadoPreferido__c = Math.mod(i, 2) == 0 ? 'Esquerdo' : 'Direito',
          FuncaoPrincipal__c = rede
            ? 'Levantador'
            : (Math.mod(i, 2) == 0 ? 'Ponteiro' : 'Libero'),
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