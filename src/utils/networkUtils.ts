export function isBrowserOnline(): boolean {
  if (typeof navigator === 'undefined') return true;
  return navigator.onLine !== false;
}

const NETWORK_ERROR_PATTERNS = [
  /no internet/i,
  /offline/i,
  /unable to reach server/i,
  /failed to fetch/i,
  /networkerror/i,
  /network request failed/i,
  /load failed/i,
  /request timed out/i,
  /err_internet_disconnected/i,
  /err_network_changed/i,
  /check your connection/i,
];

export function isLikelyNetworkError(err: unknown): boolean {
  if (!err) return false;
  if (typeof err === 'string') {
    return NETWORK_ERROR_PATTERNS.some((re) => re.test(err));
  }
  if (err instanceof Error) {
    if (err.name === 'AbortError' || err.name === 'TypeError') {
      return NETWORK_ERROR_PATTERNS.some((re) => re.test(err.message)) || err.name === 'AbortError';
    }
    return NETWORK_ERROR_PATTERNS.some((re) => re.test(err.message));
  }
  return false;
}

export function shouldAutoRetryOnRecovery(state: {
  hasData: boolean;
  error: string | null;
  isLoading: boolean;
}): boolean {
  if (state.isLoading) return false;
  return Boolean(state.error) || !state.hasData;
}
