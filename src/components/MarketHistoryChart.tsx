import { useMemo, useState } from 'react';
import type { HistoryPoint } from '../utils/marketUtils';

interface MarketHistoryChartProps {
  title: string;
  subtitle?: string;
  points: HistoryPoint[];
  loading: boolean;
  emptyText: string;
  singlePointText: string;
  highLabel: string;
  lowLabel: string;
  latestLabel: string;
  changeLabel: string;
  formatValue: (v: number) => string;
  accentColor?: string;
}

const SVG_W = 680;
const SVG_H = 190;
const PAD_X = 18;
const PAD_TOP = 18;
const PAD_BOTTOM = 28;

export function MarketHistoryChart({
  title,
  subtitle,
  points,
  loading,
  emptyText,
  singlePointText,
  highLabel,
  lowLabel,
  latestLabel,
  changeLabel,
  formatValue,
  accentColor = 'var(--color-accent)',
}: MarketHistoryChartProps) {
  const [hoveredIdx, setHoveredIdx] = useState<number | null>(null);

  const stats = useMemo(() => {
    if (points.length === 0) return null;
    const values = points.map((p) => p.value);
    const min = Math.min(...values);
    const max = Math.max(...values);
    const first = values[0];
    const last = values[values.length - 1];
    const pctChange = first > 0 ? ((last - first) / first) * 100 : null;
    return { min, max, first, last, pctChange };
  }, [points]);

  const geometry = useMemo(() => {
    if (points.length < 2 || !stats) return null;
    const plotW = SVG_W - PAD_X * 2;
    const plotH = SVG_H - PAD_TOP - PAD_BOTTOM;
    const span = stats.max - stats.min || Math.max(Math.abs(stats.max) * 0.01, 1);

    const coords = points.map((pt, idx) => {
      const x = PAD_X + (idx / (points.length - 1)) * plotW;
      const y = PAD_TOP + (1 - (pt.value - stats.min) / span) * plotH;
      return { x, y, pt };
    });

    const linePath = coords
      .map((c, idx) => `${idx === 0 ? 'M' : 'L'} ${c.x.toFixed(1)} ${c.y.toFixed(1)}`)
      .join(' ');
    const baseLineY = PAD_TOP + plotH;
    const areaPath = `${linePath} L ${coords[coords.length - 1].x.toFixed(1)} ${baseLineY.toFixed(1)} L ${coords[0].x.toFixed(1)} ${baseLineY.toFixed(1)} Z`;

    return { coords, linePath, areaPath, baseLineY };
  }, [points, stats]);

  const activePoint =
    hoveredIdx !== null && points[hoveredIdx] ? points[hoveredIdx] : points[points.length - 1];
  const activeCoord =
    geometry && hoveredIdx !== null && geometry.coords[hoveredIdx]
      ? geometry.coords[hoveredIdx]
      : geometry
        ? geometry.coords[geometry.coords.length - 1]
        : null;

  const isPositive = stats?.pctChange !== null && stats !== null && (stats.pctChange ?? 0) >= 0;
  const strokeColor =
    stats?.pctChange !== null && points.length >= 2
      ? isPositive
        ? '#16A34A'
        : 'var(--color-danger)'
      : accentColor;

  return (
    <div className="rounded-xl border border-[var(--color-line)] bg-[var(--color-card)] p-4 sm:p-5">
      <div className="flex flex-wrap items-start justify-between gap-3">
        <div className="min-w-0">
          <h3 className="text-sm font-semibold text-[var(--color-ink)]">{title}</h3>
          {subtitle && (
            <p className="mt-0.5 text-xs text-[var(--color-muted)]">{subtitle}</p>
          )}
        </div>
        {stats && !loading && (
          <div className="flex flex-wrap items-center gap-x-5 gap-y-1 text-right">
            <div>
              <div className="text-[11px] text-[var(--color-muted)]">{latestLabel}</div>
              <div className="font-mono text-sm font-semibold tabular-nums text-[var(--color-ink)]">
                {formatValue(activePoint ? activePoint.value : stats.last)}
              </div>
            </div>
            {points.length >= 2 && (
              <>
                <div>
                  <div className="text-[11px] text-[var(--color-muted)]">{highLabel}</div>
                  <div className="font-mono text-xs font-medium tabular-nums text-[var(--color-ink)]">
                    {formatValue(stats.max)}
                  </div>
                </div>
                <div>
                  <div className="text-[11px] text-[var(--color-muted)]">{lowLabel}</div>
                  <div className="font-mono text-xs font-medium tabular-nums text-[var(--color-ink)]">
                    {formatValue(stats.min)}
                  </div>
                </div>
                {stats.pctChange !== null && (
                  <div>
                    <div className="text-[11px] text-[var(--color-muted)]">{changeLabel}</div>
                    <div
                      className="font-mono text-xs font-semibold tabular-nums"
                      style={{ color: isPositive ? '#16A34A' : 'var(--color-danger)' }}
                    >
                      {stats.pctChange > 0 ? '+' : ''}
                      {stats.pctChange.toFixed(2)}%
                    </div>
                  </div>
                )}
              </>
            )}
          </div>
        )}
      </div>

      {loading ? (
        <div className="mt-4 h-[190px] w-full rounded-lg shimmer-bg" />
      ) : points.length === 0 ? (
        <div className="mt-4 flex h-[150px] items-center justify-center rounded-lg border border-dashed border-[var(--color-line)] px-4 text-center text-xs text-[var(--color-muted)]">
          {emptyText}
        </div>
      ) : points.length === 1 || !geometry ? (
        <div className="mt-4 flex flex-col justify-between gap-2 rounded-lg border border-[var(--color-line)]/70 bg-[var(--color-field)]/50 px-4 py-5">
          <div className="flex flex-wrap items-baseline justify-between gap-2">
            <span className="font-mono text-2xl font-semibold tabular-nums text-[var(--color-ink)]">
              {formatValue(points[0].value)}
            </span>
            <span className="text-xs tabular-nums text-[var(--color-muted)]">
              {points[0].label}
            </span>
          </div>
          <p className="text-xs text-[var(--color-muted)]">{singlePointText}</p>
        </div>
      ) : (
        <div className="mt-3">
          <svg
            viewBox={`0 0 ${SVG_W} ${SVG_H}`}
            className="h-[190px] w-full select-none overflow-visible"
            role="img"
            aria-label={title}
            onMouseLeave={() => setHoveredIdx(null)}
          >
            <defs>
              <linearGradient id={`grad-${title.replace(/[^a-z0-9]/gi, '')}`} x1="0" y1="0" x2="0" y2="1">
                <stop offset="0%" stopColor={strokeColor} stopOpacity="0.18" />
                <stop offset="100%" stopColor={strokeColor} stopOpacity="0.01" />
              </linearGradient>
            </defs>

            {/* Subtle horizontal reference grid */}
            <line
              x1={PAD_X}
              x2={SVG_W - PAD_X}
              y1={PAD_TOP}
              y2={PAD_TOP}
              stroke="var(--color-line)"
              strokeDasharray="3 4"
            />
            <line
              x1={PAD_X}
              x2={SVG_W - PAD_X}
              y1={geometry.baseLineY}
              y2={geometry.baseLineY}
              stroke="var(--color-line)"
            />

            <path
              d={geometry.areaPath}
              fill={`url(#grad-${title.replace(/[^a-z0-9]/gi, '')})`}
            />
            <path
              d={geometry.linePath}
              fill="none"
              stroke={strokeColor}
              strokeWidth="2"
              strokeLinecap="round"
              strokeLinejoin="round"
            />

            {activeCoord && (
              <>
                <line
                  x1={activeCoord.x}
                  x2={activeCoord.x}
                  y1={PAD_TOP}
                  y2={geometry.baseLineY}
                  stroke="var(--color-muted)"
                  strokeOpacity="0.35"
                  strokeDasharray="2 3"
                />
                <circle
                  cx={activeCoord.x}
                  cy={activeCoord.y}
                  r="4.5"
                  fill="var(--color-card)"
                  stroke={strokeColor}
                  strokeWidth="2.2"
                />
              </>
            )}

            {/* First & last time labels */}
            <text
              x={PAD_X}
              y={SVG_H - 6}
              fill="var(--color-muted)"
              fontSize="11"
            >
              {points[0].label}
            </text>
            <text
              x={SVG_W - PAD_X}
              y={SVG_H - 6}
              textAnchor="end"
              fill="var(--color-muted)"
              fontSize="11"
            >
              {activePoint ? activePoint.label : points[points.length - 1].label}
            </text>

            {/* Hit areas for hover inspection */}
            {geometry.coords.map((c, idx) => {
              const segW = (SVG_W - PAD_X * 2) / geometry.coords.length;
              return (
                <rect
                  key={`${c.pt.timestamp}-${idx}`}
                  x={c.x - segW / 2}
                  y={PAD_TOP}
                  width={Math.max(segW, 8)}
                  height={geometry.baseLineY - PAD_TOP}
                  fill="transparent"
                  onMouseEnter={() => setHoveredIdx(idx)}
                />
              );
            })}
          </svg>
        </div>
      )}
    </div>
  );
}
