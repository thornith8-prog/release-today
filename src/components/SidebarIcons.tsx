import React from 'react';

export interface SidebarIconProps {
  active?: boolean;
  className?: string;
}

const baseProps = (className?: string): React.SVGProps<SVGSVGElement> => ({
  viewBox: '0 0 24 24',
  fill: 'none',
  stroke: 'currentColor',
  strokeWidth: 1.75,
  strokeLinecap: 'round',
  strokeLinejoin: 'round',
  'aria-hidden': true,
  className: className ?? 'h-5 w-5 shrink-0 transition-transform duration-150 group-hover:scale-[1.06]',
});

const fillOpacity = (active?: boolean) => (active ? 0.22 : 0.11);

/** Editorial compose frame — New chat */
export function NewChatIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <rect
        x="4"
        y="4"
        width="16"
        height="16"
        rx="4"
        fill="currentColor"
        fillOpacity={fillOpacity(active)}
        stroke="none"
      />
      <path d="M12.5 4H7.5A3.5 3.5 0 0 0 4 7.5v9A3.5 3.5 0 0 0 7.5 20h9a3.5 3.5 0 0 0 3.5-3.5V11.5" />
      <path d="M18.6 3.9a1.8 1.8 0 0 1 2.55 2.55L13.2 14.4l-3.4.85.85-3.4 7.95-7.95Z" />
    </svg>
  );
}

/** Editorial front-page news feed — Home */
export function HomeFeedIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <rect
        x="3.5"
        y="4"
        width="17"
        height="16"
        rx="3.5"
        fill="currentColor"
        fillOpacity={fillOpacity(active)}
        stroke="none"
      />
      <rect x="3.5" y="4" width="17" height="16" rx="3.5" />
      <rect
        x="7"
        y="7.5"
        width="6.5"
        height="5.5"
        rx="1.25"
        fill="currentColor"
        fillOpacity={active ? 0.35 : 0.18}
      />
      <path d="M16.25 8.5h1" />
      <path d="M16.25 12h1" />
      <path d="M7 16.25h10" />
    </svg>
  );
}

/** Editorial market chart — Gold, Crypto & Exchange Rates */
export function MarketsPulseIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <rect
        x="3.5"
        y="4.5"
        width="17"
        height="15"
        rx="3.5"
        fill="currentColor"
        fillOpacity={fillOpacity(active)}
        stroke="none"
      />
      <path d="M4.5 18.5h15" />
      <path d="M6.5 14.5l3.5-4 3 2.5 4.5-6" />
      <circle cx="17.5" cy="7" r="1.2" fill="currentColor" stroke="none" />
    </svg>
  );
}

/** Sweeping editorial orbital node — AI Research Agent */
export function AgentOrbitIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <circle
        cx="12"
        cy="12"
        r="7.5"
        fill="currentColor"
        fillOpacity={fillOpacity(active)}
        stroke="none"
      />
      <path d="M4.6 10.6A7.6 7.6 0 0 1 16.2 5.6" />
      <path d="M19.4 13.4a7.6 7.6 0 0 1-11.6 5" />
      <path
        d="M12 7.5c.42 2.4 2.1 4.08 4.5 4.5-2.4.42-4.08 2.1-4.5 4.5-.42-2.4-2.1-4.08-4.5-4.5 2.4-.42 4.08-2.1 4.5-4.5Z"
        fill="currentColor"
        fillOpacity={active ? 0.45 : 0.2}
      />
      <circle cx="18.2" cy="6.4" r="1.15" fill="currentColor" stroke="none" />
    </svg>
  );
}

/** Editorial acoustic voice wave & studio mic — For Fun Khmer Voice */
export function ForFunVoiceIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <rect
        x="8.25"
        y="3.75"
        width="7.5"
        height="11.5"
        rx="3.75"
        fill="currentColor"
        fillOpacity={active ? 0.3 : 0.14}
      />
      <path d="M5.5 11.25a6.5 6.5 0 0 0 13 0" />
      <path d="M12 17.75v2.75" />
      <path d="M8.75 20.5h6.5" />
      <path d="M3.25 9.25v2.5" />
      <path d="M20.75 9.25v2.5" />
    </svg>
  );
}

