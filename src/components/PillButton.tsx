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
        className="rounded-full bg-[var(--color-ink)] px-3 py-1.5 text-xs sm:px-4 sm:py-2 sm:text-sm font-medium text-[var(--color-surface)] transition-opacity hover:opacity-90 whitespace-nowrap shrink-0 cursor-pointer"
      >
        {label}
      </button>
    );
  }
  return (
    <button
      type="button"
      onClick={onClick}
      className="rounded-full border border-[var(--color-line)] bg-transparent px-3 py-1.5 text-xs sm:px-4 sm:py-2 sm:text-sm font-medium text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] whitespace-nowrap shrink-0 cursor-pointer"
    >
      {label}
    </button>
  );
}
