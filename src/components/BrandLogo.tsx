import { memo } from 'react';

export const BRAND_LOGO_SRC =
  '/assets/aistudio/Gemini_Generated_Image_j9uvuwj9uvuwj9uv_188a23d4.png';

export const BrandLogo = memo(function BrandLogo({
  className = 'h-7 w-7',
  variant = 'auto',
  alt = 'Release Today',
}: {
  className?: string;
  variant?: 'auto' | 'on-accent';
  alt?: string;
}) {
  const toneClass =
    variant === 'on-accent' ? 'invert dark:invert-0' : 'dark:invert';

  return (
    <span
      className={`relative inline-flex shrink-0 items-center justify-center overflow-hidden ${className}`}
    >
      <img
        src={BRAND_LOGO_SRC}
        alt={alt}
        width={48}
        height={48}
        decoding="async"
        draggable={false}
        className={`h-full w-full select-none object-contain scale-[1.27] -translate-x-[3.5%] ${toneClass}`}
      />
    </span>
  );
});