/** Editorial orbital waveform disc — Meeting Voice Transcription */
export function MeetingWaveIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <circle
        cx="12"
        cy="12"
        r="8.25"
        fill="currentColor"
        fillOpacity={active ? 0.26 : 0.12}
      />
      <path d="M7.5 12v0" />
      <path d="M9.75 9.25v5.5" />
      <path d="M12 7.5v9" />
      <path d="M14.25 9.75v4.5" />
      <path d="M16.5 11.25v1.5" />
    </svg>
  );
}

/** Editorial neural memory sliders — Personalization & Memory */
export function MemoryNodesIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <rect
        x="4"
        y="4.5"
        width="16"
        height="15"
        rx="3.5"
        fill="currentColor"
        fillOpacity={active ? 0.24 : 0.11}
        stroke="none"
      />
      <path d="M5 8h4.5" />
      <path d="M14.5 8H19" />
      <circle cx="12" cy="8" r="2.25" fill="currentColor" fillOpacity={active ? 0.45 : 0.2} />
      <path d="M5 16h7.5" />
      <path d="M17.5 16H19" />
      <circle cx="15" cy="16" r="2.25" fill="currentColor" fillOpacity={active ? 0.45 : 0.2} />
    </svg>
  );
}

/** Editorial circular archive arc — Recent */
export function RecentClockIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <circle
        cx="12"
        cy="12"
        r="8.25"
        fill="currentColor"
        fillOpacity={fillOpacity(active)}
        stroke="none"
      />
      <path d="M4.2 9.4A8.25 8.25 0 1 1 6.2 17.8" />
      <path d="M3.75 5.75v3.75h3.75" />
      <path d="M12 8v4.25l2.75 1.75" />
    </svg>
  );
}

/** Editorial bookmark ribbon — Saved Topic */
export function TopicThreadIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <path
        d="M6.5 4.5h11a1.5 1.5 0 0 1 1.5 1.5v13.75l-7-3.75-7 3.75V6a1.5 1.5 0 0 1 1.5-1.5Z"
        fill="currentColor"
        fillOpacity={active ? 0.28 : 0.11}
      />
      <path d="M9.5 9.25h5" />
    </svg>
  );
}

/** Editorial newsroom compass — About Us */
export function AboutCompassIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <circle
        cx="12"
        cy="12"
        r="8.5"
        fill="currentColor"
        fillOpacity={fillOpacity(active)}
        stroke="none"
      />
      <circle cx="12" cy="12" r="8.5" />
      <path
        d="M15.4 8.6l-1.9 4.9-4.9 1.9 1.9-4.9 4.9-1.9Z"
        fill="currentColor"
        fillOpacity={active ? 0.4 : 0.18}
      />
    </svg>
  );
}

/** Layered curated story cards — What We Do */
export function WhatWeDoLayersIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <path
        d="M12 4 3.75 8.5 12 13l8.25-4.5L12 4Z"
        fill="currentColor"
        fillOpacity={active ? 0.28 : 0.14}
      />
      <path d="M3.75 12.75 12 17.25l8.25-4.5" />
      <path d="M5.5 16.75 12 20.25l6.5-3.5" />
    </svg>
  );
}

/** Editorial document with rules — Terms & Conditions */
export function TermsDocumentIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <path
        d="M6.5 3.75h7.25L18.5 8.5v10.25a1.5 1.5 0 0 1-1.5 1.5H6.5a1.5 1.5 0 0 1-1.5-1.5V5.25a1.5 1.5 0 0 1 1.5-1.5Z"
        fill="currentColor"
        fillOpacity={fillOpacity(active)}
      />
      <path d="M13.5 3.75v4.5a.75.75 0 0 0 .75.75h4.25" />
      <path d="M8.5 12.5h7" />
      <path d="M8.5 16h4.75" />
    </svg>
  );
}

