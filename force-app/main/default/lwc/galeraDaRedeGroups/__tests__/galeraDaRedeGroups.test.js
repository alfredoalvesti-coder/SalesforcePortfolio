import { createElement } from 'lwc';
import GaleraDaRedeGroups from 'c/galeraDaRedeGroups';
import listMyGroups from '@salesforce/apex/GaleraDaRedeGroupController.listMyGroups';

jest.mock(
  '@salesforce/apex/GaleraDaRedeGroupController.listMyGroups',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/GaleraDaRedeGroupController.createGroup',
  () => ({ default: jest.fn() }),
  { virtual: true }
);
jest.mock(
  '@salesforce/apex/GaleraDaRedeGroupController.joinByCode',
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

const GROUPS = [
  {
    id: 'a03XX0000000001',
    name: 'Rede da Praia',
    descricao: 'Grupo',
    papel: 'Organizador',
    isOrganizador: true,
    codigoConvite: 'ABCD1234',
    memberCount: 3
  }
];

async function flushPromises() {
  return new Promise((resolve) => setTimeout(resolve, 0));
}

describe('c-galera-da-rede-groups', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  it('renders summary cards without member list', async () => {
    listMyGroups.mockResolvedValue(GROUPS);
    const el = createElement('c-galera-da-rede-groups', {
      is: GaleraDaRedeGroups
    });
    document.body.appendChild(el);
    await flushPromises();
    await flushPromises();

    expect(el.shadowRoot.textContent).toContain('Rede da Praia');
    expect(el.shadowRoot.textContent).toContain('3 membros');
    expect(el.shadowRoot.querySelector('.groups__members')).toBeNull();
  });
});
