import { LightningElement, api } from 'lwc';
import saveProfile from '@salesforce/apex/GaleraDaRedePlayerController.saveProfile';
import saveFoto from '@salesforce/apex/GaleraDaRedePlayerController.saveFoto';

const LADO_OPTIONS = [
  { label: 'Esquerdo', value: 'Esquerdo' },
  { label: 'Direito', value: 'Direito' },
  { label: 'Meio', value: 'Meio' },
  { label: 'Qualquer', value: 'Ambos' }
];

const FUNCAO_DEFS = [
  {
    value: 'Levantador',
    title: 'Levantador (rede)',
    description: 'Organiza as jogadas, realiza levantamentos e normalmente permanece fixo na rede.'
  },
  {
    value: 'Ponteiro',
    title: 'Ponteiro (atacante)',
    description: 'Participa principalmente das ações ofensivas e dos ataques pelas laterais.'
  },
  {
    value: 'Libero',
    title: 'Líbero / Defensor',
    description: 'Atua principalmente na recepção, defesa e cobertura.'
  }
];

export default class GaleraDaRedePlayerProfile extends LightningElement {
  @api player;

  apelido = '';
  nomeCompleto = '';
  ladoPreferido = 'Ambos';
  selectedFuncoes = [];
  funcaoPrincipal = '';
  jogaFixoRede = false;
  isSaving = false;
  formError = '';
  formSuccess = '';
  funcoesError = '';
  initializedForId;

  get ladoOptions() {
    return LADO_OPTIONS;
  }

  get recordId() {
    return this.player?.id;
  }

  get hasRecord() {
    return Boolean(this.recordId);
  }

  get acceptedFormats() {
    return ['.png', '.jpg', '.jpeg', '.webp'];
  }

  get isBusy() {
    return this.isSaving;
  }

  get funcaoCards() {
    const selected = new Set(this.selectedFuncoes || []);
    return FUNCAO_DEFS.map((def) => {
      const isSelected = selected.has(def.value);
      return {
        ...def,
        isSelected,
        checked: isSelected,
        cardClass: isSelected
          ? 'funcao-card funcao-card--selected'
          : 'funcao-card',
        inputId: `funcao-${def.value}`
      };
    });
  }

  get showFuncaoPrincipal() {
    return (this.selectedFuncoes || []).length > 0;
  }

  get principalOptions() {
    return FUNCAO_DEFS.filter((d) =>
      (this.selectedFuncoes || []).includes(d.value)
    ).map((d) => ({
      label: d.title,
      value: d.value,
      buttonClass:
        d.value === this.funcaoPrincipal
          ? 'segmented__btn segmented__btn--active'
          : 'segmented__btn',
      pressed: d.value === this.funcaoPrincipal
    }));
  }

  get ladoButtons() {
    return LADO_OPTIONS.map((opt) => ({
      ...opt,
      buttonClass:
        opt.value === this.ladoPreferido
          ? 'segmented__btn segmented__btn--active'
          : 'segmented__btn',
      pressed: opt.value === this.ladoPreferido
    }));
  }

  get principalDisabled() {
    return this.isBusy || (this.selectedFuncoes || []).length <= 1;
  }

  renderedCallback() {
    if (!this.player?.id || this.initializedForId === this.player.id) {
      return;
    }
    this.initializedForId = this.player.id;
    this.apelido = this.player.apelido || '';
    this.nomeCompleto = this.player.nomeCompleto || '';
    this.ladoPreferido = this.player.ladoPreferido || 'Ambos';
    this.selectedFuncoes = Array.isArray(this.player.funcoes)
      ? [...this.player.funcoes]
      : [];
    this.funcaoPrincipal = this.player.funcaoPrincipal || '';
    this.jogaFixoRede = Boolean(this.player.jogaFixoRede);
    this.syncPrincipalWithSelection();
  }

  handleApelido(event) {
    this.apelido = event.target.value;
    this.clearMessages();
  }

  handleNome(event) {
    this.nomeCompleto = event.target.value;
    this.clearMessages();
  }

