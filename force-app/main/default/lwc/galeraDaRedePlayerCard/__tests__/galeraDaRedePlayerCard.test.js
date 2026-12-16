import { createElement } from 'lwc';
import GaleraDaRedePlayerCard from 'c/galeraDaRedePlayerCard';

describe('c-galera-da-rede-player-card', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
  });

  it('shows player data and fires edit', () => {
    const element = createElement('c-galera-da-rede-player-card', {
      is: GaleraDaRedePlayerCard
    });
    element.player = {
      id: 'a00XX0000000001',
      codigo: 'JDR-00001',
      apelido: 'Neto',
      nomeCompleto: 'Alfredo',
      ladoPreferido: 'Direito'
    };
    element.showEditAction = true;
    document.body.appendChild(element);

    expect(element.shadowRoot.querySelector('.card__title').textContent).toBe(
      'Neto'
    );

    const handler = jest.fn();
    element.addEventListener('edit', handler);
    element.shadowRoot.querySelector('.card__action').click();
    expect(handler).toHaveBeenCalledTimes(1);
  });
});
