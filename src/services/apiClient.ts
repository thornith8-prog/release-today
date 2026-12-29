import { Env } from '../core/env';
import { AppPrefsStorage, AuthStorage } from '../core/storage';
import {
  extractMustChangePassword,
  isKeycloakNotConfiguredResponse,
  isPasswordChangeRequiredResponse,
} from '../utils/authFlowUtils';

export interface ApiResponse<T = unknown> {
  status: number | null;
  ok: boolean;
  body: T | null;
  statusText: string;
}

class ApiClient {
  private authToken: string | null = AuthStorage.accessToken;
  private language: 'en' | 'km' = AppPrefsStorage.getLanguage();
  private mustChangePassword: boolean = Boolean(AuthStorage.user?.mustChangePassword);
  private refreshPromise: Promise<boolean> | null = null;
  private inFlightGets = new Map<string, Promise<ApiResponse<unknown>>>();
  private currentUserIdGetter: (() => string | undefined) | null = null;
  private sessionExpiredHandler: (() => void) | null = null;
  private authUnavailableHandler: (() => void) | null = null;
  private passwordChangeRequiredHandler: (() => void) | null = null;
  private networkStatusHandler: ((online: boolean) => void) | null = null;

  setAuthToken(token: string | null): void {
    this.authToken = token && token.length > 0 ? token : null;
  }

  setLanguage(lang: 'en' | 'km'): void {
    this.language = lang === 'km' ? 'km' : 'en';
  }

  getLanguage(): 'en' | 'km' {
    return this.language || AppPrefsStorage.getLanguage();
  }

  private getEffectiveAuthToken(): string | null {
    if (this.authToken && this.authToken.length > 0) {
      return this.authToken;
    }
    const stored = AuthStorage.accessToken;
    if (stored && stored.length > 0) {
      this.authToken = stored;
      return stored;
    }
    return null;
  }

  setMustChangePassword(required: boolean): void {
    this.mustChangePassword = required;
  }

  setUserIdGetter(getter: () => string | undefined): void {
    this.currentUserIdGetter = getter;
  }

  setSessionExpiredHandler(handler: (() => void) | null): void {
    this.sessionExpiredHandler = handler;
  }

  setAuthUnavailableHandler(handler: (() => void) | null): void {
    this.authUnavailableHandler = handler;
  }

  setPasswordChangeRequiredHandler(handler: (() => void) | null): void {
    this.passwordChangeRequiredHandler = handler;
  }

  setNetworkStatusHandler(handler: ((online: boolean) => void) | null): void {
    this.networkStatusHandler = handler;
  }

  private getCurrentUserId(): string | undefined {
    const fromState = this.currentUserIdGetter?.();
    if (fromState && fromState.length > 0) return fromState;
    const stored = AuthStorage.user?.userId;
    return stored && stored.length > 0 ? stored : undefined;
  }

  private isPublicAuthEndpoint(path: string): boolean {
    return (
      path.endsWith(Env.refreshPath) ||
      path.endsWith(Env.loginPath) ||
      path.endsWith(Env.registerPath) ||
      path.endsWith(Env.verifyEmailPath) ||
      path.endsWith(Env.resendOtpPath) ||
      path.endsWith(Env.googleLoginPath) ||
      path.endsWith(Env.linkedinLoginPath) ||
      path.endsWith(Env.telegramLoginPath)
    );
  }

  private isStrictAuthEndpoint(path: string): boolean {
    return (
      path === Env.authMePath ||
      path === Env.deleteAccountPath ||
      path === Env.setNewPasswordPath ||
      path === Env.profilePath ||
      path.startsWith(`${Env.profilePath}/`) ||
      path === `${Env.adsPath}/preference` ||
      path === Env.memoryPath ||
      path.startsWith(`${Env.memoryPath}/`) ||
      path === Env.userPromptsPath ||
      path.startsWith(`${Env.userPromptsPath}/`) ||
      path === '/bot' ||
      path.startsWith('/bot/') ||
      path === Env.botStatusPath ||
      path === Env.botJoinPath ||
      path === Env.botLeavePath ||
      path.startsWith(Env.topicsPath) ||
      path.startsWith('/admin')
    );
  }

