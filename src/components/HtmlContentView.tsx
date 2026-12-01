import { useMemo } from 'react';
import DOMPurify from 'dompurify';

export function HtmlContentView({ html }: { html: string }) {
  const cleanHtml = useMemo(() => {
    const trimmed = html.trim();
    if (!trimmed) return '';
    return DOMPurify.sanitize(trimmed, {
      ALLOWED_TAGS: [
        'h1', 'h2', 'h3', 'h4', 'p', 'ul', 'ol', 'li', 'hr',
        'a', 'strong', 'b', 'em', 'i', 'br', 'div', 'span',
      ],
      ALLOWED_ATTR: ['href', 'target', 'rel'],
    });
  }, [html]);

  if (!cleanHtml) return null;

  return (
    <div
      className="
        space-y-3 text-base leading-[1.7] text-[var(--color-ink)]/90
        [&_h1]:mt-6 [&_h1]:text-2xl [&_h1]:font-semibold [&_h1]:text-[var(--color-ink)]
        [&_h2]:mt-6 [&_h2]:text-xl [&_h2]:font-semibold [&_h2]:text-[var(--color-ink)]
        [&_h3]:mt-4 [&_h3]:text-lg [&_h3]:font-semibold [&_h3]:text-[var(--color-ink)]
        [&_h4]:mt-4 [&_h4]:text-base [&_h4]:font-semibold [&_h4]:text-[var(--color-ink)]
        [&_p]:leading-[1.7]
        [&_ul]:list-disc [&_ul]:pl-5 [&_ul]:space-y-1.5
        [&_ol]:list-decimal [&_ol]:pl-6 [&_ol]:space-y-1.5
        [&_hr]:my-5 [&_hr]:border-[var(--color-line)]
        [&_a]:text-[var(--color-badge)] [&_a]:underline
      "
      dangerouslySetInnerHTML={{ __html: cleanHtml }}
    />
  );
}
