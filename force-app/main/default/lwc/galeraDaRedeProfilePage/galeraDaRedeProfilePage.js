import { LightningElement } from 'lwc';
import getHomePayload from '@salesforce/apex/GaleraDaRedePlayerController.getHomePayload';
import { startGaleraLiveRefresh } from 'c/galeraDaRedeLiveRefresh';

export default class GaleraDaRedeProfilePage extends LightningElement {
  player;
  isLoading = true;
  loadError = '';
  isEditing = false;
  _stopLive;

  connectedCallback() {
    this.load();
    this._stopLive = startGaleraLiveRefresh(() => this.silentRefresh());
  }

  disconnectedCallback() {
    if (typeof this._stopLive === 'function') {
      this._stopLive();
      this._stopLive = null;
    }
  }

  get showEditor() {
    return this.isEditing && Boolean(this.player?.id);
  }

  async load() {
    this.isLoading = true;
    this.loadError = '';
    try {
      const payload = await getHomePayload();
      this.player = payload?.player || null;
    } catch (e) {
      this.loadError = this.resolveError(e);
      this.player = null;
    } finally {
      this.isLoading = false;
    }
  }

  async silentRefresh() {
    if (this.isLoading || this.isEditing) {
      return;
    }
    try {
      const payload = await getHomePayload();
      this.player = payload?.player || null;
    } catch (e) {
      // Mantém estado.
    }
  }

  handleEdit() {
    this.isEditing = true;
  }

  handleCancel() {
    this.isEditing = false;
  }

  handleSaved(event) {
    const updated = event.detail?.player;
    if (updated) {
      this.player = { ...updated };
    }
    this.isEditing = false;
  }

  resolveError(error) {
    const bodyMessage = error?.body?.message;
    if (typeof bodyMessage === 'string' && bodyMessage.trim()) {
      return bodyMessage;
    }
    if (typeof error?.message === 'string' && error.message.trim()) {
      return error.message;
    }
    return 'Não foi possível carregar o perfil.';
  }
}