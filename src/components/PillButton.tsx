export function PillButton({
  label,
  onClick,
  filled = false,
}: {
  label: string;
  onClick: () => void;
  filled?: boolean;
}) {
  if (filled) {
    return (
      <button
        type="button"
        onClick={onClick}
        className="rounded-full bg-[var(--color-accent)] px-3.5 py-1.5 text-xs sm:px-4 sm:py-2 sm:text-sm font-semibold text-[var(--color-on-accent)] shadow-xs transition-opacity hover:opacity-92 whitespace-nowrap shrink-0 cursor-pointer"
      >
        {label}
      </button>
    );
  }
  return (
    <button
      type="button"
      onClick={onClick}
      className="rounded-full border border-[var(--color-line)] bg-[var(--color-card)] px-3.5 py-1.5 text-xs sm:px-4 sm:py-2 sm:text-sm font-medium text-[var(--color-ink)] transition-colors hover:border-[var(--color-accent)]/40 hover:bg-[var(--color-field)] whitespace-nowrap shrink-0 cursor-pointer"
    >
      {label}
    </button>
  );
}