  private buildUrl(
    path: string,
    query?: Record<string, string | number | boolean | undefined>,
    overrideBase?: string,
  ): string {
    const normalizedPath = path.startsWith('/') ? path : `/${path}`;
    const base = overrideBase ?? Env.requestBase;
    const isAbsolute = /^https?:\/\//i.test(base);
    const url = isAbsolute
      ? new URL(`${base}${normalizedPath}`)
      : new URL(`${base}${normalizedPath}`, window.location.origin);

    if (query) {
      for (const [k, v] of Object.entries(query)) {
        if (v !== undefined && v !== null) {
          url.searchParams.set(k, String(v));
        }
      }
    }
    return isAbsolute ? url.toString() : `${url.pathname}${url.search}`;
  }

  private async refreshAccessToken(): Promise<boolean> {
    if (this.mustChangePassword) return false;
    const refreshToken = AuthStorage.refreshToken;
    if (!refreshToken) return false;

    if (this.refreshPromise) {
      return this.refreshPromise;
    }

    this.refreshPromise = (async () => {
      try {
        const res = await this.rawFetch('POST', Env.refreshPath, {
          body: { refresh_token: refreshToken },
          skipAuthHeaders: true,
        });
        if (isPasswordChangeRequiredResponse(res.status, res.body)) {
          this.mustChangePassword = true;
          this.passwordChangeRequiredHandler?.();
          return false;
        }
        if (isKeycloakNotConfiguredResponse(res.status, res.body)) {
          this.clearSessionForAuthUnavailable();
          return false;
        }
        if (!res.ok || !res.body || typeof res.body !== 'object') {
          return false;
        }

        const json = res.body as Record<string, unknown>;
        const dataMap =
          json.data && typeof json.data === 'object'
            ? (json.data as Record<string, unknown>)
            : json;

        const newAccessToken = String(dataMap.access_token ?? json.access_token ?? '');
        const newRefreshToken = String(dataMap.refresh_token ?? refreshToken);
        const rawExpires =
          dataMap.expiresIn ?? dataMap.expires_in ?? json.expiresIn ?? json.expires_in;
        const expiresIn =
          typeof rawExpires === 'number'
            ? rawExpires
            : parseInt(String(rawExpires ?? '300'), 10) || 300;

        if (!newAccessToken) return false;

        this.authToken = newAccessToken;
        if (extractMustChangePassword(json)) {
          this.mustChangePassword = true;
          this.passwordChangeRequiredHandler?.();
        }
        AuthStorage.saveToken({
          accessToken: newAccessToken,
          refreshToken: newRefreshToken || undefined,
          expiresInSeconds: expiresIn,
        });
        return true;
      } catch {
        return false;
      } finally {
        this.refreshPromise = null;
      }
    })();

    return this.refreshPromise;
  }

  private clearExpiredToken(): void {
    const hadSession = Boolean(this.authToken || AuthStorage.accessToken || AuthStorage.user);
    this.authToken = null;
    this.mustChangePassword = false;
    AuthStorage.clearTokens();
    if (hadSession) {
      this.sessionExpiredHandler?.();
    }
  }

  private clearSessionForAuthUnavailable(): void {
    const hadSession = Boolean(this.authToken || AuthStorage.accessToken || AuthStorage.user);
    this.authToken = null;
    this.mustChangePassword = false;
    AuthStorage.clear();
    if (hadSession) {
      this.authUnavailableHandler?.();
    }
  }

  private async ensureFreshTokenIfNeeded(path: string): Promise<void> {
    if (this.isPublicAuthEndpoint(path) || this.mustChangePassword) return;
    const token = this.getEffectiveAuthToken();
    if (!token && AuthStorage.refreshToken && this.isStrictAuthEndpoint(path)) {
      const refreshed = await this.refreshAccessToken();
      if (!refreshed && !this.mustChangePassword) {
        this.clearExpiredToken();
      }
      return;
    }
    if (token && AuthStorage.expiresAt && AuthStorage.isAccessTokenExpired) {
      const refreshed = await this.refreshAccessToken();
      if (!refreshed && !this.mustChangePassword) {
        this.clearExpiredToken();
      }
    }
  }

