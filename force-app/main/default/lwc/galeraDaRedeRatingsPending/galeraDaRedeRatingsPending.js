import { LightningElement, api } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';

export default class GaleraDaRedeRatingsPending extends NavigationMixin(
  LightningElement
) {
  @api pendingCount = 0;

  get countLabel() {
    const n = Number(this.pendingCount) || 0;
    if (n <= 0) {
      return 'Nenhuma avaliação pendente';
    }
    return n === 1
      ? '1 jogador aguardando sua avaliação'
      : `${n} jogadores aguardando sua avaliação`;
  }

  get ctaLabel() {
    return Number(this.pendingCount) > 0
      ? 'Avaliar agora'
      : 'Ver avaliações';
  }

  handleOpen() {
    this[NavigationMixin.Navigate]({
      type: 'comm__namedPage',
      attributes: { name: 'Home' },
      state: { gdr: 'avaliacoes' }
    });
  }
}