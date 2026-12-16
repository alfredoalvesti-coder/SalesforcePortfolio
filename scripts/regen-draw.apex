Sorteio__c old = [
  SELECT Id, Partida__c, Partida__r.Grupo__c, Observacoes__c
  FROM Sorteio__c
  WHERE Status__c != 'Anulado'
  ORDER BY CreatedDate DESC
  LIMIT 1
];
Id grupoId = old.Partida__r.Grupo__c;
Id partidaId = old.Partida__c;

Jogador__c me = GaleraDaRedePlayerService.ensureJogadorForCurrentUser();
List<MembroGrupo__c> mem = [
  SELECT Id, Papel__c, Ativo__c
  FROM MembroGrupo__c
  WHERE Grupo__c = :grupoId AND Jogador__c = :me.Id
  LIMIT 1
];
if (mem.isEmpty()) {
  insert new MembroGrupo__c(
    Grupo__c = grupoId,
    Jogador__c = me.Id,
    Papel__c = 'Organizador',
    Ativo__c = true
  );
  System.debug('ADDED_ORG_MEMBERSHIP');
} else if (mem[0].Papel__c != 'Organizador' || mem[0].Ativo__c != true) {
  update new MembroGrupo__c(
    Id = mem[0].Id,
    Papel__c = 'Organizador',
    Ativo__c = true
  );
  System.debug('PROMOTED_TO_ORG');
} else {
  System.debug('ALREADY_ORG');
}

Integer presentes = [
  SELECT COUNT()
  FROM Participacao__c
  WHERE Partida__c = :partidaId AND Status__c = 'Presente'
];
System.debug('PRESENTES=' + presentes);

Sorteio__c novo = GaleraDaRedeDrawService.generateDraw(partidaId);
System.debug('NOVO=' + novo.Name + ' OBS=' + novo.Observacoes__c);
for (Time__c t : [
  SELECT Id, Name, Ordem__c
  FROM Time__c
  WHERE Sorteio__c = :novo.Id
  ORDER BY Ordem__c
]) {
  Integer c = [SELECT COUNT() FROM IntegranteTime__c WHERE Time__c = :t.Id];
  System.debug('TIME=' + t.Name + ' membros=' + c);
}
