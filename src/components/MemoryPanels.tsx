import React, { useState } from 'react';
import { Plus, X } from 'lucide-react';
import {
  addMemoryTag,
  formatWeightLabel,
  MAX_MEMORY_TAG_LENGTH,
  MAX_MEMORY_TAGS,
  removeMemoryTag,
  type RankedMemoryEntry,
} from '../utils/memoryUtils';

interface MemoryTagEditorProps {
  id: string;
  testIdPrefix: string;
  label: string;
  description: string;
  placeholder: string;
  items: string[];
  disabled?: boolean;
  tone?: 'neutral' | 'blocked';
  addLabel: string;
  removeLabel: (tag: string) => string;
  duplicateMessage: (tag: string) => string;
  limitMessage: string;
  onChange: (next: string[]) => void;
}

export function MemoryTagEditor({
  id,
  testIdPrefix,
  label,
  description,
  placeholder,
  items,
  disabled = false,
  tone = 'neutral',
  addLabel,
  removeLabel,
  duplicateMessage,
  limitMessage,
  onChange,
}: MemoryTagEditorProps) {
  const [draft, setDraft] = useState('');
  const [error, setError] = useState<string | null>(null);

  const handleAdd = () => {
    if (disabled) return;
    const result = addMemoryTag(items, draft, MAX_MEMORY_TAGS);
    if (!result.added) {
      if (result.error === 'duplicate') {
        setError(duplicateMessage(draft.trim()));
      } else if (result.error === 'limit') {
        setError(limitMessage);
      }
      return;
    }
    setError(null);
    setDraft('');
    onChange(result.list);
  };

  const handleKeyDown = (e: React.KeyboardEvent<HTMLInputElement>) => {
    if (e.key === 'Enter') {
      e.preventDefault();
      handleAdd();
    }
  };

  return (
    <div className="space-y-2.5">
      <div className="flex items-baseline justify-between gap-2">
        <label htmlFor={id} className="text-sm font-medium text-[var(--color-ink)]">
          {label}
        </label>
        <span className="text-xs tabular-nums text-[var(--color-muted)]">
          {items.length}/{MAX_MEMORY_TAGS}
        </span>
      </div>
      <p className="text-xs leading-relaxed text-[var(--color-muted)]">{description}</p>

      <div className="flex items-center gap-2">
        <input
          id={id}
          data-testid={`${testIdPrefix}-input`}
          type="text"
          maxLength={MAX_MEMORY_TAG_LENGTH}
          value={draft}
          disabled={disabled}
          onChange={(e) => {
            setDraft(e.target.value);
            if (error) setError(null);
          }}
          onKeyDown={handleKeyDown}
          placeholder={placeholder}
          className="h-10 min-w-0 flex-1 rounded-[10px] border border-[var(--color-line)] bg-[var(--color-surface)] px-3.5 text-sm text-[var(--color-ink)] placeholder:text-[var(--color-muted)] focus:border-[var(--color-accent)] focus:outline-none disabled:opacity-50"
        />
        <button
          type="button"
          data-testid={`${testIdPrefix}-add-btn`}
          disabled={disabled || draft.trim().length === 0}
          onClick={handleAdd}
          className="inline-flex h-10 shrink-0 items-center gap-1.5 rounded-[10px] border border-[var(--color-line)] bg-[var(--color-surface)] px-3.5 text-xs font-semibold text-[var(--color-ink)] transition-colors hover:bg-[var(--color-field)] cursor-pointer whitespace-nowrap disabled:cursor-not-allowed disabled:opacity-45"
        >
          <Plus className="h-3.5 w-3.5" />
          <span>{addLabel}</span>
        </button>
      </div>

      {error && (
        <p role="alert" className="text-xs text-[var(--color-danger)]">
          {error}
        </p>
      )}

      {items.length > 0 && (
        <div
          data-testid={`${testIdPrefix}-list`}
          className="flex flex-wrap items-center gap-2 pt-1"
        >
          {items.map((tag) => (
            <button
              key={tag}
              type="button"
              disabled={disabled}
              aria-label={removeLabel(tag)}
              onClick={() => onChange(removeMemoryTag(items, tag))}
              className={`group inline-flex items-center gap-1.5 rounded-lg border px-2.5 py-1.5 text-xs font-medium transition-colors cursor-pointer disabled:cursor-not-allowed disabled:opacity-50 ${
                tone === 'blocked'
                  ? 'border-[var(--color-danger)]/30 bg-[var(--color-danger)]/[0.06] text-[var(--color-ink)] hover:border-[var(--color-danger)]/60 hover:bg-[var(--color-danger)]/10'
                  : 'border-[var(--color-line)] bg-[var(--color-surface)] text-[var(--color-ink)] hover:border-[var(--color-ink)]/40 hover:bg-[var(--color-field)]'
              }`}
            >
              <span className="max-w-[200px] truncate">{tag}</span>
              <X className="h-3.5 w-3.5 shrink-0 text-[var(--color-muted)] transition-colors group-hover:text-[var(--color-ink)]" />
            </button>
          ))}
        </div>
      )}
    </div>
  );
}

interface WeightedSignalListProps {
  title: string;
  entries: RankedMemoryEntry[];
  emptyText: string;
  testId: string;
}

export function WeightedSignalList({
  title,
  entries,
  emptyText,
  testId,
}: WeightedSignalListProps) {
  return (
    <div data-testid={testId} className="space-y-2.5">
      <div className="flex items-baseline justify-between gap-2">
        <h3 className="text-xs font-semibold tracking-tight text-[var(--color-ink)]">
          {title}
        </h3>
        {entries.length > 0 && (
          <span className="text-[11px] tabular-nums text-[var(--color-muted)]">
            {entries.length}
          </span>
        )}
      </div>

      {entries.length === 0 ? (
        <p className="text-xs text-[var(--color-muted)]">{emptyText}</p>
      ) : (
        <ul className="space-y-2">
          {entries.map((entry) => (
            <li key={entry.label} className="space-y-1">
              <div className="flex items-baseline justify-between gap-3 text-xs">
                <span className="min-w-0 truncate text-[var(--color-ink)]">
                  {entry.label}
                </span>
                <span className="shrink-0 font-mono text-[11px] tabular-nums text-[var(--color-muted)]">
                  {formatWeightLabel(entry.weight)}
                </span>
              </div>
              <div
                aria-hidden="true"
                className="h-1.5 w-full overflow-hidden rounded-full bg-[var(--color-line)]/70"
              >
                <div
                  className="h-full rounded-full bg-[var(--color-accent)] transition-[width] duration-200 ease-[cubic-bezier(0.16,1,0.3,1)]"
                  style={{ width: `${entry.percent}%` }}
                />
              </div>
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}
