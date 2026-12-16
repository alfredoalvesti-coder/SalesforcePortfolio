/**
 * Integridade de MembroGrupo__c: chave única Grupo+Jogador.
 */
public with sharing class GaleraDaRedeMembroGrupoTriggerHandler {
  public static void beforeInsert(List<MembroGrupo__c> novos) {
    syncGrupoJogadorKey(novos);
  }

  public static void beforeUpdate(List<MembroGrupo__c> novos) {
    syncGrupoJogadorKey(novos);
  }

  private static void syncGrupoJogadorKey(List<MembroGrupo__c> novos) {
    for (MembroGrupo__c membro : novos) {
      if (membro.Grupo__c == null || membro.Jogador__c == null) {
        membro.GrupoJogadorKey__c = null;
        continue;
      }
      membro.GrupoJogadorKey__c =
        String.valueOf(membro.Grupo__c) +
        '_' +
        String.valueOf(membro.Jogador__c);
    }
  }
}