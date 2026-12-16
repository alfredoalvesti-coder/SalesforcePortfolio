import { createElement } from 'lwc';
import GaleraDaRedePlayerProfile from 'c/galeraDaRedePlayerProfile';
import saveProfile from '@salesforce/apex/GaleraDaRedePlayerController.saveProfile';

jest.mock(
  '@salesforce/apex/GaleraDaRedePlayerController.saveProfile',
  () => ({ default: jest.fn() }),
  { virtual: true }
);

jest.mock(
  '@salesforce/apex/GaleraDaRedePlayerController.saveFoto',
  () => ({ default: jest.fn() }),
  { virtual: true }
);

describe('c-galera-da-rede-player-profile', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('saves profile and emits saved', async () => {
    saveProfile.mockResolvedValue({
      id: 'a00XX0000000001',
      apelido: 'Netinho',
      nomeCompleto: 'Alfredo',
      ladoPreferido: 'Ambos',
      funcoes: ['Ponteiro'],
      funcaoPrincipal: 'Ponteiro',
      jogaFixoRede: false
    });

    const element = createElement('c-galera-da-rede-player-profile', {
      is: GaleraDaRedePlayerProfile
    });
    element.player = {
      id: 'a00XX0000000001',
      apelido: 'Neto',
      nomeCompleto: 'Alfredo',
      ladoPreferido: 'Ambos',
      funcoes: ['Ponteiro'],
      funcaoPrincipal: 'Ponteiro',
      jogaFixoRede: false
    };
    document.body.appendChild(element);

    await Promise.resolve();

    const handler = jest.fn();
    element.addEventListener('saved', handler);

    const form = element.shadowRoot.querySelector('form');
    form.dispatchEvent(
      new CustomEvent('submit', { bubbles: true, cancelable: true })
    );

    await Promise.resolve();
    await Promise.resolve();

    expect(saveProfile).toHaveBeenCalled();
    expect(handler).toHaveBeenCalledTimes(1);
  });
});
