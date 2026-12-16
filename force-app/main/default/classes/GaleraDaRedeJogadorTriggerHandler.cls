/**
 * Integridade de Jogador__c: um User não pode ter mais de um Jogador.
 */
public with sharing class GaleraDaRedeJogadorTriggerHandler {
  public static void beforeInsert(List<Jogador__c> novos) {
    syncUserKey(novos);
    enforceUniqueUser(novos, null);
  }

  public static void beforeUpdate(
    List<Jogador__c> novos,
    Map<Id, Jogador__c> antigosPorId
  ) {
    syncUserKey(novos);
    enforceUniqueUser(novos, antigosPorId);
  }

  private static void syncUserKey(List<Jogador__c> novos) {
    for (Jogador__c jogador : novos) {
      jogador.UserKey__c = jogador.User__c == null
        ? null
        : String.valueOf(jogador.User__c);
    }
  }

  private static void enforceUniqueUser(
    List<Jogador__c> novos,
    Map<Id, Jogador__c> antigosPorId
  ) {
    Set<Id> userIds = new Set<Id>();
    for (Jogador__c jogador : novos) {
      if (jogador.User__c == null) {
        jogador.addError('Informe o usuário do jogador.');
        continue;
      }
      if (
        antigosPorId != null &&
        antigosPorId.containsKey(jogador.Id) &&
        antigosPorId.get(jogador.Id).User__c == jogador.User__c
      ) {
        continue;
      }
      if (!userIds.add(jogador.User__c)) {
        jogador.addError('Já existe um jogador para este usuário no lote.');
      }
    }

    if (userIds.isEmpty()) {
      return;
    }

    Map<Id, Jogador__c> existentesPorUser = new Map<Id, Jogador__c>();
    for (Jogador__c existente : [
      SELECT Id, User__c
      FROM Jogador__c
      WHERE User__c IN :userIds
      WITH USER_MODE
    ]) {
      existentesPorUser.put(existente.User__c, existente);
    }

    for (Jogador__c jogador : novos) {
      if (jogador.User__c == null) {
        continue;
      }
      Jogador__c existente = existentesPorUser.get(jogador.User__c);
      if (existente == null) {
        continue;
      }
      if (jogador.Id != null && existente.Id == jogador.Id) {
        continue;
      }
      jogador.User__c.addError(
        'Já existe um jogador cadastrado para este usuário.'
      );
    }
  }
}