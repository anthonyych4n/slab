import type { ReactNode } from "react";

export const MENU_BAR_HEIGHT = 22;

/** Menu bar glyph: the template image from `SlabMark.menuBarImage()`. */
export function MenuBarGlyph({ className = "" }: { className?: string }) {
  return (
    <svg viewBox="0 0 19 14" className={className} width={19} height={14} aria-hidden fill="currentColor">
      <rect x="1.7" y="1.7" width="15.6" height="10.6" rx="3.2" fill="none" stroke="currentColor" strokeWidth="1.4" />
      <rect x="3" y="3" width="7.6" height="8" rx="1.4" />
      <rect x="12" y="7.6" width="4" height="3.4" rx="1.1" />
      <rect x="12" y="3" width="4" height="3.4" rx="1.1" />
    </svg>
  );
}

/**
 * A mock Mac screen: wallpaper, a menu bar, and a work area below it where
 * windows live. `children` render inside the work area.
 */
export function DesktopFrame({
  children,
  className = "",
  workAreaRef,
  workAreaProps,
  label,
}: {
  children: ReactNode;
  className?: string;
  workAreaRef?: React.Ref<HTMLDivElement>;
  workAreaProps?: React.HTMLAttributes<HTMLDivElement>;
  label?: string;
}) {
  return (
    <div
      className={`wallpaper relative overflow-hidden rounded-[14px] ${className}`}
      style={{ boxShadow: "0 0 0 0.5px var(--hairline), 0 30px 80px -30px rgb(0 0 0 / 0.45)" }}
      aria-label={label}
    >
      <div
        className="glass-flat relative z-30 flex items-center justify-between px-3 text-[11px] font-medium text-fg/80"
        style={{ height: MENU_BAR_HEIGHT, borderRadius: 0 }}
        aria-hidden
      >
        <div className="flex items-center gap-3.5">
          <span className="block size-2.5 rounded-full bg-fg/70" />
          <span className="font-semibold">Finder</span>
          <span className="hidden sm:inline">File</span>
          <span className="hidden sm:inline">Edit</span>
          <span className="hidden sm:inline">View</span>
        </div>
        <div className="flex items-center gap-3">
          <MenuBarGlyph className="text-fg/85" />
          <span className="tabular-nums">9:41</span>
        </div>
      </div>
      <div
        ref={workAreaRef}
        {...workAreaProps}
        className={`absolute inset-x-0 bottom-0 ${workAreaProps?.className ?? ""}`}
        style={{ top: MENU_BAR_HEIGHT, ...workAreaProps?.style }}
      >
        {children}
      </div>
    </div>
  );
}
