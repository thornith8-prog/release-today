import { useEffect, useRef, useState } from 'react';
import { Check, ChevronsUpDown } from 'lucide-react';
import { useApp } from '../context/AppContext';
import type { ThemePreference } from '../core/storage';
import { ChristmasHollyMark } from './ChristmasDecor';
import { ThemeMoonIcon, ThemeSunIcon, ThemeSystemIcon } from './SidebarIcons';

const MODES: Array<{ mode: ThemePreference; labelKey: string }> = [
  { mode: 'light', labelKey: 'theme_light' },
  { mode: 'dark', labelKey: 'theme_dark' },
  { mode: 'system', labelKey: 'theme_system' },
];

function ModeIcon({
  mode,
  active,
  className,
}: {
  mode: ThemePreference;
  active?: boolean;
  className?: string;
}) {
  if (mode === 'dark') return <ThemeMoonIcon active={active} className={className} />;
  if (mode === 'light') return <ThemeSunIcon active={active} className={className} />;
  return <ThemeSystemIcon active={active} className={className} />;
}

export function ThemeMenuTile({ collapsed = false }: { collapsed?: boolean }) {
  const { themeMode, setThemeMode, christmasTheme, setChristmasTheme, t } = useApp();
  const [open, setOpen] = useState(false);
  const containerRef = useRef<HTMLDivElement>(null);
  const buttonRef = useRef<HTMLButtonElement>(null);
  const [menuPos, setMenuPos] = useState<{ left: number; bottom: number } | null>(null);

  useEffect(() => {
    if (!open) return;
    if (collapsed && buttonRef.current) {
      const rect = buttonRef.current.getBoundingClientRect();
      setMenuPos({
        left: rect.right + 10,
        bottom: Math.max(12, window.innerHeight - rect.bottom),
      });
    }
    const handleClick = (e: MouseEvent) => {
      if (containerRef.current && !containerRef.current.contains(e.target as Node)) {
        setOpen(false);
      }
    };
    const handleKey = (e: KeyboardEvent) => {
      if (e.key === 'Escape') setOpen(false);
    };
    document.addEventListener('mousedown', handleClick);
    document.addEventListener('keydown', handleKey);
    return () => {
      document.removeEventListener('mousedown', handleClick);
      document.removeEventListener('keydown', handleKey);
    };
  }, [open, collapsed]);

  return (
    <div ref={containerRef} className={collapsed ? 'relative flex justify-center py-1' : 'relative'}>
      <button
        ref={buttonRef}
        type="button"
        title={t('appearance')}
        aria-label={t('appearance')}
        onClick={() => setOpen((v) => !v)}
        className={
          collapsed
            ? `group flex h-10 w-10 items-center justify-center rounded-full text-[var(--color-ink)]/85 transition-colors hover:bg-[var(--color-ink)]/[0.06] hover:text-[var(--color-ink)] cursor-pointer ${
                open ? 'bg-[var(--color-ink)]/[0.08]' : ''
              }`
            : 'group flex w-full items-center gap-3 px-6 py-2.5 text-left text-sm text-[var(--color-ink)]/85 hover:bg-[var(--color-ink)]/[0.05] hover:text-[var(--color-ink)] transition-colors cursor-pointer'
        }
      >
        <ModeIcon
          mode={themeMode}
          active={open}
          className="h-5 w-5 shrink-0 text-[var(--color-muted)] transition-all duration-150 group-hover:scale-[1.06] group-hover:text-[var(--color-ink)]"
        />
        {!collapsed && (
          <>
            <span className="flex-1 truncate whitespace-nowrap">{t('appearance')}</span>
            <ChevronsUpDown className="h-4 w-4 text-[var(--color-muted)]" strokeWidth={1.75} />
          </>
        )}
      </button>

      {open && (
        <div
          style={
            collapsed && menuPos
              ? { left: `${menuPos.left}px`, bottom: `${menuPos.bottom}px`, width: '220px' }
              : undefined
          }
          className={
            collapsed
              ? 'profile-menu-in fixed z-50 overflow-hidden rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] py-1 shadow-xl'
              : 'profile-menu-in absolute bottom-full left-4 right-4 z-50 mb-1 overflow-hidden rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] py-1 shadow-lg'
          }
        >
          {MODES.map(({ mode, labelKey }) => {
            const selected = mode === themeMode;
            return (
              <button
                key={mode}
                type="button"
                onClick={() => {
                  setThemeMode(mode);
                  setOpen(false);
                }}
                className="group flex w-full items-center gap-2.5 px-3.5 py-2 text-left text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
              >
                <ModeIcon
                  mode={mode}
                  active={selected}
                  className={`h-[18px] w-[18px] shrink-0 ${
                    selected ? 'text-[var(--color-ink)]' : 'text-[var(--color-muted)]'
                  }`}
                />
                <span className={`flex-1 ${selected ? 'font-medium' : ''}`}>
                  {t(labelKey)}
                </span>
                {selected && (
                  <Check className="h-4 w-4 text-[var(--color-badge)]" strokeWidth={2} />
                )}
              </button>
            );
          })}
          <div className="my-1 h-px bg-[var(--color-line)]" />
          <button
            type="button"
            role="switch"
            aria-checked={christmasTheme}
            onClick={() => setChristmasTheme(!christmasTheme)}
            className="flex w-full items-center gap-2.5 px-3.5 py-2 text-left text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
          >
            <ChristmasHollyMark className="h-[18px] w-[18px]" />
            <span className="flex-1 truncate font-medium">
              {t('christmas_theme_title')}
            </span>
            <span
              className={`text-xs font-semibold ${
                christmasTheme ? 'text-[var(--color-badge)]' : 'text-[var(--color-muted)]'
              }`}
            >
              {christmasTheme ? t('christmas_theme_on') : t('christmas_theme_off')}
            </span>
          </button>
        </div>
      )}
    </div>
  );
}
