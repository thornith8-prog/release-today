export function isBrowserOnline(): boolean {
  if (typeof navigator === 'undefined') return true;
  return navigator.onLine !== false;
}

export function shouldAutoRetryOnRecovery(state: {
  hasData: boolean;
  error: string | null;
  isLoading: boolean;
}): boolean {
  if (state.isLoading) return false;
  return Boolean(state.error) || !state.hasData;
}
