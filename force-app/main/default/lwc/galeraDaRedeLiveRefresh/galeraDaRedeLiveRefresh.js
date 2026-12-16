/**
 * Atualização ao vivo para Experience Cloud.
 * Polling com pause em aba oculta + empApi quando disponível.
 */
import {
  subscribe,
  unsubscribe,
  onError,
  isEmpEnabled
} from 'lightning/empApi';

const CHANNEL = '/event/GaleraDaRede_Refresh__e';
const DEFAULT_INTERVAL_MS = 4000;
const MIN_GAP_MS = 1200;

function isUserTyping() {
  if (typeof document === 'undefined') {
    return false;
  }
  const el = document.activeElement;
  if (!el) {
    return false;
  }
  const tag = (el.tagName || '').toLowerCase();
  if (tag === 'textarea' || tag === 'select') {
    return true;
  }
  if (tag === 'input') {
    const type = (el.type || 'text').toLowerCase();
    return ![
      'button',
      'submit',
      'checkbox',
      'radio',
      'file',
      'reset',
      'hidden',
      'image'
    ].includes(type);
  }
  return Boolean(el.isContentEditable);
}

/**
 * @param {(meta?: {source: string, payload?: object}) => Promise<void>|void} callback
 * @param {{intervalMs?: number}} [options]
 * @returns {() => void} stop
 */
export function startGaleraLiveRefresh(callback, options = {}) {
  const intervalMs = options.intervalMs || DEFAULT_INTERVAL_MS;
  let stopped = false;
  let inFlight = false;
  let lastRun = 0;
  let subscription = null;
  let timer = null;

  const run = async (meta) => {
    if (stopped || inFlight || typeof callback !== 'function') {
      return;
    }
    if (meta?.source === 'poll' && typeof document !== 'undefined' && document.hidden) {
      return;
    }
    // Evita re-render enquanto o usuário digita (senão o cursor sai do input).
    if (isUserTyping()) {
      return;
    }
    const now = Date.now();
    if (now - lastRun < MIN_GAP_MS) {
      return;
    }
    inFlight = true;
    lastRun = now;
    try {
      await callback(meta);
    } catch (e) {
      // Próximo ciclo tenta de novo.
    } finally {
      inFlight = false;
    }
  };

  const onVisibility = () => {
    if (typeof document !== 'undefined' && !document.hidden) {
      run({ source: 'visibility' });
    }
  };

  if (typeof window !== 'undefined') {
    timer = window.setInterval(() => run({ source: 'poll' }), intervalMs);
  }
  if (typeof document !== 'undefined') {
    document.addEventListener('visibilitychange', onVisibility);
  }

  const startEmp = async () => {
    try {
      const enabled = await isEmpEnabled();
      if (!enabled || stopped) {
        return;
      }
      onError(() => {
        // Mantém só o polling.
      });
      subscription = await subscribe(CHANNEL, -1, (message) => {
        run({
          source: 'event',
          payload: message?.data?.payload
        });
      });
    } catch (e) {
      // Experience Cloud costuma bloquear empApi; polling cobre.
    }
  };
  startEmp();

  return () => {
    stopped = true;
    if (timer && typeof window !== 'undefined') {
      window.clearInterval(timer);
    }
    if (typeof document !== 'undefined') {
      document.removeEventListener('visibilitychange', onVisibility);
    }
    if (subscription) {
      unsubscribe(subscription).catch(() => {});
      subscription = null;
    }
  };
}