  handleLado(event) {
    const value = event.currentTarget?.dataset?.value || event.detail?.value;
    if (!value) {
      return;
    }
    this.ladoPreferido = value;
    this.clearMessages();
  }

  handleFuncaoToggle(event) {
    const value = event.currentTarget.dataset.value;
    if (!value) {
      return;
    }
    const set = new Set(this.selectedFuncoes || []);
    if (set.has(value)) {
      set.delete(value);
    } else {
      set.add(value);
      if (value === 'Levantador' && !this.jogaFixoRede) {
        // Sugestão não silenciosa: destaca o switch, sem marcar sozinho.
        this.formSuccess =
          'Dica: levantadores costumam jogar fixos na rede — marque a opção abaixo se for o seu caso.';
      }
    }
    this.selectedFuncoes = Array.from(set);
    this.syncPrincipalWithSelection();
    this.funcoesError = '';
    if (!this.formSuccess || !this.formSuccess.startsWith('Dica:')) {
      this.clearMessages();
    }
  }

  handlePrincipal(event) {
    if (this.principalDisabled) {
      return;
    }
    const value = event.currentTarget?.dataset?.value || event.detail?.value;
    if (!value) {
      return;
    }
    this.funcaoPrincipal = value;
    this.clearMessages();
  }

  handleFixoRede(event) {
    this.jogaFixoRede = event.target.checked;
    this.clearMessages();
  }

  syncPrincipalWithSelection() {
    const selected = this.selectedFuncoes || [];
    if (selected.length === 0) {
      this.funcaoPrincipal = '';
      return;
    }
    if (selected.length === 1) {
      this.funcaoPrincipal = selected[0];
      return;
    }
    if (!selected.includes(this.funcaoPrincipal)) {
      this.funcaoPrincipal = '';
    }
  }

  handleCancel() {
    this.dispatchEvent(new CustomEvent('cancel'));
  }

  async handleSubmit(event) {
    event.preventDefault();
    if (this.isSaving) {
      return;
    }
    this.clearMessages();
    this.funcoesError = '';

    if (!this.apelido?.trim()) {
      this.formError = 'Informe o apelido.';
      return;
    }
    if (!this.selectedFuncoes?.length) {
      this.funcoesError = 'Selecione pelo menos uma função em quadra.';
      this.formError = this.funcoesError;
      return;
    }
    if (!this.funcaoPrincipal) {
      this.formError = 'Informe a função principal.';
      return;
    }
    if (!this.selectedFuncoes.includes(this.funcaoPrincipal)) {
      this.formError =
        'A função principal deve estar entre as funções selecionadas.';
      return;
    }

    this.isSaving = true;
    try {
      const updated = await saveProfile({
        apelido: this.apelido,
        nomeCompleto: this.nomeCompleto,
        ladoPreferido: this.ladoPreferido,
        funcoes: this.selectedFuncoes,
        funcaoPrincipal: this.funcaoPrincipal,
        jogaFixoRede: this.jogaFixoRede
      });
      this.formSuccess = 'Perfil atualizado.';
      this.dispatchEvent(
        new CustomEvent('saved', { detail: { player: updated } })
      );
    } catch (error) {
      this.formError = this.resolveError(error);
    } finally {
      this.isSaving = false;
    }
  }

  async handleUploadFinished(event) {
    const files = event.detail.files || [];
    if (!files.length) {
      return;
    }
    this.clearMessages();
    this.isSaving = true;
    try {
      const updated = await saveFoto({ contentDocumentId: files[0].documentId });
      this.formSuccess = 'Foto atualizada.';
      this.dispatchEvent(
        new CustomEvent('saved', { detail: { player: updated } })
      );
    } catch (error) {
      this.formError = this.resolveError(error);
    } finally {
      this.isSaving = false;
    }
  }

  clearMessages() {
    this.formError = '';
    this.formSuccess = '';
  }

  resolveError(error) {
    const bodyMessage = error?.body?.message;
    if (typeof bodyMessage === 'string' && bodyMessage.trim()) {
      return bodyMessage;
    }
    if (typeof error?.message === 'string' && error.message.trim()) {
      return error.message;
    }
    return 'Não foi possível salvar. Tente novamente.';
  }
}