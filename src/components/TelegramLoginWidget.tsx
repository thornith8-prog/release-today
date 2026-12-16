interface TelegramLoginButtonProps {
  label: string;
  onClick: () => void;
  disabled?: boolean;
  loading?: boolean;
}

function TelegramBrandIcon() {
  return (
    <svg className="h-[18px] w-[18px] shrink-0" viewBox="0 0 24 24" aria-hidden="true">
      <circle cx="12" cy="12" r="12" fill="#229ED9" />
      <path
        fill="#FFFFFF"
        d="M17.34 7.36a.72.72 0 0 1 .99.78l-1.92 9.04a.78.78 0 0 1-1.19.48l-3.04-2.24-1.56 1.5a.45.45 0 0 1-.75-.2l.23-3.07 5.58-5.04c.24-.22-.05-.34-.38-.13l-6.89 4.34-2.97-.93c-.64-.2-.66-.64.14-.95l11.76-4.58Z"
      />
    </svg>
  );
}

export function TelegramLoginWidget({
  label,
  onClick,
  disabled = false,
  loading = false,
}: TelegramLoginButtonProps) {
  return (
    <button
      type="button"
      disabled={disabled || loading}
      onClick={onClick}
      className="flex h-[44px] w-full items-center justify-center gap-2.5 rounded-[12px] border border-[var(--color-line)] bg-[var(--color-surface)] px-4 text-sm font-semibold text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] disabled:opacity-55 cursor-pointer"
    >
      {loading ? (
        <span className="h-4 w-4 animate-spin rounded-full border-2 border-[var(--color-ink)] border-t-transparent" />
      ) : (
        <TelegramBrandIcon />
      )}
      <span>{label}</span>
    </button>
  );
}
