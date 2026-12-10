interface AiAssistantIconProps {
  className?: string;
}

export function AiAssistantIcon({ className = 'h-4 w-4' }: AiAssistantIconProps) {
  return (
    <svg
      viewBox="0 0 24 24"
      fill="none"
      aria-hidden="true"
      className={className}
    >
      {/* Slowly rotating orbital ring */}
      <g className="ai-icon-orbit">
        <circle
          cx="12"
          cy="12"
          r="9.25"
          stroke="currentColor"
          strokeWidth="1.5"
          strokeLinecap="round"
          strokeDasharray="16 8 6 8"
          opacity="0.72"
        />
        <circle cx="12" cy="2.75" r="1.45" fill="currentColor" />
      </g>

      {/* Breathing central 4-point AI star core */}
      <path
        className="ai-icon-core"
        d="M12 6.25L13.55 10.45L17.75 12L13.55 13.55L12 17.75L10.45 13.55L6.25 12L10.45 10.45L12 6.25Z"
        fill="currentColor"
      />

      {/* Secondary accent spark */}
      <path
        className="ai-icon-spark"
        d="M18.3 5.2L18.9 6.6L20.3 7.2L18.9 7.8L18.3 9.2L17.7 7.8L16.3 7.2L17.7 6.6L18.3 5.2Z"
        fill="currentColor"
      />
    </svg>
  );
}
