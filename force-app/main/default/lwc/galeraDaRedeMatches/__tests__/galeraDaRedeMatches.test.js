import { createElement } from 'lwc';
import GaleraDaRedeMatches from 'c/galeraDaRedeMatches';
import listMyGroups from '@salesforce/apex/GaleraDaRedeGroupController.listMyGroups';
import listMyMatchesPaged from '@salesforce/apex/GaleraDaRedeMatchHubController.listMyMatchesPaged';

jest.mock(
  '@salesforce/apex/GaleraDaRedeGroupController.listMyGroups',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/GaleraDaRedeMatchHubController.listMyMatchesPaged',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/GaleraDaRedeMatchHubController.createMatch',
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
  const NavigationMixin = (Base) =>
    class extends Base {
      [Navigate]() {}
    };
  NavigationMixin.Navigate = Navigate;
  return { NavigationMixin, CurrentPageReference: jest.fn() };
}, { virtual: true });

async function flush() {
  return new Promise((r) => setTimeout(r, 0));
}

describe('c-galera-da-rede-matches', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('shows empty state', async () => {
    listMyGroups.mockResolvedValue([]);
    listMyMatchesPaged.mockResolvedValue({
      records: [],
      totalCount: 0,
      pageNumber: 1,
      pageSize: 12,
      hasMore: false
    });

    const el = createElement('c-galera-da-rede-matches', {
      is: GaleraDaRedeMatches
    });
    document.body.appendChild(el);
    await flush();
    await flush();

    expect(el.shadowRoot.textContent).toContain('Nenhuma partida');
  });
});