  private async rawFetch<T = unknown>(
    method: 'GET' | 'POST' | 'PUT' | 'DELETE',
    path: string,
    options?: {
      query?: Record<string, string | number | boolean | undefined>;
      body?: unknown;
      skipAuthHeaders?: boolean;
      overrideBase?: string;
      keepalive?: boolean;
      silentNetworkError?: boolean;
      language?: 'en' | 'km';
    },
  ): Promise<ApiResponse<T>> {
    if (typeof navigator !== 'undefined' && navigator.onLine === false) {
      this.networkStatusHandler?.(false);
      return {
        status: null,
        ok: false,
        body: null,
        statusText: 'No internet connection. Waiting to reconnect…',
      };
    }

    const controller = new AbortController();
    const timer = window.setTimeout(() => controller.abort(), Env.timeoutMs);

    try {
      const hasBody = (method === 'POST' || method === 'PUT') && options?.body !== undefined;
      const isFormData = typeof FormData !== 'undefined' && options?.body instanceof FormData;
      const activeLanguage = options?.language ?? this.getLanguage();
      const headers: Record<string, string> = {
        Accept: 'application/json',
        'Accept-Language': activeLanguage,
      };

      if (hasBody && !isFormData) {
        headers['Content-Type'] = 'application/json';
      }

      const skipAuth = options?.skipAuthHeaders || this.isPublicAuthEndpoint(path);
      if (!skipAuth) {
        const activeToken = this.getEffectiveAuthToken();
        if (activeToken) {
          headers['Authorization'] = `Bearer ${activeToken}`;
        }
        const uid = this.getCurrentUserId();
        if (uid) {
          headers['X-User-Id'] = uid;
        }
      }

      const response = await fetch(this.buildUrl(path, options?.query, options?.overrideBase), {
        method,
        headers,
        body: hasBody
          ? isFormData
            ? (options?.body as FormData)
            : JSON.stringify(options?.body)
          : undefined,
        cache:
          this.isStrictAuthEndpoint(path) || options?.language !== undefined
            ? 'no-store'
            : undefined,
        keepalive: options?.keepalive,
        signal: controller.signal,
      });

      this.networkStatusHandler?.(true);

      const text = await response.text();
      let parsedBody: unknown = null;
      if (text.trim().length > 0) {
        try {
          parsedBody = JSON.parse(text);
        } catch {
          parsedBody = text;
        }
      }

      return {
        status: response.status,
        ok: response.ok,
        body: parsedBody as T | null,
        statusText: response.statusText,
      };
    } catch (err) {
      const isAbort = err instanceof Error && err.name === 'AbortError';
      const isOfflineNow = typeof navigator !== 'undefined' && navigator.onLine === false;
      // If a direct cross-origin request fails (e.g. an unlisted Vercel preview branch origin
      // blocked by CORS), fall back once to the same-origin /api serverless proxy.
      if (!isAbort && !isOfflineNow && !options?.overrideBase && !Env.useProxy) {
        window.clearTimeout(timer);
        return this.rawFetch<T>(method, path, {
          ...options,
          overrideBase: Env.proxyBase,
        });
      }

      if (!options?.silentNetworkError) {
        this.networkStatusHandler?.(false);
      }

      const message = isOfflineNow
        ? 'No internet connection. Waiting to reconnect…'
        : isAbort
          ? 'Request timed out. Waiting for connection…'
          : 'Unable to reach server. Please check your connection and try again.';
      return {
        status: null,
        ok: false,
        body: null,
        statusText: message,
      };
    } finally {
      window.clearTimeout(timer);
    }
  }

