import { useEffect, useRef, useState } from 'react';
import { Check, ChevronsUpDown, Contrast, Moon, Sun } from 'lucide-react';
import { useApp } from '../context/AppContext';
import type { ThemePreference } from '../core/storage';

const MODES: Array<{ mode: ThemePreference; labelKey: string }> = [
  { mode: 'light', labelKey: 'theme_light' },
  { mode: 'dark', labelKey: 'theme_dark' },
  { mode: 'system', labelKey: 'theme_system' },
];

function ModeIcon({ mode, className }: { mode: ThemePreference; className?: string }) {
  if (mode === 'dark') return <Moon className={className} />;
  if (mode === 'light') return <Sun className={className} />;
  return <Contrast className={className} />;
}

export function ThemeMenuTile() {
  const { themeMode, setThemeMode, t } = useApp();
  const [open, setOpen] = useState(false);
  const containerRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    if (!open) return;
    const handleClick = (e: MouseEvent) => {
      if (containerRef.current && !containerRef.current.contains(e.target as Node)) {
        setOpen(false);
      }
    };
    document.addEventListener('mousedown', handleClick);
    return () => document.removeEventListener('mousedown', handleClick);
  }, [open]);

  return (
    <div ref={containerRef} className="relative">
      <button
        type="button"
        title={t('appearance')}
        onClick={() => setOpen((v) => !v)}
        className="flex w-full items-center gap-3 px-6 py-2.5 text-left text-sm text-[var(--color-ink)] hover:bg-[var(--color-ink)]/[0.05] transition-colors cursor-pointer"
      >
        <ModeIcon mode={themeMode} className="h-5 w-5 text-[var(--color-muted)]" />
        <span className="flex-1 truncate">{t('appearance')}</span>
        <ChevronsUpDown className="h-4 w-4 text-[var(--color-muted)]" />
      </button>

      {open && (
        <div className="absolute bottom-full left-4 right-4 z-50 mb-1 overflow-hidden rounded-xl border border-[var(--color-line)] bg-[var(--color-surface)] py-1 shadow-lg">
          {MODES.map(({ mode, labelKey }) => (
            <button
              key={mode}
              type="button"
              onClick={() => {
                setThemeMode(mode);
                setOpen(false);
              }}
              className="flex w-full items-center gap-2.5 px-3.5 py-2 text-left text-sm text-[var(--color-ink)] hover:bg-[var(--color-field)] cursor-pointer"
            >
              <ModeIcon mode={mode} className="h-[18px] w-[18px] text-[var(--color-muted)]" />
              <span className="flex-1">{t(labelKey)}</span>
              {mode === themeMode && (
                <Check className="h-4 w-4 text-[var(--color-badge)]" />
              )}
            </button>
          ))}
        </div>
      )}
    </div>
  );
}
