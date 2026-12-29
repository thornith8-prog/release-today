import React, {
  createContext,
  useCallback,
  useContext,
  useEffect,
  useMemo,
  useRef,
  useState,
} from 'react';
import { useLocation, useNavigate } from 'react-router-dom';

import { trackSearch } from '../core/analytics';
import {
  AppPrefsStorage,
  AuthStorage,
  FeedCacheStorage,
  ProfileStorage,
  SettingsStorage,
  type ThemePreference,
} from '../core/storage';
import { type LanguageCode, translate } from '../core/translations';
import { apiClient } from '../services/apiClient';
import {
  AdsRepository,
  ApiException,
  AuthRepository,
  NewsRepository,
  ProfileRepository,
  TopicRepository,
} from '../services/repositories';
import {
  type AppUser,
  type ArticleData,
  type AuthActionResult,
  type AuthTokenResult,
  type PartnerItem,
  type PublicAdsConfig,
  type SettingItem,
  type TopicItem,
  type UserAdPreference,
  type UserProfile,
  getAuthDisplayName,
} from '../types/models';
import { isKeycloakNotConfiguredMessage } from '../utils/authFlowUtils';
import { haveArticlesChanged, havePartnersChanged } from '../utils/articleFeedUtils';
import { clearFailedImages } from '../utils/imageUtils';
import { isBrowserOnline, shouldAutoRetryOnRecovery } from '../utils/networkUtils';
import {
  type TelegramWidgetUser,
  parseTelegramAuthResultFromUrl,
  stripTelegramAuthResultFromUrl,
} from '../utils/oauthUtils';
import type { ReaderFontSize } from '../utils/readingUtils';
import { detectBrowserRegionLanguage, parseRegionResponse } from '../utils/regionUtils';

export type AuthDialogMode = 'signIn' | 'signUp' | 'verifyCode';

export interface TelegramWebApp {
  initData?: string;
  initDataUnsafe?: {
    user?: {
      first_name?: string;
      last_name?: string;
      username?: string;
      photo_url?: string;
      is_premium?: boolean;
    };
  };
  version?: string;
  platform?: string;
  colorScheme?: string;
  isExpanded?: boolean;
  viewportHeight?: number;
  ready?: () => void;
  expand?: () => void;
  close?: () => void;
  openLink?: (url: string) => void;
  showAlert?: (message: string) => void;
  showConfirm?: (message: string, cb?: (ok: boolean) => void) => void;
  MainButton?: {
    show?: () => void;
    hide?: () => void;
    setText?: (text: string) => void;
  };
  BackButton?: {
    show?: () => void;
    hide?: () => void;
  };
}

declare global {
  interface Window {
    Telegram?: {
      WebApp?: TelegramWebApp;
    };
  }
}

export type ToastType = 'info' | 'success' | 'error';

interface ToastItem {
  id: number;
  message: string;
  type: ToastType;
}

interface AppContextValue {
  // Localization
  language: LanguageCode;
  setLanguage: (code: LanguageCode) => void;
  t: (key: string, params?: Record<string, string | number>) => string;

  // Appearance
  themeMode: ThemePreference;
  setThemeMode: (mode: ThemePreference) => void;
  christmasTheme: boolean;
  setChristmasTheme: (enabled: boolean) => void;
  readerFontSize: ReaderFontSize;
  setReaderFontSize: (size: ReaderFontSize) => void;

  // Sidebar & Navigation
  sidebarOpen: boolean;
  toggleSidebar: () => void;
  mobileDrawerOpen: boolean;
  setMobileDrawerOpen: (open: boolean) => void;

  // Search bar coordination
  activeTopicId: number | null;
  setActiveTopicId: (id: number | null) => void;
  registerSearchSubmitHandler: (handler: ((query: string) => void) | null) => void;
  submitSearch: (query: string) => void;

  // Auth & User
  user: AppUser | null;
  mustChangePassword: boolean;
  pendingTempPassword: string;
  sessionExpiredNotice: string | null;
  clearSessionExpiredNotice: () => void;
  loginWithEmail: (username: string, password: string) => Promise<AuthTokenResult>;
  completeOAuthCodeLogin: (
    provider: 'google' | 'linkedin',
    options: { code: string; redirectUri: string },
  ) => Promise<AuthTokenResult>;
  loginWithTelegramWidget: (payload: TelegramWidgetUser) => Promise<AuthTokenResult>;
  completeForcedPasswordChange: (
    currentPassword: string,
    newPassword: string,
    confirmPassword: string,
  ) => Promise<AuthTokenResult>;
  registerWithEmail: (email: string, password: string) => Promise<AuthActionResult>;
  verifyEmailOtp: (
    email: string,
    otpCode: string,
    password?: string,
  ) => Promise<AuthActionResult & { signedIn: boolean }>;
  resendVerificationOtp: (email: string) => Promise<string>;
  syncUserProfile: (profile: UserProfile) => void;
  userProfile: UserProfile | null;
  profileLoading: boolean;
  profileMissing: boolean;
  profileError: string | null;
  refreshUserProfile: (options?: {
    force?: boolean;
    expectedUserId?: string;
  }) => Promise<UserProfile | null>;
  logout: () => void;
  deleteAccount: () => Promise<void>;

  // Topics
  topics: TopicItem[];
  topicsLoadingMore: boolean;
  topicsError: string | null;
  topicsHasMore: boolean;
  loadTopics: () => Promise<void>;
  loadMoreTopics: () => Promise<void>;
  deleteTopic: (topicId: number) => Promise<boolean>;

  // Home data (permanent across navigation)
  homeArticles: ArticleData[];
  homeLoading: boolean;
  homeError: string | null;
  loadHomeArticles: () => Promise<void>;
  partners: PartnerItem[];
  partnersLoading: boolean;
  partnersError: string | null;
  loadPartners: () => Promise<void>;

  // Dynamic settings cache
  settingsMap: Record<string, SettingItem>;

  // Display Ads configuration (from GET /ads)
  adsConfig: PublicAdsConfig | null;
  adsLoading: boolean;
  refreshAdsConfig: () => Promise<void>;
  updateUserAdPreference: (adsEnabled: boolean) => Promise<UserAdPreference>;

  // Telegram Mini App
  isInTelegram: boolean;
  telegramInitialized: boolean;
  telegramWebApp: TelegramWebApp | null;

  // Modals & Toasts
  authDialogOpen: boolean;
  authDialogMode: AuthDialogMode;
  openAuthDialog: (mode?: AuthDialogMode) => void;
  closeAuthDialog: () => void;
  contactDialogOpen: boolean;
  openContactDialog: () => void;
  closeContactDialog: () => void;
  profileDialogOpen: boolean;
  openProfileDialog: () => void;
  closeProfileDialog: () => void;
  showToast: (message: string, type?: ToastType) => void;
  toasts: ToastItem[];

  // Internet connectivity & auto-recovery
  isOnline: boolean;
  justReconnected: boolean;
  onlineRecoveryCount: number;
  retryConnection: () => void;
}

const AppContext = createContext<AppContextValue | null>(null);

const TOPICS_LIMIT = 10;