  private async requestWithRetry<T = unknown>(
    method: 'GET' | 'POST' | 'PUT' | 'DELETE',
    path: string,
    options?: {
      query?: Record<string, string | number | boolean | undefined>;
      body?: unknown;
      overrideBase?: string;
      keepalive?: boolean;
      silentNetworkError?: boolean;
      language?: 'en' | 'km';
    },
  ): Promise<ApiResponse<T>> {
    await this.ensureFreshTokenIfNeeded(path);
    const hadToken = Boolean(this.getEffectiveAuthToken());

    const res = await this.rawFetch<T>(method, path, options);

    if (isPasswordChangeRequiredResponse(res.status, res.body)) {
      this.mustChangePassword = true;
      this.passwordChangeRequiredHandler?.();
      return res;
    }

    if (isKeycloakNotConfiguredResponse(res.status, res.body)) {
      this.clearSessionForAuthUnavailable();
      if (!this.isPublicAuthEndpoint(path) && !this.isStrictAuthEndpoint(path) && hadToken) {
        return this.rawFetch<T>(method, path, options);
      }
      return res;
    }

    if (res.status === 401 && !this.isPublicAuthEndpoint(path)) {
      const canAttemptRefresh =
        !this.mustChangePassword && path !== Env.setNewPasswordPath;
      if (canAttemptRefresh) {
        const refreshed = await this.refreshAccessToken();
        if (refreshed) {
          const retried = await this.rawFetch<T>(method, path, options);
          if (isPasswordChangeRequiredResponse(retried.status, retried.body)) {
            this.mustChangePassword = true;
            this.passwordChangeRequiredHandler?.();
          }
          return retried;
        }
        // If refresh revealed PASSWORD_CHANGE_REQUIRED, keep the gated token and let UI handle it
        if (this.mustChangePassword) {
          return res;
        }
      }

      if (hadToken) {
        this.clearExpiredToken();
        if (this.isStrictAuthEndpoint(path)) {
          return res;
        }
        return this.rawFetch<T>(method, path, options);
      }
    }

    return res;
  }

  get<T = unknown>(
    path: string,
    query?: Record<string, string | number | boolean | undefined>,
    requestOptions?: { overrideBase?: string; language?: 'en' | 'km' },
  ): Promise<ApiResponse<T>> {
    const effectiveLang = requestOptions?.language ?? this.getLanguage();
    const authScope = this.isPublicAuthEndpoint(path)
      ? 'public'
      : `${this.getEffectiveAuthToken() ? 'auth' : 'anon'}:${this.getCurrentUserId() ?? ''}`;
    const dedupeKey = `${this.buildUrl(path, query, requestOptions?.overrideBase)}|${authScope}|lang:${effectiveLang}`;
    const existing = this.inFlightGets.get(dedupeKey);
    if (existing) {
      return existing as Promise<ApiResponse<T>>;
    }
    const promise = this.requestWithRetry<T>('GET', path, {
      query,
      overrideBase: requestOptions?.overrideBase,
      language: requestOptions?.language,
    }).finally(() => {
      if (this.inFlightGets.get(dedupeKey) === promise) {
        this.inFlightGets.delete(dedupeKey);
      }
    });
    this.inFlightGets.set(dedupeKey, promise as Promise<ApiResponse<unknown>>);
    return promise;
  }

  post<T = unknown>(
    path: string,
    body?: unknown,
    query?: Record<string, string | number | boolean | undefined>,
    requestOptions?: { keepalive?: boolean; silentNetworkError?: boolean },
  ): Promise<ApiResponse<T>> {
    return this.requestWithRetry<T>('POST', path, {
      body,
      query,
      keepalive: requestOptions?.keepalive,
      silentNetworkError: requestOptions?.silentNetworkError,
    });
  }

  put<T = unknown>(
    path: string,
    body?: unknown,
    query?: Record<string, string | number | boolean | undefined>,
  ): Promise<ApiResponse<T>> {
    return this.requestWithRetry<T>('PUT', path, { body, query });
  }

  delete<T = unknown>(
    path: string,
    query?: Record<string, string | number | boolean | undefined>,
  ): Promise<ApiResponse<T>> {
    return this.requestWithRetry<T>('DELETE', path, { query });
  }
}

export const apiClient = new ApiClient();
