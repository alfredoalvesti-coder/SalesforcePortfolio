@IsTest
private class GaleraDaRedeMatchHubTest {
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
  static void matchLifecycle_joinPresenceCloseRateDraw() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Match Group', null);
    GaleraDaRedeMatchHubController.MatchDto created = GaleraDaRedeMatchHubController.createMatch(
      grupo.Id,
      '2099-01-15T19:00:00.000Z',
      'Praia',
      8,
      'treino',
      '2099-01-15T21:00:00.000Z'
    );
    System.assertEquals('Rascunho', created.status);
    System.assertEquals(
      20,
      Integer.valueOf(created.maxJogadores),
      'Partida herda MaxMembros do grupo (padrão 20)'
    );
    System.assertEquals(
      19,
      created.dataHora.hourGmt(),
      'Horário ISO UTC deve ser preservado'
    );

    GaleraDaRedeMatchHubController.MatchDto aberta = GaleraDaRedeMatchHubController.openMatch(
      created.id
    );
    System.assertEquals('Aberta', aberta.status);

    GaleraDaRedeMatchHubController.joinMatch(created.id);
    GaleraDaRedeMatchHubController.MatchDetailDto detail = GaleraDaRedeMatchHubController.getMatchDetail(
      created.id
    );
    System.assertEquals(1, detail.participants.size());

    GaleraDaRedeMatchHubController.setPresence(
      detail.participants[0].id,
      'Presente'
    );

    // Times de 4 exigem ao menos 8 presentes (eu + 7) — setup fora do startTest (SOQL).
    List<Jogador__c> extras = new List<Jogador__c>();
    List<String> funcoes = new List<String>{
      'Levantador',
      'Libero',
      'Ponteiro',
      'Levantador',
      'Libero',
      'Ponteiro',
      'Ponteiro'
    };
    List<String> lados = new List<String>{
      'Esquerdo',
      'Direito',
      'Ambos',
      'Direito',
      'Esquerdo',
      'Meio',
      'Ambos'
    };
    for (Integer i = 0; i < 7; i++) {
      User ux = createUser('mhub' + i);
      extras.add(
        new Jogador__c(
          Apelido__c = 'P' + i,
          NomeCompleto__c = 'Jogador Extra ' + i,
          User__c = ux.Id,
          LadoPreferido__c = lados[i],
          FuncaoPrincipal__c = funcoes[i],
          Funcoes__c = funcoes[i],
          Ativo__c = true
        )
      );
    }
    insert extras;
    List<MembroGrupo__c> membros = new List<MembroGrupo__c>();
    List<Participacao__c> partes = new List<Participacao__c>();
    for (Jogador__c jx : extras) {
      membros.add(
        new MembroGrupo__c(
          Grupo__c = grupo.Id,
          Jogador__c = jx.Id,
          Papel__c = 'Membro',
          Ativo__c = true
        )
      );
      partes.add(
        new Participacao__c(
          Partida__c = created.id,
          Jogador__c = jx.Id,
          Status__c = 'Presente'
        )
      );
    }
    insert membros;
    insert partes;

    Test.startTest();
    GaleraDaRedeMatchHubController.DrawDto draw = GaleraDaRedeMatchHubController.generateDraw(
      created.id
    );
    System.assertNotEquals(null, draw);
    System.assertEquals(8, draw.members.size());
    System.assertEquals(2, draw.teams.size());
    System.assertEquals(8, draw.titularCount);
    System.assertEquals(4, draw.teams[0].members.size());
    System.assertEquals(4, draw.teams[1].members.size());

    GaleraDaRedeMatchHubController.clearDraw(created.id);
    GaleraDaRedeMatchHubController.MatchHeaderDto afterClear = GaleraDaRedeMatchHubController.getMatchHeader(
      created.id
    );
    System.assertEquals(null, afterClear.draw);

    draw = GaleraDaRedeMatchHubController.generateDraw(created.id);
    System.assertNotEquals(null, draw);
    System.assertEquals(2, draw.teams.size());

