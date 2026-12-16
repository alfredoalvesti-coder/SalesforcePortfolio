import { LightningElement, api, wire } from 'lwc';
import { CurrentPageReference, NavigationMixin } from 'lightning/navigation';
import isGuest from '@salesforce/user/isGuest';
import getHomePayload from '@salesforce/apex/GaleraDaRedePlayerController.getHomePayload';
import { startGaleraLiveRefresh } from 'c/galeraDaRedeLiveRefresh';

const DEFAULT_WELCOME = 'Bem-vindo à Galera da Rede';

export default class GaleraDaRedeHome extends NavigationMixin(LightningElement) {
  @api welcomeTitle = DEFAULT_WELCOME;

  player;
  skills = [];
  pendingRatingsCount = 0;
  isLoading = true;
  loadError = '';
  currentView = 'home';
  grupoId;
  partidaId;
  _stopLive;
  requiresLogin = false;

  @wire(CurrentPageReference)
  handlePageRef(ref) {
    const gdr = ref?.state?.gdr;
    this.currentView = gdr || 'home';
    this.grupoId = ref?.state?.grupoId || null;
    this.partidaId = ref?.state?.partidaId || null;
  }

  connectedCallback() {
    if (isGuest) {
      this.requiresLogin = true;
      this.isLoading = false;
      this.redirectToLogin();
      return;
    }
    this.loadHome();
    this._stopLive = startGaleraLiveRefresh(() => this.silentRefresh());
  }

  redirectToLogin() {
    this[NavigationMixin.Navigate]({
      type: 'comm__loginPage',
      attributes: { actionName: 'login' }
    });
  }

  disconnectedCallback() {
    if (typeof this._stopLive === 'function') {
      this._stopLive();
      this._stopLive = null;
    }
  }

  get title() {
    return this.welcomeTitle?.trim() || DEFAULT_WELCOME;
  }

  get greeting() {
    const apelido = this.player?.apelido;
    return apelido ? `Olá, ${apelido}` : 'Olá';
  }

  get showHome() {
    return this.currentView === 'home';
  }
  get showGrupos() {
    return this.currentView === 'grupos';
  }
  get showGrupo() {
    return this.currentView === 'grupo';
  }
  get showPartidas() {
    return this.currentView === 'partidas';
  }
  get showPartida() {
    return this.currentView === 'partida';
  }
  get showAvaliacoes() {
    return this.currentView === 'avaliacoes';
  }
  get showPerfil() {
    return this.currentView === 'perfil';
  }

  get navActiveKey() {
    if (this.currentView === 'grupo') return 'grupos';
    if (this.currentView === 'partida') return 'partidas';
    return this.currentView || 'home';
  }

  async loadHome() {
    this.isLoading = true;
    this.loadError = '';
    try {
      const payload = await getHomePayload();
      this.player = payload?.player || null;
      this.skills = payload?.skills || [];
      this.pendingRatingsCount = payload?.pendingRatingsCount || 0;
    } catch (error) {
      this.loadError = this.resolveError(error);
      this.player = null;
      this.skills = [];
      this.pendingRatingsCount = 0;
    } finally {
      this.isLoading = false;
    }
  }

  async silentRefresh() {
    if (this.isLoading || !this.showHome) {
      return;
    }
    try {
      const payload = await getHomePayload();
      this.player = payload?.player || null;
      this.skills = payload?.skills || [];
      this.pendingRatingsCount = payload?.pendingRatingsCount || 0;
    } catch (e) {
      // Mantém estado.
    }
  }

  resolveError(error) {
    const bodyMessage = error?.body?.message;
    if (typeof bodyMessage === 'string' && bodyMessage.trim()) {
      return bodyMessage;
    }
    if (typeof error?.message === 'string' && error.message.trim()) {
      return error.message;
    }
    return 'Não foi possível carregar a home. Tente novamente.';
  }
}