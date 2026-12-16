/**
 * Bootstrap assíncrono (permset + Jogador) após self-reg / User Ready.
 * Roda como Automated Process quando enfileirado pelo trigger do Platform Event.
 */
public without sharing class GaleraDaRedeUserBootstrapQueueable implements Queueable {
  private final Set<Id> userIds;

  public GaleraDaRedeUserBootstrapQueueable(Set<Id> userIds) {
    this.userIds = userIds == null ? new Set<Id>() : new Set<Id>(userIds);
  }

  public void execute(QueueableContext context) {
    if (userIds.isEmpty()) {
      return;
    }
    GaleraDaRedeUserPermsetService.assignJogadorPermsetByIds(userIds);
  }
}