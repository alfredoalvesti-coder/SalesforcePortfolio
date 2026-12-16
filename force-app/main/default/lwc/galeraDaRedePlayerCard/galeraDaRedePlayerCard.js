import { LightningElement, api } from 'lwc';

export default class GaleraDaRedePlayerCard extends LightningElement {
  @api player;
  @api editing = false;
  /** Só na página de perfil; na home o card é só leitura. */
  @api showEditAction = false;

  get hasPlayer() {
    return Boolean(this.player?.id);
  }

  get displayName() {
    return this.player?.apelido || 'Jogador';
  }

  get fullName() {
    return this.player?.nomeCompleto || 'Nome completo ainda não informado';
  }

  get ladoLabel() {
    const lado = this.player?.ladoPreferido || 'Ambos';
    return lado === 'Ambos' ? 'Qualquer' : lado;
  }

  get funcaoLabel() {
    return this.player?.funcaoPrincipalLabel || null;
  }

  get hasFuncao() {
    return Boolean(this.funcaoLabel);
  }

  get redeLabel() {
    return this.player?.jogaFixoRede ? 'Fixo na rede' : null;
  }

  get hasRede() {
    return Boolean(this.redeLabel);
  }

  get codigo() {
    return this.player?.codigo || '';
  }

  get hasFoto() {
    return Boolean(this.player?.fotoUrl);
  }

  get hasScores() {
    return Boolean(this.player?.hasScores);
  }

  get mediaLabel() {
    if (this.hasScores && this.player?.mediaGeralLabel) {
      return `${this.player.mediaGeralLabel} / 5`;
    }
    return 'Sem avaliações ainda';
  }

  get totalNotas() {
    return this.player?.totalNotas || 0;
  }

  get initials() {
    const source = this.displayName.trim();
    if (!source) {
      return 'JD';
    }
    const parts = source.split(/\s+/).filter(Boolean);
    if (parts.length === 1) {
      return parts[0].slice(0, 2).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  handleEdit() {
    this.dispatchEvent(new CustomEvent('edit'));
  }
}