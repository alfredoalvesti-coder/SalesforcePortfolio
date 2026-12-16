import { startGaleraLiveRefresh } from 'c/galeraDaRedeLiveRefresh';

jest.mock('lightning/empApi', () => ({
  subscribe: jest.fn(() => Promise.resolve({})),
  unsubscribe: jest.fn(() => Promise.resolve()),
  onError: jest.fn(),
  isEmpEnabled: jest.fn(() => Promise.resolve(false))
}));

describe('galeraDaRedeLiveRefresh', () => {
  beforeEach(() => {
    jest.useFakeTimers();
  });

  afterEach(() => {
    jest.useRealTimers();
  });

  it('polls callback while tab is visible and stops on dispose', async () => {
    const callback = jest.fn(() => Promise.resolve());
    Object.defineProperty(document, 'hidden', {
      configurable: true,
      get: () => false
    });

    const stop = startGaleraLiveRefresh(callback, { intervalMs: 1000 });
    expect(typeof stop).toBe('function');

    await Promise.resolve();
    jest.advanceTimersByTime(1000);
    await Promise.resolve();
    expect(callback).toHaveBeenCalled();

    const calls = callback.mock.calls.length;
    stop();
    jest.advanceTimersByTime(3000);
    await Promise.resolve();
    expect(callback.mock.calls.length).toBe(calls);
  });
});
