/**
 * Handler de User — autoatribuição do permset GaleraDaRede ao entrar/reativar.
 */
public without sharing class GaleraDaRedeUserTriggerHandler {
  public static void afterInsert(List<User> novos) {
    List<User> community = filterCommunity(novos);
    if (!community.isEmpty()) {
      GaleraDaRedeUserPermsetService.assignJogadorPermsetAsync(community);
    }
  }

  public static void afterUpdate(
    List<User> novos,
    Map<Id, User> antigosPorId
  ) {
    List<User> candidatos = new List<User>();
    for (User u : novos) {
      if (!isCommunityUser(u)) {
        continue;
      }
      User antigo = antigosPorId.get(u.Id);
      if (antigo == null) {
        continue;
      }
      // Reativação ou primeiro contato comunitário relevante.
      Boolean reativado = antigo.IsActive != true && u.IsActive == true;
      Boolean contatoNovo =
        antigo.ContactId == null && u.ContactId != null;
      if (reativado || contatoNovo) {
        candidatos.add(u);
      }
    }
    if (!candidatos.isEmpty()) {
      GaleraDaRedeUserPermsetService.assignJogadorPermsetAsync(candidatos);
    }
  }

  private static List<User> filterCommunity(List<User> users) {
    List<User> out = new List<User>();
    if (users == null) {
      return out;
    }
    for (User u : users) {
      if (isCommunityUser(u)) {
        out.add(u);
      }
    }
    return out;
  }

  private static Boolean isCommunityUser(User u) {
    if (u == null || u.Id == null) {
      return false;
    }
    // Self-reg: UserType pode vir vazio no after insert; ContactId indica portal.
    if (String.isBlank(u.UserType)) {
      return u.ContactId != null;
    }
    return GaleraDaRedeUserPermsetService.COMMUNITY_USER_TYPES.contains(
      u.UserType
    );
  }
}