export function AppProvider({ children }: { children: React.ReactNode }) {
  const navigate = useNavigate();
  const location = useLocation();

  // Language (auto-detected from region: KH -> km, else en; overridable manually)
  const [language, setLanguageState] = useState<LanguageCode>(() => {
    const initialLang = AppPrefsStorage.getLanguage();
    apiClient.setLanguage(initialLang);
    return initialLang;
  });
  const languageRef = useRef<LanguageCode>(language);
  languageRef.current = language;

  const setLanguage = useCallback((code: LanguageCode) => {
    languageRef.current = code;
    apiClient.setLanguage(code);
    setLanguageState(code);
    AppPrefsStorage.setLanguage(code);
    document.documentElement.lang = code;
  }, []);

  useEffect(() => {
    apiClient.setLanguage(language);
    document.documentElement.lang = language;
  }, [language]);

  const t = useCallback(
    (key: string, params?: Record<string, string | number>) => translate(language, key, params),
    [language],
  );

  // Theme mode
  const [themeMode, setThemeModeState] = useState<ThemePreference>(() =>
    AppPrefsStorage.getThemeMode(),
  );
  const [systemDark, setSystemDark] = useState<boolean>(() =>
    typeof window !== 'undefined' && window.matchMedia
      ? window.matchMedia('(prefers-color-scheme: dark)').matches
      : false,
  );

  useEffect(() => {
    if (!window.matchMedia) return;
    const mq = window.matchMedia('(prefers-color-scheme: dark)');
    const listener = (e: MediaQueryListEvent) => setSystemDark(e.matches);
    mq.addEventListener('change', listener);
    return () => mq.removeEventListener('change', listener);
  }, []);

  const resolvedDark = themeMode === 'dark' || (themeMode === 'system' && systemDark);

  useEffect(() => {
    const root = document.documentElement;
    if (resolvedDark) {
      root.classList.add('dark');
    } else {
      root.classList.remove('dark');
    }
  }, [resolvedDark]);

  const setThemeMode = useCallback((mode: ThemePreference) => {
    setThemeModeState(mode);
    AppPrefsStorage.setThemeMode(mode);
  }, []);

  // Christmas seasonal theme (enabled by default, toggleable in Settings)
  const [christmasTheme, setChristmasThemeState] = useState<boolean>(() =>
    AppPrefsStorage.getChristmasTheme(),
  );

  useEffect(() => {
    const root = document.documentElement;
    if (christmasTheme) {
      root.classList.add('theme-christmas');
    } else {
      root.classList.remove('theme-christmas');
    }
  }, [christmasTheme]);

  const setChristmasTheme = useCallback((enabled: boolean) => {
    setChristmasThemeState(enabled);
    AppPrefsStorage.setChristmasTheme(enabled);
  }, []);

  // Reader typography preference
  const [readerFontSize, setReaderFontSizeState] = useState<ReaderFontSize>(() =>
    AppPrefsStorage.getReaderFontSize(),
  );

  const setReaderFontSize = useCallback((size: ReaderFontSize) => {
    setReaderFontSizeState(size);
    AppPrefsStorage.setReaderFontSize(size);
  }, []);

  // Sidebar
  const [sidebarOpen, setSidebarOpen] = useState<boolean>(() =>
    AppPrefsStorage.getSidebarOpen(),
  );
  const [mobileDrawerOpen, setMobileDrawerOpen] = useState(false);
  const toggleSidebar = useCallback(() => {
    setSidebarOpen((prev) => {
      const next = !prev;
      AppPrefsStorage.setSidebarOpen(next);
      return next;
    });
  }, []);

  // User session
  const [user, setUser] = useState<AppUser | null>(() => {
    const stored = AuthStorage.user;
    const hasToken = Boolean(AuthStorage.accessToken || AuthStorage.refreshToken);
    if (!stored || !hasToken) {
      if (stored && !hasToken) {
        AuthStorage.clear();
      }
      return null;
    }
    return {
      name: getAuthDisplayName(stored),
      provider: AuthStorage.provider,
      userId: stored.userId,
      email: stored.email,
      isVerified: stored.isVerified,
      mustChangePassword: Boolean(stored.mustChangePassword),
      avatarUrl: stored.avatarUrl,
    };
  });

  const [mustChangePassword, setMustChangePassword] = useState<boolean>(() => {
    const hasToken = Boolean(AuthStorage.accessToken || AuthStorage.refreshToken);
    return hasToken && Boolean(AuthStorage.user?.mustChangePassword);
  });
  const [sessionVerified, setSessionVerified] = useState<boolean>(
    () => !Boolean(AuthStorage.accessToken && AuthStorage.user),
  );
  const [pendingTempPassword, setPendingTempPassword] = useState<string>('');
  const [userProfile, setUserProfile] = useState<UserProfile | null>(() => {
    const hasToken = Boolean(AuthStorage.accessToken || AuthStorage.refreshToken);
    if (!hasToken) return null;
    return ProfileStorage.get(AuthStorage.user?.userId);
  });
  const [profileLoading, setProfileLoading] = useState<boolean>(false);
  const [profileMissing, setProfileMissing] = useState<boolean>(false);
  const [profileError, setProfileError] = useState<string | null>(null);
  const [sessionExpiredNotice, setSessionExpiredNotice] = useState<string | null>(null);
  const clearSessionExpiredNotice = useCallback(() => setSessionExpiredNotice(null), []);

  useEffect(() => {
    apiClient.setUserIdGetter(() => user?.userId);
  }, [user]);

  useEffect(() => {
    apiClient.setMustChangePassword(mustChangePassword);
  }, [mustChangePassword]);

  // Topics
  const [topics, setTopics] = useState<TopicItem[]>([]);
  const [topicsLoadingMore, setTopicsLoadingMore] = useState(false);
  const [topicsError, setTopicsError] = useState<string | null>(null);
  const [topicsHasMore, setTopicsHasMore] = useState(true);
  const topicsOffsetRef = useRef(0);
  const topicsTotalRef = useRef<number | null>(null);
  const topicsRequestIdRef = useRef(0);

  const loadTopics = useCallback(async () => {
    const requestId = ++topicsRequestIdRef.current;
    topicsOffsetRef.current = 0;
    setTopicsHasMore(true);
    setTopicsError(null);
    try {
      const res = await TopicRepository.topics(TOPICS_LIMIT, 0);
      if (requestId !== topicsRequestIdRef.current) return;
      const page = res.data?.items ?? [];
      setTopics(page);
      const total = res.data?.total ?? 0;
      topicsTotalRef.current = total;
      topicsOffsetRef.current = page.length;
      setTopicsHasMore(page.length < total);
    } catch (err) {
      if (requestId !== topicsRequestIdRef.current) return;
      const msg = err instanceof Error ? err.message.trim() : '';
      setTopicsError(msg || 'Failed to load topics.');
    }
  }, []);

  const loadMoreTopics = useCallback(async () => {
    if (topicsLoadingMore || !topicsHasMore) return;
    setTopicsLoadingMore(true);
    try {
      const offset = topicsOffsetRef.current;
      const res = await TopicRepository.topics(TOPICS_LIMIT, offset);
      const page = res.data?.items ?? [];
      setTopics((prev) => {
        const seen = new Set(prev.map((p) => p.id).filter((id) => id !== undefined));
        const merged = [...prev];
        for (const item of page) {
          if (item.id === undefined || !seen.has(item.id)) {
            merged.push(item);
          }
        }
        return merged;
      });
      const total = res.data?.total ?? topicsTotalRef.current ?? 0;
      topicsTotalRef.current = total;
      topicsOffsetRef.current = offset + page.length;
      setTopicsHasMore(page.length > 0 && topicsOffsetRef.current < total);
    } catch (err) {
      const msg = err instanceof Error ? err.message.trim() : '';
      setTopicsError(msg || 'Failed to load topics.');
    } finally {
      setTopicsLoadingMore(false);
    }
  }, [topicsHasMore, topicsLoadingMore]);

  const deleteTopic = useCallback(async (topicId: number): Promise<boolean> => {
    try {
      const ok = await TopicRepository.deleteTopic(topicId);
      if (ok) {
        setTopics((prev) => prev.filter((t) => t.id !== topicId));
        if (topicsTotalRef.current !== null && topicsTotalRef.current > 0) {
          topicsTotalRef.current -= 1;
        }
      }
      return ok;
    } catch {
      return false;
    }
  }, []);

  const hydratedProfileUserRef = useRef<string | null>(null);
  const verifiedSessionTokenRef = useRef<string | null>(null);
  const profileGenerationRef = useRef<number>(0);
  const profileInFlightRef = useRef<{ uid: string; promise: Promise<UserProfile | null> } | null>(
    null,
  );
  const userProfileRef = useRef<UserProfile | null>(userProfile);
  userProfileRef.current = userProfile;
  const profileMissingRef = useRef<boolean>(profileMissing);
  profileMissingRef.current = profileMissing;

  const syncUserProfile = useCallback((profile: UserProfile) => {
    const existing = AuthStorage.user;
    const summary = {
      userId: profile.userId || existing?.userId || '',
      username: profile.username || existing?.username || '',
      email: profile.email || existing?.email,
      role: profile.role || existing?.role || 'USER_ROLE',
      isActive: profile.isActive,
      isVerified: profile.isVerified,
      firstName: profile.firstName ?? undefined,
      lastName: profile.lastName ?? undefined,
      avatarUrl: profile.avatarUrl ?? undefined,
    };
    const scopedId = summary.userId || existing?.userId || summary.email || 'signed-in';
    ProfileStorage.save(profile, summary.userId || existing?.userId);
    hydratedProfileUserRef.current = scopedId;
    setUserProfile(profile);
    setProfileMissing(false);
    setProfileError(null);
    AuthStorage.saveUser(summary);
    setUser((prev) => {
      const next = {
        name: getAuthDisplayName(summary),
        provider: prev?.provider ?? 'email',
        userId: summary.userId || prev?.userId,
        email: summary.email ?? prev?.email,
        isVerified: summary.isVerified,
        avatarUrl: summary.avatarUrl,
      };
      if (
        prev &&
        prev.name === next.name &&
        prev.provider === next.provider &&
        prev.userId === next.userId &&
        prev.email === next.email &&
        prev.isVerified === next.isVerified &&
        prev.avatarUrl === next.avatarUrl
      ) {
        return prev;
      }
      return next;
    });
  }, []);

  const refreshUserProfile = useCallback(
    async (options?: { force?: boolean; expectedUserId?: string }): Promise<UserProfile | null> => {
      const hasSession = Boolean(AuthStorage.accessToken || AuthStorage.refreshToken);
      if (!hasSession) return null;

      const uid =
        options?.expectedUserId ||
        AuthStorage.user?.userId ||
        userRef.current?.userId ||
        AuthStorage.user?.email ||
        userRef.current?.email ||
        'signed-in';

      if (
        !options?.force &&
        hydratedProfileUserRef.current === uid &&
        (userProfileRef.current !== null || profileMissingRef.current)
      ) {
        return userProfileRef.current;
      }

      if (profileInFlightRef.current && profileInFlightRef.current.uid === uid) {
        return profileInFlightRef.current.promise;
      }

      const generation = profileGenerationRef.current;
      setProfileLoading(true);
      setProfileError(null);

      const promise = ProfileRepository.get()
        .then((profile) => {
          if (generation !== profileGenerationRef.current) return null;
          syncUserProfile(profile);
          return profile;
        })
        .catch((err) => {
          if (generation !== profileGenerationRef.current) return null;
          if (err instanceof ApiException && err.statusCode === 404) {
            hydratedProfileUserRef.current = uid;
            ProfileStorage.clear(options?.expectedUserId || AuthStorage.user?.userId);
            setUserProfile(null);
            setProfileMissing(true);
            setProfileError(null);
            return null;
          }
          const msg = err instanceof Error ? err.message.trim() : '';
          setProfileError(msg || t('profile_load_failed'));
          return null;
        })
        .finally(() => {
          if (profileInFlightRef.current?.uid === uid && generation === profileGenerationRef.current) {
            profileInFlightRef.current = null;
          }
          if (generation === profileGenerationRef.current) {
            setProfileLoading(false);
          }
        });

      profileInFlightRef.current = { uid, promise };
      return promise;
    },
    [syncUserProfile, t],
  );

  const activatePasswordChangeGate = useCallback(() => {
    apiClient.setMustChangePassword(true);
    setMustChangePassword(true);
    setProfileDialogOpen(false);
    setAuthDialogOpen(false);
    const existing = AuthStorage.user;
    if (existing) {
      AuthStorage.saveUser({ ...existing, mustChangePassword: true });
    }
    setUser((prev) => (prev ? { ...prev, mustChangePassword: true } : prev));
  }, []);

  // Validate existing session via GET /auth/me (catches 401 TOKEN_EXPIRED and 200 must_change_password: true)
  useEffect(() => {
    const token = AuthStorage.accessToken;
    if (!token || user === null) {
      verifiedSessionTokenRef.current = null;
      setSessionVerified(true);
      return;
    }
    if (verifiedSessionTokenRef.current === token) return;
    verifiedSessionTokenRef.current = token;
    setSessionVerified(false);

    let cancelled = false;
    void AuthRepository.me()
      .then((me) => {
        if (cancelled) return;
        const existing = AuthStorage.user;
        const merged = {
          userId: me.user.userId || existing?.userId || '',
          username: me.user.username || existing?.username || '',
          email: me.user.email || existing?.email,
          role: me.user.role || existing?.role || 'USER_ROLE',
          isActive: me.user.isActive,
          isVerified: me.user.isVerified,
          mustChangePassword: me.mustChangePassword,
          firstName: me.user.firstName ?? existing?.firstName,
          lastName: me.user.lastName ?? existing?.lastName,
          avatarUrl: me.user.avatarUrl ?? existing?.avatarUrl,
        };
        AuthStorage.saveUser(merged);
        apiClient.setMustChangePassword(me.mustChangePassword);
        setMustChangePassword(me.mustChangePassword);
        setSessionVerified(true);
        setUser((prev) => ({
          name: getAuthDisplayName(merged),
          provider: prev?.provider ?? 'email',
          userId: merged.userId || prev?.userId,
          email: merged.email ?? prev?.email,
          isVerified: merged.isVerified,
          mustChangePassword: me.mustChangePassword,
          avatarUrl: merged.avatarUrl ?? prev?.avatarUrl,
        }));
      })
      .catch((err) => {
        if (cancelled) return;
        const statusCode =
          err && typeof err === 'object' && 'statusCode' in err ? err.statusCode : undefined;
        const errMsg = err instanceof Error ? err.message : '';
        // If offline (no HTTP status), allow cached session until connectivity returns;
        // if 401 or Keycloak unconfigured, apiClient clears the session and logs out.
        if (statusCode === null) {
          verifiedSessionTokenRef.current = null;
          return;
        }
        setSessionVerified(true);
        if (
          isKeycloakNotConfiguredMessage(errMsg) &&
          (AuthStorage.accessToken || AuthStorage.user)
        ) {
          logout();
          showToast(t('auth_service_unavailable_logged_out'));
        }
      });

    return () => {
      cancelled = true;
    };
  }, [user]);

  useEffect(() => {
    const hasSession = Boolean(AuthStorage.accessToken || AuthStorage.refreshToken) && user !== null;
    if (hasSession && sessionVerified && !mustChangePassword) {
      loadTopics();
      const uid = user?.userId || user?.email || 'signed-in';
      if (hydratedProfileUserRef.current !== uid) {
        const cached = ProfileStorage.get(user?.userId);
        if (cached && userProfileRef.current?.userId !== cached.userId) {
          setUserProfile(cached);
        }
        void refreshUserProfile({ expectedUserId: user?.userId });
      }
    } else if (!hasSession) {
      hydratedProfileUserRef.current = null;
    }
  }, [loadTopics, mustChangePassword, refreshUserProfile, sessionVerified, user]);

  // Auth methods
  const applyAuthTokenResult = useCallback(
    (
      tokenResult: AuthTokenResult,
      provider: 'email' | 'google' | 'linkedin' | 'telegram',
      tempPassword?: string,
    ): AuthTokenResult => {
      const requiresChange = Boolean(
        tokenResult.mustChangePassword || tokenResult.user.mustChangePassword,
      );
      apiClient.setAuthToken(tokenResult.accessToken);
      apiClient.setMustChangePassword(requiresChange);
      AuthStorage.saveToken({
        accessToken: tokenResult.accessToken,
        refreshToken: tokenResult.refreshToken ?? null,
        tokenType: tokenResult.tokenType,
        expiresInSeconds: tokenResult.expiresIn,
        provider,
      });
      const userSummary = {
        ...tokenResult.user,
        mustChangePassword: requiresChange,
      };
      AuthStorage.saveUser(userSummary);
      verifiedSessionTokenRef.current = tokenResult.accessToken;
      hydratedProfileUserRef.current = null;
      profileGenerationRef.current += 1;
      profileInFlightRef.current = null;
      setSessionVerified(true);
      setSessionExpiredNotice(null);
      setMustChangePassword(requiresChange);
      setPendingTempPassword(requiresChange ? (tempPassword ?? '') : '');
      setProfileMissing(false);
      setProfileError(null);
      if (requiresChange) {
        setProfileDialogOpen(false);
        setUserProfile(null);
        setProfileLoading(false);
        setTopics([]);
        setTopicsError(null);
      } else {
        const cachedProfile = ProfileStorage.get(userSummary.userId);
        setUserProfile(cachedProfile);
      }
      setUser({
        name: getAuthDisplayName(userSummary),
        provider,
        userId: userSummary.userId,
        email: userSummary.email,
        isVerified: userSummary.isVerified,
        mustChangePassword: requiresChange,
        avatarUrl: userSummary.avatarUrl,
      });
      if (!requiresChange) {
        void refreshUserProfile({ force: true, expectedUserId: userSummary.userId });
      }
      return {
        ...tokenResult,
        mustChangePassword: requiresChange,
        user: userSummary,
      };
    },
    [refreshUserProfile],
  );

  const loginWithEmail = useCallback(
    async (username: string, password: string): Promise<AuthTokenResult> => {
      const tokenResult = await AuthRepository.login(username, password);
      return applyAuthTokenResult(tokenResult, 'email', password);
    },
    [applyAuthTokenResult],
  );

  const completeOAuthCodeLogin = useCallback(
    async (
      provider: 'google' | 'linkedin',
      options: { code: string; redirectUri: string },
    ): Promise<AuthTokenResult> => {
      const tokenResult = await AuthRepository.exchangeOAuthCode(provider, options);
      return applyAuthTokenResult(tokenResult, provider);
    },
    [applyAuthTokenResult],
  );

  const loginWithTelegramWidget = useCallback(
    async (payload: TelegramWidgetUser): Promise<AuthTokenResult> => {
      const tokenResult = await AuthRepository.loginWithTelegramWidget(payload);
      return applyAuthTokenResult(tokenResult, 'telegram');
    },
    [applyAuthTokenResult],
  );

  const completeForcedPasswordChange = useCallback(
    async (
      currentPassword: string,
      newPassword: string,
      confirmPassword: string,
    ): Promise<AuthTokenResult> => {
      const tokenResult = await AuthRepository.setNewPassword({
        current_password: currentPassword,
        new_password: newPassword,
        confirm_password: confirmPassword,
      });
      const stillRequired = Boolean(
        tokenResult.mustChangePassword || tokenResult.user.mustChangePassword,
      );
      apiClient.setAuthToken(tokenResult.accessToken);
      apiClient.setMustChangePassword(stillRequired);
      AuthStorage.saveToken({
        accessToken: tokenResult.accessToken,
        refreshToken: tokenResult.refreshToken ?? null,
        tokenType: tokenResult.tokenType,
        expiresInSeconds: tokenResult.expiresIn,
      });
      const existing = AuthStorage.user;
      const userSummary = {
        ...tokenResult.user,
        userId: tokenResult.user.userId || existing?.userId || '',
        username: tokenResult.user.username || existing?.username || '',
        email: tokenResult.user.email || existing?.email,
        firstName: tokenResult.user.firstName ?? existing?.firstName,
        lastName: tokenResult.user.lastName ?? existing?.lastName,
        avatarUrl: tokenResult.user.avatarUrl ?? existing?.avatarUrl,
        mustChangePassword: stillRequired,
      };
      AuthStorage.saveUser(userSummary);
      verifiedSessionTokenRef.current = tokenResult.accessToken;
      hydratedProfileUserRef.current = null;
      setSessionVerified(true);
      setPendingTempPassword('');
      setMustChangePassword(stillRequired);
      setUser({
        name: getAuthDisplayName(userSummary),
        provider: 'email',
        userId: userSummary.userId,
        email: userSummary.email,
        isVerified: userSummary.isVerified,
        mustChangePassword: stillRequired,
        avatarUrl: userSummary.avatarUrl,
      });
      return {
        ...tokenResult,
        mustChangePassword: stillRequired,
        user: userSummary,
      };
    },
    [],
  );

  const registerWithEmail = useCallback(
    (email: string, password: string) => AuthRepository.register(email, password),
    [],
  );

  const verifyEmailOtp = useCallback(
    async (
      email: string,
      otpCode: string,
      password?: string,
    ): Promise<AuthActionResult & { signedIn: boolean }> => {
      const result = await AuthRepository.verifyEmail(email, otpCode);
      if (password && password.length > 0) {
        try {
          await loginWithEmail(email, password);
          return { ...result, signedIn: true };
        } catch {
          // Fall back to returning unauthenticated verified state
        }
      }
      return { ...result, signedIn: false };
    },
    [loginWithEmail],
  );

  const resendVerificationOtp = useCallback(
    (email: string) => AuthRepository.resendOtp(email),
    [],
  );

  // Search coordination
  const [activeTopicId, setActiveTopicId] = useState<number | null>(null);
  const searchSubmitHandlerRef = useRef<((query: string) => void) | null>(null);

  useEffect(() => {
    const isChatRoute =
      location.pathname === '/search' || location.pathname.startsWith('/topics/');
    if (!isChatRoute) {
      setActiveTopicId(null);
    }
  }, [location.pathname]);

  const registerSearchSubmitHandler = useCallback(
    (handler: ((query: string) => void) | null) => {
      searchSubmitHandlerRef.current = handler;
    },
    [],
  );

  const logout = useCallback(() => {
    topicsRequestIdRef.current += 1;
    verifiedSessionTokenRef.current = null;
    hydratedProfileUserRef.current = null;
    profileGenerationRef.current += 1;
    profileInFlightRef.current = null;
    apiClient.setAuthToken(null);
    apiClient.setMustChangePassword(false);
    setMustChangePassword(false);
    setPendingTempPassword('');
    setActiveTopicId(null);
    setProfileDialogOpen(false);
    setUserProfile(null);
    setProfileLoading(false);
    setProfileMissing(false);
    setProfileError(null);
    setTopics([]);
    setTopicsError(null);
    setTopicsHasMore(false);
    setSessionExpiredNotice(null);
    ProfileStorage.clear();
    AuthStorage.clear();
    setUser(null);
    if (location.pathname.startsWith('/topics/')) {
      navigate('/', { replace: true });
    }
  }, [location.pathname, navigate]);

  const submitSearch = useCallback(
    (rawQuery: string) => {
      const q = rawQuery.trim();
      if (!q) return;
      trackSearch(q);
      if (searchSubmitHandlerRef.current) {
        searchSubmitHandlerRef.current(q);
        return;
      }
      const params = new URLSearchParams({ q });
      if (activeTopicId !== null) {
        params.set('topicId', String(activeTopicId));
      }
      const target = `/search?${params.toString()}`;
      if (`${location.pathname}${location.search}` !== target) {
        navigate(target);
      }
    },
    [activeTopicId, location.pathname, location.search, navigate],
  );

  const [isOnline, setIsOnline] = useState<boolean>(() => isBrowserOnline());
  const [justReconnected, setJustReconnected] = useState<boolean>(false);
  const [onlineRecoveryCount, setOnlineRecoveryCount] = useState<number>(0);

  const isOnlineRef = useRef<boolean>(isOnline);
  isOnlineRef.current = isOnline;
  const reconnectedTimerRef = useRef<number | null>(null);

  const markOffline = useCallback(() => {
    if (!isOnlineRef.current) return;
    isOnlineRef.current = false;
    setIsOnline(false);
    setJustReconnected(false);
    if (reconnectedTimerRef.current !== null) {
      window.clearTimeout(reconnectedTimerRef.current);
      reconnectedTimerRef.current = null;
    }
  }, []);

  const markOnlineRecovered = useCallback(() => {
    const wasOffline = !isOnlineRef.current;
    isOnlineRef.current = true;
    setIsOnline(true);
    if (wasOffline) {
      setOnlineRecoveryCount((c) => c + 1);
      setJustReconnected(true);
      if (reconnectedTimerRef.current !== null) {
        window.clearTimeout(reconnectedTimerRef.current);
      }
      reconnectedTimerRef.current = window.setTimeout(() => {
        setJustReconnected(false);
        reconnectedTimerRef.current = null;
      }, 2800);
    }
  }, []);

  const probeConnectivity = useCallback(async (): Promise<boolean> => {
    if (typeof navigator !== 'undefined' && navigator.onLine === false) {
      markOffline();
      return false;
    }
    try {
      const res = await fetch('/api/__proxy_health', {
        method: 'GET',
        cache: 'no-store',
        signal: AbortSignal.timeout(4500),
      });
      if (res.ok) {
        markOnlineRecovered();
        return true;
      }
    } catch {
      // Fall through: still offline or server unreachable
    }
    return false;
  }, [markOffline, markOnlineRecovered]);

  const retryConnection = useCallback(() => {
    void probeConnectivity().then((ok) => {
      if (ok && isOnlineRef.current) {
        setOnlineRecoveryCount((c) => c + 1);
      }
    });
  }, [probeConnectivity]);

  useEffect(() => {
    const onOffline = () => markOffline();
    const onOnline = () => {
      markOnlineRecovered();
    };
    window.addEventListener('offline', onOffline);
    window.addEventListener('online', onOnline);
    apiClient.setNetworkStatusHandler((online) => {
      if (online) {
        markOnlineRecovered();
      } else {
        markOffline();
      }
    });
    return () => {
      window.removeEventListener('offline', onOffline);
      window.removeEventListener('online', onOnline);
      apiClient.setNetworkStatusHandler(null);
      if (reconnectedTimerRef.current !== null) {
        window.clearTimeout(reconnectedTimerRef.current);
        reconnectedTimerRef.current = null;
      }
    };
  }, [markOffline, markOnlineRecovered]);

  // While disconnected, periodically check connectivity so recovery works even if
  // the browser does not emit an 'online' event (e.g. Wi-Fi router drop/recovery).
  useEffect(() => {
    if (isOnline) return;
    const intervalId = window.setInterval(() => {
      if (document.visibilityState === 'hidden') return;
      if (typeof navigator !== 'undefined' && navigator.onLine === false) return;
      void probeConnectivity();
    }, 5000);
    return () => window.clearInterval(intervalId);
  }, [isOnline, probeConnectivity]);

  // Home articles & partners (cache-first SWR hydration for instant first paint)
  const initialHomeCache = useMemo(
    () => FeedCacheStorage.getHomeArticles(AuthStorage.user?.userId, language),
    // Read once on initial mount for initial language
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [],
  );
  const initialPartnersCache = useMemo(() => FeedCacheStorage.getPartners(), []);
  const initialAnonAdsCache = useMemo(
    () => (user === null ? FeedCacheStorage.getAnonAdsConfig() : null),
    // Read once on initial mount
    // eslint-disable-next-line react-hooks/exhaustive-deps
    [],
  );

  const [homeArticles, setHomeArticles] = useState<ArticleData[]>(
    () => initialHomeCache?.data ?? [],
  );
  const [homeLoading, setHomeLoading] = useState<boolean>(
    () => (initialHomeCache?.data.length ?? 0) === 0,
  );
  const [homeError, setHomeError] = useState<string | null>(null);
  const [partners, setPartners] = useState<PartnerItem[]>(
    () => initialPartnersCache?.data ?? [],
  );
  const [partnersLoading, setPartnersLoading] = useState<boolean>(
    () => (initialPartnersCache?.data.length ?? 0) === 0,
  );
  const [partnersError, setPartnersError] = useState<string | null>(null);

  const homeArticlesRef = useRef<ArticleData[]>(homeArticles);
  homeArticlesRef.current = homeArticles;
  const homeLoadingRef = useRef<boolean>(homeLoading);
  homeLoadingRef.current = homeLoading;
  const homeErrorRef = useRef<string | null>(homeError);
  homeErrorRef.current = homeError;
  const homeRequestIdRef = useRef<number>(0);

  const partnersRef = useRef<PartnerItem[]>(partners);
  partnersRef.current = partners;
  const partnersLoadingRef = useRef<boolean>(partnersLoading);
  partnersLoadingRef.current = partnersLoading;
  const partnersErrorRef = useRef<string | null>(partnersError);
  partnersErrorRef.current = partnersError;
  const partnersRequestIdRef = useRef<number>(0);

  const topicsRef = useRef<TopicItem[]>(topics);
  topicsRef.current = topics;
  const topicsErrorRef = useRef<string | null>(topicsError);
  topicsErrorRef.current = topicsError;
  const userRef = useRef<AppUser | null>(user);
  userRef.current = user;

  const loadHomeArticles = useCallback(async (overrideLang?: LanguageCode) => {
    const scopeUserId = userRef.current?.userId ?? null;
    const activeLang = overrideLang ?? languageRef.current;
    if (homeArticlesRef.current.length === 0) {
      const cached = FeedCacheStorage.getHomeArticles(scopeUserId, activeLang);
      const cachedList = cached && cached.data.length > 0 ? cached.data : [];
      if (cachedList.length > 0) {
        homeArticlesRef.current = cachedList;
        setHomeArticles(cachedList);
        setHomeLoading(false);
      }
    }

    if (!isOnlineRef.current || !isBrowserOnline()) {
      setHomeLoading(false);
      if (homeArticlesRef.current.length === 0) {
        setHomeError('No internet connection. Waiting to reconnect…');
      }
      return;
    }

    const reqId = ++homeRequestIdRef.current;
    if (homeArticlesRef.current.length === 0) {
      setHomeLoading(true);
    }
    setHomeError(null);
    try {
      const res = await NewsRepository.latest(1, 12, true, activeLang);
      if (reqId !== homeRequestIdRef.current) return;
      const incoming = (res.data ?? []).slice(0, 12);

      if (incoming.length > 0) {
        FeedCacheStorage.saveHomeArticles(incoming, scopeUserId, activeLang);
        if (haveArticlesChanged(homeArticlesRef.current, incoming)) {
          setHomeArticles(incoming);
        }
      } else if (homeArticlesRef.current.length === 0) {
        setHomeArticles([]);
      }
    } catch (err) {
      if (reqId !== homeRequestIdRef.current) return;
      const msg = err instanceof Error ? err.message.trim() : '';
      if (homeArticlesRef.current.length === 0) {
        setHomeError(msg || 'Failed to load articles.');
      }
    } finally {
      if (reqId === homeRequestIdRef.current) {
        setHomeLoading(false);
      }
    }
  }, []);

  const loadPartners = useCallback(async () => {
    if (!isOnlineRef.current || !isBrowserOnline()) {
      setPartnersLoading(false);
      if (partnersRef.current.length === 0) {
        setPartnersError('No internet connection. Waiting to reconnect…');
      }
      return;
    }
    const reqId = ++partnersRequestIdRef.current;
    if (partnersRef.current.length === 0) {
      setPartnersLoading(true);
    }
    setPartnersError(null);
    try {
      const res = await NewsRepository.partners(1, 6);
      if (reqId !== partnersRequestIdRef.current) return;
      const items = res.data?.items ?? [];
      if (items.length > 0) {
        FeedCacheStorage.savePartners(items);
        if (havePartnersChanged(partnersRef.current, items)) {
          setPartners(items);
        }
      } else if (partnersRef.current.length === 0) {
        setPartners([]);
      }
    } catch (err) {
      if (reqId !== partnersRequestIdRef.current) return;
      const msg = err instanceof Error ? err.message.trim() : '';
      if (partnersRef.current.length === 0) {
        setPartnersError(msg || 'Failed to load partners.');
      }
    } finally {
      if (reqId === partnersRequestIdRef.current) {
        setPartnersLoading(false);
      }
    }
  }, []);

  // Settings cache-first sync
  const [settingsMap, setSettingsMap] = useState<Record<string, SettingItem>>(() =>
    SettingsStorage.getAll(),
  );

  // Display Ads configuration (SWR cached for anonymous visitors, always live-refreshed)
  const [adsConfig, setAdsConfig] = useState<PublicAdsConfig | null>(
    () => initialAnonAdsCache?.data ?? null,
  );
  const [adsLoading, setAdsLoading] = useState<boolean>(() => !initialAnonAdsCache?.data);
  const adsConfigRef = useRef<PublicAdsConfig | null>(adsConfig);
  adsConfigRef.current = adsConfig;
  const adsRequestIdRef = useRef<number>(0);

  const refreshAdsConfig = useCallback(async () => {
    if (!isOnlineRef.current || !isBrowserOnline()) {
      setAdsLoading(false);
      return;
    }
    const reqId = ++adsRequestIdRef.current;
    if (!adsConfigRef.current) {
      setAdsLoading(true);
    }
    try {
      const cfg = await AdsRepository.getConfig();
      if (reqId !== adsRequestIdRef.current) return;
      setAdsConfig(cfg);
      if (userRef.current === null && !AuthStorage.accessToken) {
        FeedCacheStorage.saveAnonAdsConfig(cfg);
      }
    } catch {
      // Keep last known ads config if /ads is temporarily unreachable
    } finally {
      if (reqId === adsRequestIdRef.current) {
        setAdsLoading(false);
      }
    }
  }, []);

  const updateUserAdPreference = useCallback(
    async (adsEnabled: boolean): Promise<UserAdPreference> => {
      const pref = await AdsRepository.updatePreference(adsEnabled);
      let needsSlotFetch = false;
      setAdsConfig((prev) => {
        if (!prev) {
          needsSlotFetch = true;
          return prev;
        }
        const updated: PublicAdsConfig = {
          ...prev,
          adsEnabled: pref.effectiveAdsEnabled,
          globalAdsEnabled: pref.globalAdsEnabled,
          userAdsEnabled: pref.userAdsEnabled,
          adminAdsDisabled: pref.adminAdsDisabled,
        };
        needsSlotFetch = pref.effectiveAdsEnabled && prev.slots.length === 0;
        return updated;
      });
      if (needsSlotFetch) {
        void refreshAdsConfig();
      }
      return pref;
    },
    [refreshAdsConfig],
  );

  useEffect(() => {
    loadHomeArticles();
    loadPartners();
    if (!isBrowserOnline()) return;

    const runSettingsSync = () => {
      void NewsRepository.syncSettings().then((updated) => {
        setSettingsMap(updated);
      });
    };

    if (Object.keys(SettingsStorage.getAll()).length === 0) {
      runSettingsSync();
      return;
    }

    const win = window as Window & {
      requestIdleCallback?: (cb: () => void, opts?: { timeout: number }) => number;
      cancelIdleCallback?: (id: number) => void;
    };
    if (typeof win.requestIdleCallback === 'function') {
      const idleId = win.requestIdleCallback(runSettingsSync, { timeout: 2000 });
      return () => win.cancelIdleCallback?.(idleId);
    }
    const timerId = window.setTimeout(runSettingsSync, 1500);
    return () => window.clearTimeout(timerId);
  }, [loadHomeArticles, loadPartners]);

  // Refresh /ads config on startup and whenever signed-in account changes
  const adsUserKey = user?.userId || user?.email || 'anon';
  useEffect(() => {
    if (!sessionVerified) return;
    if (mustChangePassword) return;
    void refreshAdsConfig();
  }, [adsUserKey, mustChangePassword, refreshAdsConfig, sessionVerified]);

  // Sync language automatically from visitor region (KH -> km, else en) unless manually overridden
  useEffect(() => {
    if (AppPrefsStorage.getExplicitLanguage() !== null) return;
    if (!isBrowserOnline()) return;

    let cancelled = false;
    void fetch('/api/region', {
      method: 'GET',
      cache: 'no-store',
      signal: AbortSignal.timeout(4000),
    })
      .then((res) => (res.ok ? res.json() : null))
      .then((raw) => {
        if (cancelled) return;
        if (AppPrefsStorage.getExplicitLanguage() !== null) return;
        const info = parseRegionResponse(raw);
        if (!info) return;
        const resolvedLang: LanguageCode =
          info.source === 'header' || info.source === 'query'
            ? info.defaultLanguage
            : detectBrowserRegionLanguage();
        AppPrefsStorage.setRegionLanguage(resolvedLang);
        if (languageRef.current !== resolvedLang) {
          languageRef.current = resolvedLang;
          apiClient.setLanguage(resolvedLang);
          setLanguageState(resolvedLang);
          document.documentElement.lang = resolvedLang;
        }
      })
      .catch(() => {
        // Keep synchronous region fallback on transient network errors
      });

    return () => {
      cancelled = true;
    };
  }, []);

  const prevLanguageRef = useRef<LanguageCode>(language);
  useEffect(() => {
    if (prevLanguageRef.current === language) return;
    prevLanguageRef.current = language;
    apiClient.setLanguage(language);
    homeArticlesRef.current = [];
    setHomeArticles([]);
    setHomeLoading(true);
    void loadHomeArticles(language);
  }, [language, loadHomeArticles]);

  // Hydrate scoped cache & background-refresh recommendations when account changes
  const homeUserScope = user?.userId ?? null;
  const prevHomeUserScopeRef = useRef<string | null>(homeUserScope);
  useEffect(() => {
    if (prevHomeUserScopeRef.current === homeUserScope) return;
    prevHomeUserScopeRef.current = homeUserScope;
    const cached = FeedCacheStorage.getHomeArticles(homeUserScope, languageRef.current);
    if (cached && cached.data.length > 0 && haveArticlesChanged(homeArticlesRef.current, cached.data)) {
      setHomeArticles(cached.data);
      setHomeLoading(false);
    }
    if (!sessionVerified || mustChangePassword) return;
    void loadHomeArticles(languageRef.current);
  }, [homeUserScope, loadHomeArticles, mustChangePassword, sessionVerified]);

  // Automatically restore failed or missing global data once internet recovers
  useEffect(() => {
    if (onlineRecoveryCount === 0) return;

    clearFailedImages();

    if (
      shouldAutoRetryOnRecovery({
        hasData: homeArticlesRef.current.length > 0,
        error: homeErrorRef.current,
        isLoading: homeLoadingRef.current,
      })
    ) {
      void loadHomeArticles();
    }

    if (
      shouldAutoRetryOnRecovery({
        hasData: partnersRef.current.length > 0,
        error: partnersErrorRef.current,
        isLoading: partnersLoadingRef.current,
      })
    ) {
      void loadPartners();
    }

    void NewsRepository.syncSettings().then((updated) => {
      setSettingsMap(updated);
    });
    void refreshAdsConfig();

    const hasSession =
      Boolean(AuthStorage.accessToken || AuthStorage.refreshToken) &&
      userRef.current !== null &&
      !mustChangePassword;
    if (hasSession) {
      if (topicsRef.current.length === 0 || topicsErrorRef.current) {
        void loadTopics();
      }
      if (!userProfileRef.current && !profileMissingRef.current) {
        void refreshUserProfile({ expectedUserId: userRef.current?.userId });
      }
    }
  }, [
    loadHomeArticles,
    loadPartners,
    loadTopics,
    mustChangePassword,
    onlineRecoveryCount,
    refreshAdsConfig,
    refreshUserProfile,
  ]);

  // Telegram Mini App detection
  const [isInTelegram, setIsInTelegram] = useState(false);
  const [telegramInitialized, setTelegramInitialized] = useState(false);
  const [telegramWebApp, setTelegramWebApp] = useState<TelegramWebApp | null>(null);

  useEffect(() => {
    let active = true;

    const checkTelegram = () => {
      if (!active) return;
      const tg = window.Telegram?.WebApp;
      const supported = Boolean(tg && tg.initData && tg.initData.length > 0);
      setIsInTelegram(supported);
      if (supported && tg) {
        setTelegramWebApp(tg);
        try {
          tg.ready?.();
          tg.expand?.();
        } catch {
          // Ignore Telegram WebApp init errors
        }
      }
      setTelegramInitialized(true);
    };

    if (window.Telegram?.WebApp) {
      checkTelegram();
      return () => {
        active = false;
      };
    }

    const likelyTelegram =
      window.location.href.includes('tgWebApp') ||
      window.location.pathname === '/telegram-support' ||
      /Telegram/i.test(navigator.userAgent);

    if (!likelyTelegram) {
      setTelegramInitialized(true);
      return () => {
        active = false;
      };
    }

    const scriptId = 'telegram-web-app-sdk';
    const existing = document.getElementById(scriptId) as HTMLScriptElement | null;
    if (existing) {
      if (window.Telegram?.WebApp) {
        checkTelegram();
      } else {
        existing.addEventListener('load', checkTelegram, { once: true });
        existing.addEventListener('error', checkTelegram, { once: true });
      }
      return () => {
        active = false;
      };
    }

    const script = document.createElement('script');
    script.id = scriptId;
    script.src = 'https://telegram.org/js/telegram-web-app.js';
    script.async = true;
    script.addEventListener('load', checkTelegram, { once: true });
    script.addEventListener('error', checkTelegram, { once: true });
    document.head.appendChild(script);

    return () => {
      active = false;
    };
  }, []);

  // Dialogs & Toasts
  const [authDialogOpen, setAuthDialogOpen] = useState(false);
  const [authDialogMode, setAuthDialogMode] = useState<AuthDialogMode>('signIn');
  const openAuthDialog = useCallback((mode: AuthDialogMode = 'signIn') => {
    setAuthDialogMode(mode);
    setAuthDialogOpen(true);
  }, []);
  const closeAuthDialog = useCallback(() => setAuthDialogOpen(false), []);

  const [contactDialogOpen, setContactDialogOpen] = useState(false);
  const openContactDialog = useCallback(() => setContactDialogOpen(true), []);
  const closeContactDialog = useCallback(() => setContactDialogOpen(false), []);

  const [profileDialogOpen, setProfileDialogOpen] = useState(false);
  const openProfileDialog = useCallback(() => {
    if (mustChangePassword) return;
    setProfileDialogOpen(true);
  }, [mustChangePassword]);
  const closeProfileDialog = useCallback(() => setProfileDialogOpen(false), []);

  const [toasts, setToasts] = useState<ToastItem[]>([]);
  const toastIdRef = useRef(0);
  const toastTimersRef = useRef<number[]>([]);

  useEffect(() => {
    return () => {
      for (const timerId of toastTimersRef.current) {
        window.clearTimeout(timerId);
      }
      toastTimersRef.current = [];
    };
  }, []);

  const showToast = useCallback((message: string, type: ToastType = 'info') => {
    const id = ++toastIdRef.current;
    setToasts((prev) => [...prev, { id, message, type }]);
    const timerId = window.setTimeout(() => {
      toastTimersRef.current = toastTimersRef.current.filter((tId) => tId !== timerId);
      setToasts((prev) => prev.filter((item) => item.id !== id));
    }, 4000);
    toastTimersRef.current.push(timerId);
  }, []);

  const tgHashHandledRef = useRef<string | null>(null);
  useEffect(() => {
    if (typeof window === 'undefined') return;
    if (
      location.pathname === '/auth/callback' ||
      location.pathname === '/auth/callback/' ||
      location.pathname === '/auth/telegram/callback' ||
      location.pathname === '/auth/telegram/callback/'
    ) {
      return;
    }
    const rawHref = window.location.href;
    if (!rawHref.includes('tgAuthResult=')) return;
    if (tgHashHandledRef.current === rawHref) return;
    tgHashHandledRef.current = rawHref;

    const tgUser = parseTelegramAuthResultFromUrl(rawHref);
    const cleaned = stripTelegramAuthResultFromUrl(
      `${window.location.pathname}${window.location.search}${window.location.hash}`,
    );
    window.history.replaceState(null, '', cleaned || '/');
    if (!tgUser) return;

    void loginWithTelegramWidget(tgUser)
      .then((tokenResult) => {
        setAuthDialogOpen(false);
        const displayName = getAuthDisplayName(tokenResult.user);
        showToast(
          tokenResult.mustChangePassword
            ? t('temp_password_change_required_toast')
            : displayName && displayName !== 'User'
              ? t('telegram_signed_in_as', { name: displayName })
              : t('telegram_signed_in'),
          'success',
        );
      })
      .catch((err) => {
        const msg = err instanceof Error && err.message.trim() ? err.message.trim() : t('oauth_failed');
        showToast(msg, 'error');
      });
  }, [location.pathname, loginWithTelegramWidget, showToast, t]);

  useEffect(() => {
    apiClient.setSessionExpiredHandler(() => {
      logout();
      setSessionExpiredNotice(t('session_expired_temp_hint'));
      showToast(t('session_expired'));
      openAuthDialog('signIn');
    });
    apiClient.setAuthUnavailableHandler(() => {
      logout();
      setSessionExpiredNotice(null);
      setSessionVerified(true);
      showToast(t('auth_service_unavailable_logged_out'));
    });
    apiClient.setPasswordChangeRequiredHandler(() => {
      activatePasswordChangeGate();
    });
    return () => {
      apiClient.setSessionExpiredHandler(null);
      apiClient.setAuthUnavailableHandler(null);
      apiClient.setPasswordChangeRequiredHandler(null);
    };
  }, [activatePasswordChangeGate, logout, openAuthDialog, showToast, t]);

  const deleteAccount = useCallback(async () => {
    await AuthRepository.deleteAccount();
    const targetUserId = AuthStorage.user?.userId;
    if (targetUserId) {
      ProfileStorage.clear(targetUserId);
    }
    logout();
    if (location.pathname !== '/') {
      navigate('/', { replace: true });
    }
    showToast(t('profile_account_deleted'));
  }, [location.pathname, logout, navigate, showToast, t]);

  const value = useMemo<AppContextValue>(
    () => ({
      language,
      setLanguage,
      t,
      themeMode,
      setThemeMode,
      christmasTheme,
      setChristmasTheme,
      readerFontSize,
      setReaderFontSize,
      sidebarOpen,
      toggleSidebar,
      mobileDrawerOpen,
      setMobileDrawerOpen,
      activeTopicId,
      setActiveTopicId,
      registerSearchSubmitHandler,
      submitSearch,
      user,
      mustChangePassword,
      pendingTempPassword,
      sessionExpiredNotice,
      clearSessionExpiredNotice,
      loginWithEmail,
      completeOAuthCodeLogin,
      loginWithTelegramWidget,
      completeForcedPasswordChange,
      registerWithEmail,
      verifyEmailOtp,
      resendVerificationOtp,
      syncUserProfile,
      userProfile,
      profileLoading,
      profileMissing,
      profileError,
      refreshUserProfile,
      logout,
      deleteAccount,
      topics,
      topicsLoadingMore,
      topicsError,
      topicsHasMore,
      loadTopics,
      loadMoreTopics,
      deleteTopic,
      homeArticles,
      homeLoading,
      homeError,
      loadHomeArticles,
      partners,
      partnersLoading,
      partnersError,
      loadPartners,
      settingsMap,
      adsConfig,
      adsLoading,
      refreshAdsConfig,
      updateUserAdPreference,
      isInTelegram,
      telegramInitialized,
      telegramWebApp,
      authDialogOpen,
      authDialogMode,
      openAuthDialog,
      closeAuthDialog,
      contactDialogOpen,
      openContactDialog,
      closeContactDialog,
      profileDialogOpen,
      openProfileDialog,
      closeProfileDialog,
      showToast,
      toasts,
      isOnline,
      justReconnected,
      onlineRecoveryCount,
      retryConnection,
    }),
    [
      language,
      setLanguage,
      t,
      themeMode,
      setThemeMode,
      christmasTheme,
      setChristmasTheme,
      readerFontSize,
      setReaderFontSize,
      sidebarOpen,
      toggleSidebar,
      mobileDrawerOpen,
      activeTopicId,
      registerSearchSubmitHandler,
      submitSearch,
      user,
      mustChangePassword,
      pendingTempPassword,
      sessionExpiredNotice,
      clearSessionExpiredNotice,
      loginWithEmail,
      completeOAuthCodeLogin,
      loginWithTelegramWidget,
      completeForcedPasswordChange,
      registerWithEmail,
      verifyEmailOtp,
      resendVerificationOtp,
      syncUserProfile,
      userProfile,
      profileLoading,
      profileMissing,
      profileError,
      refreshUserProfile,
      logout,
      deleteAccount,
      topics,
      topicsLoadingMore,
      topicsError,
      topicsHasMore,
      loadTopics,
      loadMoreTopics,
      deleteTopic,
      homeArticles,
      homeLoading,
      homeError,
      loadHomeArticles,
      partners,
      partnersLoading,
      partnersError,
      loadPartners,
      settingsMap,
      adsConfig,
      adsLoading,
      refreshAdsConfig,
      updateUserAdPreference,
      isInTelegram,
      telegramInitialized,
      telegramWebApp,
      authDialogOpen,
      authDialogMode,
      openAuthDialog,
      closeAuthDialog,
      contactDialogOpen,
      openContactDialog,
      closeContactDialog,
      profileDialogOpen,
      openProfileDialog,
      closeProfileDialog,
      showToast,
      toasts,
      isOnline,
      justReconnected,
      onlineRecoveryCount,
      retryConnection,
    ],
  );

  return <AppContext.Provider value={value}>{children}</AppContext.Provider>;
}

export function useApp(): AppContextValue {
  const ctx = useContext(AppContext);
  if (!ctx) throw new Error('useApp must be used inside AppProvider');
  return ctx;
}
