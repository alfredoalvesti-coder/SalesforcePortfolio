import { createElement } from 'lwc';
import GaleraDaRedeLogin from 'c/galeraDaRedeLogin';
import login from '@salesforce/apex/GaleraDaRedeAuthController.login';

jest.mock(
  '@salesforce/apex/GaleraDaRedeAuthController.login',
  () => ({
    default: jest.fn()
  }),
  { virtual: true }
);

jest.mock(
  '@salesforce/resourceUrl/GaleraDaRedeHero',
  () => '/mock/galera-hero.jpg',
  { virtual: true }
);

describe('c-galera-da-rede-login', () => {
  afterEach(() => {
    while (document.body.firstChild) {
      document.body.removeChild(document.body.firstChild);
    }
    jest.clearAllMocks();
  });

  function createComponent(props = {}) {
    const element = createElement('c-galera-da-rede-login', {
      is: GaleraDaRedeLogin
    });
    Object.assign(element, props);
    document.body.appendChild(element);
    return element;
  }

  async function flushPromises() {
    return Promise.resolve();
  }

  function usernameInput(element) {
    return element.shadowRoot.querySelector('input[name="username"]');
  }

  function passwordInput(element) {
    return element.shadowRoot.querySelector('input[name="password"]');
  }

  async function fillCredentials(element, user, pass) {
    const username = usernameInput(element);
    const password = passwordInput(element);
    username.value = user;
    username.dispatchEvent(new CustomEvent('input'));
    password.value = pass;
    password.dispatchEvent(new CustomEvent('input'));
    await flushPromises();
  }

  it('renders branded fields and actions', async () => {
    const element = createComponent();
    await flushPromises();

    expect(
      element.shadowRoot.querySelector('.brand__title').textContent
    ).toContain('Galera');
    expect(usernameInput(element)).not.toBeNull();
    expect(passwordInput(element)).not.toBeNull();
    expect(
      element.shadowRoot.querySelector('button[type="submit"]')
    ).not.toBeNull();
    expect(
      element.shadowRoot.querySelector('a.btn--secondary').getAttribute('href')
    ).toBe('/SelfRegister');
    expect(
      element.shadowRoot
        .querySelector('.form-meta__link')
        .getAttribute('href')
    ).toBe('/ForgotPassword');
  });

  it('uses Builder-configured navigation URLs when valid', async () => {
    const element = createComponent({
      forgotPasswordUrl: '/ForgotPasswordCustom',
      selfRegisterUrl: '/RegisterCustom',
      slogan: 'Slogan customizado'
    });
    await flushPromises();

    expect(element.shadowRoot.querySelector('.brand__slogan').textContent).toBe(
      'Slogan customizado'
    );
    expect(
      element.shadowRoot
        .querySelector('.form-meta__link')
        .getAttribute('href')
    ).toBe('/ForgotPasswordCustom');
    expect(
      element.shadowRoot.querySelector('a.btn--secondary').getAttribute('href')
    ).toBe('/RegisterCustom');
  });

  it('ignores unsafe external URLs from Builder properties', async () => {
    const element = createComponent({
      forgotPasswordUrl: 'https://evil.example/reset',
      selfRegisterUrl: '//evil.example/register'
    });
    await flushPromises();

    expect(
      element.shadowRoot
        .querySelector('.form-meta__link')
        .getAttribute('href')
    ).toBe('/ForgotPassword');
    expect(
      element.shadowRoot.querySelector('a.btn--secondary').getAttribute('href')
    ).toBe('/SelfRegister');
  });

  it('toggles password visibility', async () => {
    const element = createComponent();
    await flushPromises();

    const password = passwordInput(element);
    const toggle = element.shadowRoot.querySelector('.field__toggle');

    expect(password.type).toBe('password');
    toggle.click();
    await flushPromises();
    expect(passwordInput(element).type).toBe('text');
    expect(toggle.getAttribute('aria-label')).toBe('Ocultar senha');

    toggle.click();
    await flushPromises();
    expect(passwordInput(element).type).toBe('password');
  });

  it('validates required fields without calling Apex', async () => {
    const element = createComponent();
    await flushPromises();

    element.shadowRoot
      .querySelector('form')
      .dispatchEvent(
        new CustomEvent('submit', { bubbles: true, cancelable: true })
      );
    await flushPromises();

    expect(login).not.toHaveBeenCalled();
    const errors = [
      ...element.shadowRoot.querySelectorAll('.field__error')
    ].map((node) => node.textContent);
    expect(errors.some((text) => text.includes('e-mail'))).toBe(true);
    expect(errors.some((text) => text.includes('senha'))).toBe(true);
  });

  it('calls native login and redirects on success', async () => {
    login.mockResolvedValue('/galeradarede/');
    const assignSpy = jest.fn();
    const originalLocation = window.location;
    Object.defineProperty(window, 'location', {
      configurable: true,
      value: { ...originalLocation, assign: assignSpy }
    });

    const element = createComponent({ startUrl: '/home' });
    await flushPromises();
    await fillCredentials(element, 'jogador@example.com', 'SenhaForte1');

    element.shadowRoot
      .querySelector('form')
      .dispatchEvent(
        new CustomEvent('submit', { bubbles: true, cancelable: true })
      );
    await flushPromises();
    await flushPromises();

    expect(login).toHaveBeenCalledWith({
      username: 'jogador@example.com',
      password: 'SenhaForte1',
      startUrl: '/home'
    });
    expect(assignSpy).toHaveBeenCalledWith('/galeradarede/');

    Object.defineProperty(window, 'location', {
      configurable: true,
      value: originalLocation
    });
  });

  it('shows accessible form error when Apex login fails', async () => {
    login.mockRejectedValue({
      body: { message: 'Credenciais inválidas.' }
    });
    const element = createComponent();
    await flushPromises();
    await fillCredentials(element, 'jogador@example.com', 'errada');

    element.shadowRoot
      .querySelector('form')
      .dispatchEvent(
        new CustomEvent('submit', { bubbles: true, cancelable: true })
      );
    await flushPromises();
    await flushPromises();

    const alert = element.shadowRoot.querySelector('.form-error');
    expect(alert).not.toBeNull();
    expect(alert.getAttribute('role')).toBe('alert');
    expect(alert.textContent).toContain('Credenciais inválidas');
  });
});
