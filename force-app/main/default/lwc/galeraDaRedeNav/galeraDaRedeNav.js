import { LightningElement, api, wire } from 'lwc';
import { CurrentPageReference, NavigationMixin } from 'lightning/navigation';

const ITEMS = [
  { key: 'home', label: 'Home', gdr: 'home' },
  { key: 'grupos', label: 'Grupos', gdr: 'grupos' },
  { key: 'partidas', label: 'Partidas', gdr: 'partidas' },
  { key: 'avaliacoes', label: 'Avaliações', gdr: 'avaliacoes' },
  { key: 'perfil', label: 'Perfil', gdr: 'perfil' }
];

export default class GaleraDaRedeNav extends NavigationMixin(LightningElement) {
  @api activeKey;

  _wiredKey;

  @wire(CurrentPageReference)
  wiredPageRef(ref) {
    const gdr = ref?.state?.gdr || 'home';
    if (gdr === 'grupo') {
      this._wiredKey = 'grupos';
    } else if (gdr === 'partida') {
      this._wiredKey = 'partidas';
    } else {
      this._wiredKey = gdr;
    }
  }

  get currentKey() {
    return this.activeKey || this._wiredKey || 'home';
  }

  get items() {
    return ITEMS.map((item) => ({
      ...item,
      className:
        item.key === this.currentKey
          ? 'nav__link nav__link--active'
          : 'nav__link',
      ariaCurrent: item.key === this.currentKey ? 'page' : null
    }));
  }

  handleNavigate(event) {
    event.preventDefault();
    const gdr = event.currentTarget.dataset.gdr || 'home';
    this[NavigationMixin.Navigate]({
      type: 'comm__namedPage',
      attributes: { name: 'Home' },
      state: { gdr }
    });
  }
}