    GaleraDaRedeMatchHubController.closeMatch(created.id);

    List<Habilidade__c> skills = GaleraDaRedePlayerService.listActiveHabilidades();
    List<GaleraDaRedeMatchHubController.SkillScoreDto> scores = new List<GaleraDaRedeMatchHubController.SkillScoreDto>();
    GaleraDaRedeMatchHubController.SkillScoreDto score = new GaleraDaRedeMatchHubController.SkillScoreDto();
    score.habilidadeId = skills[0].Id;
    score.nota = 4;
    scores.add(score);
    GaleraDaRedeMatchHubController.saveRating(created.id, extras[0].Id, scores);

    List<GaleraDaRedeMatchHubController.MatchDto> listagem = GaleraDaRedeMatchHubController.listMyMatches();
    System.assert(!listagem.isEmpty());
    Test.stopTest();
  }

  @IsTest
  static void listMatchesAndParticipants_pagedFilters() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Page Group', null);
    GaleraDaRedeMatchHubController.MatchDto created = GaleraDaRedeMatchHubController.createMatch(
      grupo.Id,
      '2099-02-20T21:30:00.000Z',
      'Quadra',
      10,
      null,
      '2099-02-20T23:00:00.000Z'
    );
    // Fallback sem fuso (Parede SP 19:00 → 22:00 GMT)
    GaleraDaRedeMatchHubController.MatchDto localWall = GaleraDaRedeMatchHubController.createMatch(
      grupo.Id,
      '2099-03-01T19:00',
      'Areia',
      10,
      null,
      '2099-03-01T21:00'
    );
    System.assertEquals(22, localWall.dataHora.hourGmt());
    GaleraDaRedeMatchHubController.openMatch(created.id);
    GaleraDaRedeMatchHubController.joinMatch(created.id);

    Test.startTest();
    GaleraDaRedeMatchHubController.MatchPageDto allPage = GaleraDaRedeMatchHubController.listMyMatchesPaged(
      null,
      'ALL',
      null,
      1,
      12
    );
    System.assert(allPage.totalCount >= 1);

    GaleraDaRedeMatchHubController.MatchPageDto aberta = GaleraDaRedeMatchHubController.listMyMatchesPaged(
      grupo.Id,
      'Aberta',
      'Quadra',
      1,
      12
    );
    System.assert(aberta.totalCount >= 1);
    System.assertNotEquals(null, aberta.records[0].ocupacaoLabel);

    GaleraDaRedeMatchHubController.MatchHeaderDto header = GaleraDaRedeMatchHubController.getMatchHeader(
      created.id
    );
    System.assertEquals(true, header.iAmInscrito);
    System.assertEquals(true, header.match.isCriador);
    System.assertEquals(true, header.match.canManage);
    System.assertNotEquals(null, header.previewParticipants);
    System.assert(
      !header.previewParticipants.isEmpty(),
      'Header deve trazer preview de participantes'
    );
    System.assert(
      String.isNotBlank(header.previewParticipants[0].initial),
      'Inicial do participante deve vir preenchida'
    );

    GaleraDaRedeMatchHubController.ParticipantPageDto parts = GaleraDaRedeMatchHubController.listParticipantsPaged(
      created.id,
      'Inscrito',
      'a',
      1,
      12
    );
    System.assert(parts.totalCount >= 1);

    GaleraDaRedeMatchHubController.closeMatch(created.id);
    GaleraDaRedeMatchHubController.MatchPageDto encerrada = GaleraDaRedeMatchHubController.listMyMatchesPaged(
      grupo.Id,
      'Encerrada',
      null,
      1,
      12
    );
    System.assert(encerrada.totalCount >= 1);
    Test.stopTest();

    // Sorteio com Restrict bloqueava exclusão — garante limpeza dos filhos.
    insert new Sorteio__c(
      Partida__c = created.id,
      Status__c = 'Gerado',
      Observacoes__c = 'teste delete'
    );

    GaleraDaRedeMatchHubController.deleteMatch(created.id);
    Boolean deleted = false;
    try {
      GaleraDaRedeMatchHubController.getMatchHeader(created.id);
    } catch (AuraHandledException e) {
      deleted = true;
    }
    System.assert(deleted, 'Partida excluída não deve mais abrir');
    System.assertEquals(
      0,
      [SELECT COUNT() FROM Sorteio__c WHERE Partida__c = :created.id]
    );
  }

  @IsTest
  static void createMatch_rejectsNonOrganizadorFlow() {
    Boolean falhou = false;
    try {
      GaleraDaRedeMatchHubController.createMatch(
        null,
        null,
        null,
        null,
        null,
        null
      );
    } catch (AuraHandledException e) {
      falhou = true;
    }
    System.assert(falhou);
  }

  @IsTest
  static void updateMatch_changesLocalAndTime() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Edit Group', null);
    GaleraDaRedeMatchHubController.MatchDto created = GaleraDaRedeMatchHubController.createMatch(
      grupo.Id,
      '2099-05-01T18:00:00.000Z',
      'Quadra A',
      null,
      'treino',
      '2099-05-01T20:00:00.000Z'
    );

    Test.startTest();
    GaleraDaRedeMatchHubController.MatchDto updated = GaleraDaRedeMatchHubController.updateMatch(
      created.id,
      '2099-05-02T20:30:00.000Z',
      'Quadra B',
      'amistoso',
      '2099-05-02T22:00:00.000Z'
    );
    Test.stopTest();

    System.assertEquals('Quadra B', updated.local);
    System.assertEquals('amistoso', updated.observacoes);
    System.assertEquals(20, Integer.valueOf(updated.maxJogadores));
    System.assertEquals(20, updated.dataHora.hourGmt());
    System.assertEquals(22, updated.dataHoraFim.hourGmt());
  }

  @IsTest
  static void organizerCanAddGroupMemberToMatch() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo(
      'Add Member Group',
      null
    );
    GaleraDaRedeMatchHubController.MatchDto created = GaleraDaRedeMatchHubController.createMatch(
      grupo.Id,
      '2099-06-10T18:00:00.000Z',
      'Quadra',
      null,
      null,
      '2099-06-10T20:00:00.000Z'
    );
    GaleraDaRedeMatchHubController.openMatch(created.id);

    User u2 = createUser('addmem');
    Jogador__c j2 = new Jogador__c(
      Apelido__c = 'Convidado',
      User__c = u2.Id,
      LadoPreferido__c = 'Ambos',
      Ativo__c = true
    );
    insert j2;
    insert new MembroGrupo__c(
      Grupo__c = grupo.Id,
      Jogador__c = j2.Id,
      Papel__c = 'Membro',
      Ativo__c = true
    );

    Test.startTest();
    List<GaleraDaRedeMatchHubController.EligibleMemberDto> elegiveis = GaleraDaRedeMatchHubController.listEligibleGroupMembers(
      created.id,
      'Convid'
    );
    System.assertEquals(1, elegiveis.size());
    System.assertEquals(j2.Id, elegiveis[0].jogadorId);

    GaleraDaRedeMatchHubController.addParticipant(created.id, j2.Id);
    GaleraDaRedeMatchHubController.MatchHeaderDto header = GaleraDaRedeMatchHubController.getMatchHeader(
      created.id
    );
    System.assertEquals(1, header.match.ocupacao);

    List<GaleraDaRedeMatchHubController.EligibleMemberDto> depois = GaleraDaRedeMatchHubController.listEligibleGroupMembers(
      created.id,
      null
    );
    for (GaleraDaRedeMatchHubController.EligibleMemberDto row : depois) {
      System.assertNotEquals(j2.Id, row.jogadorId);
    }

    GaleraDaRedeMatchHubController.ParticipantPageDto parts = GaleraDaRedeMatchHubController.listParticipantsPaged(
      created.id,
      null,
      null,
      1,
      12
    );
    System.assertEquals(1, parts.totalCount);
    GaleraDaRedeMatchHubController.removeParticipant(parts.records[0].id);
    GaleraDaRedeMatchHubController.MatchHeaderDto afterRemove = GaleraDaRedeMatchHubController.getMatchHeader(
      created.id
    );
    System.assertEquals(0, afterRemove.match.ocupacao);
    Test.stopTest();
  }

  @IsTest
  static void organizerCanAddAndRemoveSelectedParticipants() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo(
      'Bulk Member Group',
      null
    );
    GaleraDaRedeMatchHubController.MatchDto created = GaleraDaRedeMatchHubController.createMatch(
      grupo.Id,
      '2099-06-11T18:00:00.000Z',
      'Quadra',
      null,
      null,
      '2099-06-11T20:00:00.000Z'
    );
    GaleraDaRedeMatchHubController.openMatch(created.id);

    List<Id> jogadorIds = new List<Id>();
    for (String apelido : new List<String>{ 'Lote Um', 'Lote Dois' }) {
      User membro = createUser(apelido.replace(' ', '').toLowerCase());
      Jogador__c jogador = new Jogador__c(
        Apelido__c = apelido,
        User__c = membro.Id,
        LadoPreferido__c = 'Ambos',
        Ativo__c = true
      );
      insert jogador;
      insert new MembroGrupo__c(
        Grupo__c = grupo.Id,
        Jogador__c = jogador.Id,
        Papel__c = 'Membro',
        Ativo__c = true
      );
      jogadorIds.add(jogador.Id);
    }

    Test.startTest();
    GaleraDaRedeMatchHubController.addParticipants(created.id, jogadorIds);
    GaleraDaRedeMatchHubController.MatchHeaderDto header = GaleraDaRedeMatchHubController.getMatchHeader(
      created.id
    );
    System.assertEquals(2, header.match.ocupacao);

    GaleraDaRedeMatchHubController.ParticipantPageDto parts = GaleraDaRedeMatchHubController.listParticipantsPaged(
      created.id,
      null,
      null,
      1,
      12
    );
    System.assertEquals(2, parts.totalCount);
    List<Id> participacaoIds = new List<Id>();
    for (GaleraDaRedeMatchHubController.ParticipantDto row : parts.records) {
      participacaoIds.add(row.id);
    }
    GaleraDaRedeMatchHubController.removeParticipants(participacaoIds);
    GaleraDaRedeMatchHubController.MatchHeaderDto afterRemove = GaleraDaRedeMatchHubController.getMatchHeader(
      created.id
    );
    System.assertEquals(0, afterRemove.match.ocupacao);
    Test.stopTest();
  }

  @IsTest
  static void cancelLeaveAndPageEdges() {
    Grupo__c grupo = GaleraDaRedeGroupService.createGrupo('Cancel Group', null);
    GaleraDaRedeMatchHubController.MatchDto created = GaleraDaRedeMatchHubController.createMatch(
      grupo.Id,
      '2099-04-10T18:00:00.000Z',
      'Ginásio',
      6,
      null,
      '2099-04-10T20:00:00.000Z'
    );
    GaleraDaRedeMatchHubController.openMatch(created.id);
    GaleraDaRedeMatchHubController.joinMatch(created.id);

    Test.startTest();
    GaleraDaRedeMatchHubController.MatchPageDto pageEdges = GaleraDaRedeMatchHubController.listMyMatchesPaged(
      grupo.Id,
      'Cancelada',
      '___',
      1,
      0
    );
    System.assertEquals(0, pageEdges.totalCount);
    System.assertEquals(12, pageEdges.pageSize);

    GaleraDaRedeMatchHubController.leaveMatch(created.id);
    GaleraDaRedeMatchHubController.MatchDto cancelada = GaleraDaRedeMatchHubController.cancelMatch(
      created.id
    );
    System.assertEquals('Cancelada', cancelada.status);
    Test.stopTest();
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
