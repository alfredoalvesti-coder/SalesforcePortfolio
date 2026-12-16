import { createElement } from 'lwc';
import GaleraDaRedeHome from 'c/galeraDaRedeHome';
import getHomePayload from '@salesforce/apex/GaleraDaRedePlayerController.getHomePayload';

jest.mock(
  '@salesforce/apex/GaleraDaRedePlayerController.getHomePayload',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  'c/galeraDaRedeLiveRefresh',
  () => ({ startGaleraLiveRefresh: jest.fn(() => () => {}) }),
  { virtual: true }
);
jest.mock('lightning/navigation', () => {
  const Navigate = Symbol('Navigate');
  const CurrentPageReference = jest.fn();
  const NavigationMixin = (Base) =>
    class extends Base {
      [Navigate]() {}
    };
  NavigationMixin.Navigate = Navigate;
  return { NavigationMixin, CurrentPageReference };
}, { virtual: true });

const PAYLOAD = {
  player: {
    id: 'a00XX0000000001',
    codigo: 'JDR-00001',
    apelido: 'Neto',
    nomeCompleto: 'Alfredo',
    ladoPreferido: 'Ambos',
    fotoUrl: null,
    mediaGeralLabel: '4.0',
    hasScores: true,
    totalNotas: 2
  },
  skills: [
    {
      id: 'a01XX0000000001',
      name: 'Saque',
      codigo: 'SAQUE',
      ordem: 1,
      media: 4,
      mediaLabel: '4.0',
      hasScore: true
    }
  ],
  pendingRatingsCount: 3
};

describe('c-galera-da-rede-home', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('renders compact home with pending card', async () => {
    getHomePayload.mockResolvedValue(PAYLOAD);
    const element = createElement('c-galera-da-rede-home', {
      is: GaleraDaRedeHome
    });
    document.body.appendChild(element);

    await Promise.resolve();
    await Promise.resolve();

    const greeting = element.shadowRoot.querySelector('.home__greeting');
    expect(greeting.textContent).toBe('Olá, Neto');
    expect(
      element.shadowRoot.querySelector('c-galera-da-rede-player-card')
    ).not.toBeNull();
    expect(
      element.shadowRoot.querySelector('c-galera-da-rede-skills-catalog')
    ).not.toBeNull();
    expect(
      element.shadowRoot.querySelector('c-galera-da-rede-ratings-pending')
    ).not.toBeNull();
    expect(
      element.shadowRoot.querySelector('c-galera-da-rede-ratings')
    ).toBeNull();
    expect(
      element.shadowRoot.querySelector('c-galera-da-rede-matches')
    ).toBeNull();
  });

  it('shows alert when payload fails', async () => {
    getHomePayload.mockRejectedValue({ body: { message: 'Falha home' } });
    const element = createElement('c-galera-da-rede-home', {
      is: GaleraDaRedeHome
    });
    document.body.appendChild(element);

    await Promise.resolve();
    await Promise.resolve();

    const alert = element.shadowRoot.querySelector('.home__alert');
    expect(alert.textContent).toBe('Falha home');
  });
});
