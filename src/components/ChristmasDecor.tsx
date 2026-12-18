import { memo } from 'react';

const SNOWFLAKES = [
  'xmas-flake xmas-flake-1',
  'xmas-flake xmas-flake-2',
  'xmas-flake xmas-flake-3',
  'xmas-flake xmas-flake-4',
  'xmas-flake xmas-flake-5',
  'xmas-flake xmas-flake-6',
  'xmas-flake xmas-flake-7',
  'xmas-flake xmas-flake-8',
  'xmas-flake xmas-flake-9',
  'xmas-flake xmas-flake-10',
  'xmas-flake xmas-flake-11',
  'xmas-flake xmas-flake-12',
] as const;

export const ChristmasSnowOverlay = memo(function ChristmasSnowOverlay() {
  return (
    <div
      aria-hidden="true"
      className="pointer-events-none fixed inset-0 z-10 overflow-hidden select-none"
    >
      {SNOWFLAKES.map((flakeClass, idx) => (
        <span key={idx} className={flakeClass} />
      ))}
    </div>
  );
});

export const ChristmasHollyMark = memo(function ChristmasHollyMark({
  className = 'h-4 w-4',
}: {
  className?: string;
}) {
  return (
    <svg
      viewBox="0 0 24 24"
      fill="none"
      aria-hidden="true"
      className={`shrink-0 ${className}`}
    >
      <path
        d="M12.2 12.2C9.5 11.4 7.6 9.3 7.5 6.4c2.8.2 5.1 2 5.7 4.7-.3.4-.6.8-1 1.1Z"
        className="fill-[#15803D] dark:fill-[#34D399]"
      />
      <path
        d="M12.8 12.6c2.6-.9 5.5-.4 7.4 1.6-1.9 2-4.8 2.4-7.3 1.2-.1-.9-.1-1.9-.1-2.8Z"
        className="fill-[#166534] dark:fill-[#10B981]"
      />
      <circle cx="11.2" cy="12.6" r="1.8" className="fill-[#B91C1C] dark:fill-[#EF4444]" />
      <circle cx="13.9" cy="11.5" r="1.5" className="fill-[#DC2626] dark:fill-[#F87171]" />
      <circle cx="13.1" cy="14.3" r="1.45" className="fill-[#991B1B] dark:fill-[#EF4444]" />
    </svg>
  );
});

export const ChristmasStarSpire = memo(function ChristmasStarSpire({
  className = 'h-3.5 w-3.5',
}: {
  className?: string;
}) {
  return (
    <svg
      viewBox="0 0 24 24"
      fill="currentColor"
      aria-hidden="true"
      className={`shrink-0 text-[#B45309] dark:text-[#FBBF24] ${className}`}
    >
      <path d="M12 2.5l2.2 6.1 6.3.3-4.9 4 1.7 6.1L12 15.6 6.7 19l1.7-6.1-4.9-4 6.3-.3L12 2.5Z" />
    </svg>
  );
});