/** Sculpted editorial shield — Privacy & Policy */
export function PrivacyShieldIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <path
        d="M12 3.5 5 6.5v5.1c0 4.65 3.05 8.1 7 9.4 3.95-1.3 7-4.75 7-9.4V6.5l-7-3Z"
        fill="currentColor"
        fillOpacity={active ? 0.26 : 0.12}
      />
      <path d="m9.25 12.1 1.9 1.9 3.7-3.85" />
    </svg>
  );
}

/** Editorial dispatch envelope — Contact Us */
export function ContactDispatchIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <rect
        x="3.5"
        y="5.5"
        width="17"
        height="13"
        rx="3"
        fill="currentColor"
        fillOpacity={fillOpacity(active)}
      />
      <path d="m4.5 7.5 6.4 4.7a1.85 1.85 0 0 0 2.2 0l6.4-4.7" />
    </svg>
  );
}

/** Editorial paper-plane — Telegram Mini App */
export function TelegramMiniAppIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <path
        d="M20.25 4.75 3.75 11.1c-.7.27-.67 1.27.05 1.5l4.2 1.35 1.6 4.85c.22.67 1.07.82 1.5.27l2.25-2.85 4.1 3c.55.4 1.32.1 1.47-.56l2.3-12.9c.12-.7-.52-1.26-1.17-1.01Z"
        fill="currentColor"
        fillOpacity={active ? 0.28 : 0.14}
      />
      <path d="M8.1 13.9 16.5 8.4" />
    </svg>
  );
}

/** Editorial Duotone Sun — Light theme */
export function ThemeSunIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <circle
        cx="12"
        cy="12"
        r="4"
        fill="currentColor"
        fillOpacity={active ? 0.3 : 0.16}
      />
      <path d="M12 3.5v2" />
      <path d="M12 18.5v2" />
      <path d="m5.99 5.99 1.41 1.41" />
      <path d="m16.6 16.6 1.41 1.41" />
      <path d="M3.5 12h2" />
      <path d="M18.5 12h2" />
      <path d="m5.99 18.01 1.41-1.41" />
      <path d="m16.6 7.4 1.41-1.41" />
    </svg>
  );
}

/** Editorial Duotone Crescent — Dark theme */
export function ThemeMoonIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <path
        d="M19.5 14.3A7.5 7.5 0 0 1 9.7 4.5a7.5 7.5 0 1 0 9.8 9.8Z"
        fill="currentColor"
        fillOpacity={active ? 0.3 : 0.16}
      />
    </svg>
  );
}

/** Editorial Duotone Split Disc — System theme */
export function ThemeSystemIcon({ active, className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <circle cx="12" cy="12" r="8.25" />
      <path
        d="M12 3.75a8.25 8.25 0 0 1 0 16.5V3.75Z"
        fill="currentColor"
        fillOpacity={active ? 0.35 : 0.22}
        stroke="none"
      />
      <path d="M12 3.75v16.5" />
    </svg>
  );
}

/** Editorial Duotone Sign-in arrow */
export function SignInIcon({ className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <path d="M14.5 4.5h3a2 2 0 0 1 2 2v11a2 2 0 0 1-2 2h-3" />
      <path d="M4.5 12h10" />
      <path d="m10.75 8.25 3.75 3.75-3.75 3.75" />
    </svg>
  );
}

/** Editorial Duotone Sign-out arrow */
export function SignOutIcon({ className }: SidebarIconProps) {
  return (
    <svg {...baseProps(className)}>
      <path d="M9.5 4.5h-3a2 2 0 0 0-2 2v11a2 2 0 0 0 2 2h3" />
      <path d="M19.5 12h-10" />
      <path d="m15.75 8.25 3.75 3.75-3.75 3.75" />
    </svg>
  );
}
