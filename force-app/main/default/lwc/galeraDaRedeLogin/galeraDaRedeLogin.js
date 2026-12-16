import { LightningElement, api } from 'lwc';
import heroImage from '@salesforce/resourceUrl/GaleraDaRedeHero';
import login from '@salesforce/apex/GaleraDaRedeAuthController.login';

const DEFAULT_SLOGAN = 'Conecta quem vive o vôlei.';
const DEFAULT_FORGOT = '/ForgotPassword';
const DEFAULT_REGISTER = '/SelfRegister';
const DEFAULT_START = '/';

export default class GaleraDaRedeLogin extends LightningElement {
  @api forgotPasswordUrl = DEFAULT_FORGOT;
  @api selfRegisterUrl = DEFAULT_REGISTER;
  @api startUrl = DEFAULT_START;
  @api slogan = DEFAULT_SLOGAN;

  username = '';
  password = '';
  showPassword = false;
  isLoading = false;
  usernameError = '';
  passwordError = '';
  formError = '';

  heroImageUrl = heroImage;

  get resolvedSlogan() {
    return this.slogan?.trim() || DEFAULT_SLOGAN;
  }

  get resolvedForgotPasswordUrl() {
    return this.normalizePath(this.forgotPasswordUrl, DEFAULT_FORGOT);
  }

  get resolvedSelfRegisterUrl() {
    return this.normalizePath(this.selfRegisterUrl, DEFAULT_REGISTER);
  }

  get resolvedStartUrl() {
    return this.normalizePath(this.startUrl, DEFAULT_START);
  }

  get passwordInputType() {
    return this.showPassword ? 'text' : 'password';
  }

  get passwordToggleLabel() {
    return this.showPassword ? 'Ocultar senha' : 'Mostrar senha';
  }

  get usernameInvalid() {
    return Boolean(this.usernameError);
  }

  get passwordInvalid() {
    return Boolean(this.passwordError);
  }

  get usernameFieldClass() {
    return this.usernameError
      ? 'field__control field__control--error'
      : 'field__control';
  }

  get passwordFieldClass() {
    return this.passwordError
      ? 'field__control field__control--error'
      : 'field__control';
  }

  handleUsernameInput(event) {
    this.username = event.target.value;
    this.usernameError = '';
    this.formError = '';
  }

  handlePasswordInput(event) {
    this.password = event.target.value;
    this.passwordError = '';
    this.formError = '';
  }

  togglePasswordVisibility() {
    this.showPassword = !this.showPassword;
  }

  async handleSubmit(event) {
    event.preventDefault();
    if (this.isLoading) {
      return;
    }

    this.formError = '';
    if (!this.validateForm()) {
      return;
    }

    this.isLoading = true;
    try {
      const redirectUrl = await login({
        username: this.username.trim(),
        password: this.password,
        startUrl: this.resolvedStartUrl
      });
      if (redirectUrl) {
        this.redirect(redirectUrl);
        return;
      }
      this.formError =
        'Não foi possível entrar. Verifique seus dados e tente novamente.';
    } catch (error) {
      this.formError = this.resolveErrorMessage(error);
    } finally {
      this.isLoading = false;
    }
  }

  validateForm() {
    let isValid = true;
    const trimmedUsername = this.username.trim();

    if (!trimmedUsername) {
      this.usernameError = 'Informe seu e-mail ou usuário.';
      isValid = false;
    } else {
      this.usernameError = '';
    }

    if (!this.password) {
      this.passwordError = 'Informe sua senha.';
      isValid = false;
    } else {
      this.passwordError = '';
    }

    return isValid;
  }

  normalizePath(value, fallback) {
    if (typeof value !== 'string' || !value.trim()) {
      return fallback;
    }
    const trimmed = value.trim();
    if (
      trimmed.startsWith('/') &&
      !trimmed.startsWith('//') &&
      !trimmed.includes('://')
    ) {
      return trimmed;
    }
    return fallback;
  }

  resolveErrorMessage(error) {
    const bodyMessage = error?.body?.message;
    if (typeof bodyMessage === 'string' && bodyMessage.trim()) {
      return bodyMessage;
    }
    if (typeof error?.message === 'string' && error.message.trim()) {
      return error.message;
    }
    return 'Não foi possível entrar. Verifique seus dados e tente novamente.';
  }

  redirect(url) {
    window.location.assign(url);
  }
}