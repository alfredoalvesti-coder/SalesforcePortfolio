import { LightningElement } from 'lwc';
import { NavigationMixin } from 'lightning/navigation';
import listMyGroups from '@salesforce/apex/GaleraDaRedeGroupController.listMyGroups';
import createGroup from '@salesforce/apex/GaleraDaRedeGroupController.createGroup';
import joinByCode from '@salesforce/apex/GaleraDaRedeGroupController.joinByCode';
import { startGaleraLiveRefresh } from 'c/galeraDaRedeLiveRefresh';

export default class GaleraDaRedeGroups extends NavigationMixin(LightningElement) {
  groupsRaw = [];
  isLoading = true;
  isBusy = false;
  loadError = '';
  actionError = '';
  actionSuccess = '';
  mode = null;
  createNome = '';
  createDescricao = '';
  createMaxMembros = 20;
  joinCodigo = '';
  searchTerm = '';
  _stopLive;

  connectedCallback() {
    this.loadGroups();
    this._stopLive = startGaleraLiveRefresh(() => this.silentRefresh());
  }

  disconnectedCallback() {
    if (typeof this._stopLive === 'function') {
      this._stopLive();
      this._stopLive = null;
    }
  }

  get hasGroups() {
    return this.filteredGroups.length > 0;
  }

  get filteredGroups() {
    const term = (this.searchTerm || '').trim().toLowerCase();
    let rows = this.groupsRaw || [];
    if (term) {
      rows = rows.filter(
        (g) =>
          (g.name || '').toLowerCase().includes(term) ||
          (g.descricao || '').toLowerCase().includes(term)
      );
    }
    return rows.map((group) => {
      const count = group.memberCount || 0;
      const avatars = this.buildAvatarsFromMembers(group);
      const shown = avatars.length;
      const more = Math.max(0, count - shown);
      const descricao = (group.descricao || '').trim();
      return {
        ...group,
        papelLabel: group.isOrganizador
          ? 'Organizador'
          : group.isMembro
            ? 'Membro'
            : 'Disponível',
        hasDescricao: Boolean(descricao),
        descricaoLabel: descricao.length > 48 ? `${descricao.slice(0, 45)}…` : descricao,
        jogadoresLabel: (() => {
          const max = group.maxMembros || 20;
          const unit = count === 1 ? 'jogador' : 'jogadores';
          return `${count} / ${max} ${unit}`;
        })(),
        avatars,
        hasMoreMembers: more > 0,
        moreLabel: `+${more} membros`
      };
    });
  }

  buildAvatarsFromMembers(group) {
    const previews = Array.isArray(group.previewMembers) ? group.previewMembers : [];
    return previews.slice(0, 4).map((member, index) => ({
      key: `${group.id || 'g'}-${index}`,
      letter: (member.initial || member.apelido || '?').toString().charAt(0).toUpperCase()
    }));
  }

  get showCreateForm() {
    return this.mode === 'create';
  }
  get showJoinForm() {
    return this.mode === 'join';
  }

  async loadGroups() {
    this.isLoading = true;
    this.loadError = '';
    try {
      this.groupsRaw = (await listMyGroups()) || [];
    } catch (error) {
      this.loadError = this.resolveError(error);
      this.groupsRaw = [];
    } finally {
      this.isLoading = false;
    }
  }

  async silentRefresh() {
    if (this.isBusy || this.isLoading || this.mode) {
      return;
    }
    try {
      this.groupsRaw = (await listMyGroups()) || [];
    } catch (e) {
      // Mantém estado.
    }
  }

  handleSearch(e) {
    this.searchTerm = e.target.value || '';
  }
  handleShowCreate() {
    this.mode = 'create';
    this.clearMessages();
  }
  handleShowJoin() {
    this.mode = 'join';
    this.clearMessages();
  }
  handleCancelForms() {
    this.mode = null;
    this.createNome = '';
    this.createDescricao = '';
    this.createMaxMembros = 20;
    this.joinCodigo = '';
  }
  handleCreateNome(e) {
    this.createNome = e.target.value;
  }
  handleCreateDescricao(e) {
    this.createDescricao = e.target.value;
  }
  handleCreateMaxMembros(e) {
    this.createMaxMembros = Number(e.target.value);
  }
  handleJoinCodigo(e) {
    this.joinCodigo = e.target.value;
  }

  async handleCreateSubmit(e) {
    e.preventDefault();
    this.isBusy = true;
    this.clearMessages();
    try {
      const created = await createGroup({
        nome: this.createNome,
        descricao: this.createDescricao,
        maxMembros: this.createMaxMembros
      });
      this.handleCancelForms();
      this.actionSuccess = 'Grupo criado.';
      await this.loadGroups();
      if (created?.id) {
        this.openGroup(created.id);
      }
    } catch (err) {
      this.actionError = this.resolveError(err);
    } finally {
      this.isBusy = false;
    }
  }

  async handleJoinSubmit(e) {
    e.preventDefault();
    this.isBusy = true;
    this.clearMessages();
    try {
      const joined = await joinByCode({ codigo: this.joinCodigo });
      this.handleCancelForms();
      this.actionSuccess = 'Você entrou no grupo.';
      await this.loadGroups();
      if (joined?.id) {
        this.openGroup(joined.id);
      }
    } catch (err) {
      this.actionError = this.resolveError(err);
    } finally {
      this.isBusy = false;
    }
  }

  handleOpen(e) {
    this.openGroup(e.currentTarget.dataset.id);
  }

  openGroup(grupoId) {
    this[NavigationMixin.Navigate]({
      type: 'comm__namedPage',
      attributes: { name: 'Home' },
      state: { gdr: 'grupo', grupoId }
    });
  }

  clearMessages() {
    this.actionError = '';
    this.actionSuccess = '';
  }

  resolveError(error) {
    const bodyMessage = error?.body?.message;
    if (typeof bodyMessage === 'string' && bodyMessage.trim()) {
      return bodyMessage;
    }
    if (typeof error?.message === 'string' && error.message.trim()) {
      return error.message;
    }
    return 'Não foi possível concluir a operação.';
  }
}