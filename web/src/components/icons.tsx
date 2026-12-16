/** Small line icons: 1.5px stroke, currentColor, one set for the whole page. */
type P = { className?: string };
const base = {
  fill: "none",
  stroke: "currentColor",
  strokeWidth: 1.5,
  strokeLinecap: "round" as const,
  strokeLinejoin: "round" as const,
  "aria-hidden": true,
};

export const GitHubIcon = ({ className }: P) => (
  <svg viewBox="0 0 16 16" className={className} fill="currentColor" aria-hidden>
    <path d="M8 0C3.58 0 0 3.58 0 8c0 3.54 2.29 6.53 5.47 7.59.4.07.55-.17.55-.38 0-.19-.01-.82-.01-1.49-2.01.37-2.53-.49-2.69-.94-.09-.23-.48-.94-.82-1.13-.28-.15-.68-.52-.01-.53.63-.01 1.08.58 1.23.82.72 1.21 1.87.87 2.33.66.07-.52.28-.87.51-1.07-1.78-.2-3.64-.89-3.64-3.95 0-.87.31-1.59.82-2.15-.08-.2-.36-1.02.08-2.12 0 0 .67-.21 2.2.82.64-.18 1.32-.27 2-.27.68 0 1.36.09 2 .27 1.53-1.04 2.2-.82 2.2-.82.44 1.1.16 1.92.08 2.12.51.56.82 1.27.82 2.15 0 3.07-1.87 3.75-3.65 3.95.29.25.54.73.54 1.48 0 1.07-.01 1.93-.01 2.2 0 .21.15.46.55.38A8.013 8.013 0 0016 8c0-4.42-3.58-8-8-8z" />
  </svg>
);

export const DownloadIcon = ({ className }: P) => (
  <svg viewBox="0 0 20 20" className={className} {...base} strokeWidth={2}>
    <path d="M10 3.5v9M6 9l4 4 4-4M4 16.5h12" />
  </svg>
);

export const ArrowIcon = ({ className }: P) => (
  <svg viewBox="0 0 20 20" className={className} {...base} strokeWidth={2}>
    <path d="M7.5 5 12.5 10l-5 5" />
  </svg>
);

export const DisplaysIcon = ({ className }: P) => (
  <svg viewBox="0 0 48 32" className={className} {...base}>
    <rect x="2" y="4" width="24" height="17" rx="2.5" />
    <rect x="29" y="2" width="17" height="24" rx="2.5" />
    <path d="M10 28h8M14 21v7M37.5 26v3" />
    <path d="M26 12.5h3" strokeDasharray="1 2" />
  </svg>
);

export const CheckIcon = ({ className }: P) => (
  <svg viewBox="0 0 16 16" className={className} {...base} strokeWidth={1.8}>
    <path d="m3.5 8.5 3 3 6-7" />
  </svg>
);

export const CopyIcon = ({ className }: P) => (
  <svg viewBox="0 0 16 16" className={className} {...base}>
    <rect x="5.5" y="5.5" width="8" height="8" rx="1.8" />
    <path d="M10.5 3.5v-.2A1.3 1.3 0 0 0 9.2 2H3.3A1.3 1.3 0 0 0 2 3.3v5.9a1.3 1.3 0 0 0 1.3 1.3h.2" />
  </svg>
);

export const ChevronIcon = ({ className }: P) => (
  <svg viewBox="0 0 16 16" className={className} {...base} strokeWidth={1.8}>
    <path d="m4 6 4 4 4-4" />
  </svg>
);
