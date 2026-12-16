"use client";

import { AnimatePresence, motion, useInView } from "motion/react";
import { useReducedMotion } from "./useReducedMotion";
import { useEffect, useRef, useState } from "react";
import { LAYOUTS, toFrame, type Layout, type Rect } from "@/lib/layouts";
import { APPS, AppIcon, type AppKind } from "./apps";
import { DesktopFrame } from "./DesktopFrame";
import { LayoutGlyph } from "./LayoutGlyph";
import { MockWindowChrome } from "./MockWindow";

type Step = { layout: Layout; lead: AppKind; zones: Record<AppKind, string> };

const HERO_APPS: AppKind[] = ["editor", "browser", "terminal"];

/** The loop: each step snaps all three windows into a new layout. */
const STEPS: Step[] = [
  {
    layout: LAYOUTS.mainLeftTwoRight,
    lead: "editor",
    zones: { editor: "main", browser: "topRight", terminal: "bottomRight" } as Record<AppKind, string>,
  },
  {
    layout: LAYOUTS.threeCol,
    lead: "browser",
    zones: { browser: "left", editor: "center", terminal: "right" } as Record<AppKind, string>,
  },
  {
    layout: LAYOUTS.twoLeftMainRight,
    lead: "editor",
    zones: { terminal: "topLeft", browser: "bottomLeft", editor: "main" } as Record<AppKind, string>,
  },
  {
    layout: LAYOUTS.quad,
    lead: "terminal",
    zones: { terminal: "bottomRight", editor: "topLeft", browser: "topRight" } as Record<AppKind, string>,
  },
];

/** Free-floating start positions, in percent of the work area. */
const SCATTERED: Record<string, Rect> = {
  editor: { x: 6, y: 10, w: 50, h: 62 },
  browser: { x: 40, y: 22, w: 46, h: 58 },
  terminal: { x: 22, y: 48, w: 38, h: 42 },
};

// Timeline, in ms from the start of a step.
const PREVIEW_AT = 0;
const SNAP_AT = 520;
const PREVIEW_OUT_AT = 1250;
const STEP_LENGTH = 3400;

const spring = { type: "spring", bounce: 0, visualDuration: 0.55 } as const;

function frameFor(step: Step, app: AppKind): Rect {
  const zone = step.layout.zones.find((z) => z.id === step.zones[app]);
  return zone ? toFrame(zone.unit, 100, 100) : SCATTERED[app];
}

const pct = (r: Rect) => ({ left: `${r.x}%`, top: `${r.y}%`, width: `${r.w}%`, height: `${r.h}%` });

export function HeroDesktop() {
  const rootRef = useRef<HTMLDivElement>(null);
  const inView = useInView(rootRef, { amount: 0.3 });
  const reduceMotion = useReducedMotion();

  // Reduced motion gets a still, already-tiled desktop.
  const [placed, setPlaced] = useState(-1);
  const [preview, setPreview] = useState<number | null>(null);
  const nextRef = useRef(0);
  const placedNow = reduceMotion ? 0 : placed;

  useEffect(() => {
    if (reduceMotion || !inView) return;
    const timers: ReturnType<typeof setTimeout>[] = [];
    const at = (ms: number, fn: () => void) => timers.push(setTimeout(fn, ms));

    const run = () => {
      if (document.hidden) {
        at(1000, run);
        return;
      }
      const i = nextRef.current;
      nextRef.current = (i + 1) % STEPS.length;
      at(PREVIEW_AT, () => setPreview(i));
      at(SNAP_AT, () => setPlaced(i));
      at(PREVIEW_OUT_AT, () => setPreview(null));
      at(STEP_LENGTH, run);
    };
    at(placed === -1 ? 900 : 1200, run);
    return () => timers.forEach(clearTimeout);
    // `placed` only seeds the first delay; re-running on every step would reset the loop.
    // eslint-disable-next-line react-hooks/exhaustive-deps
  }, [inView, reduceMotion]);

  const step = placedNow >= 0 ? STEPS[placedNow] : null;
  const previewStep = !reduceMotion && preview !== null ? STEPS[preview] : null;
  const captionStep = previewStep ?? step;

  return (
    <div ref={rootRef} className="relative">
      <DesktopFrame className="aspect-[4/3] w-full sm:aspect-[16/10]" label="Animated preview of Slab snapping three windows into different layouts">
        {/* Snap preview, inset 6px from the lead window's target zone. */}
        <AnimatePresence>
          {previewStep && (
            <motion.div
              key="preview"
              className="absolute z-10 p-[6px]"
              style={pct(frameFor(previewStep, previewStep.lead))}
              initial={{ opacity: 0, scale: 0.97 }}
              animate={{ opacity: 1, scale: 1 }}
              exit={{ opacity: 0, transition: { duration: 0.25, ease: "easeOut" } }}
              transition={{ duration: 0.22, ease: "easeOut" }}
            >
              <div className="snap-preview flex h-full w-full items-center justify-center">
                <PreviewBadge app={previewStep.lead} />
              </div>
            </motion.div>
          )}
        </AnimatePresence>

        {HERO_APPS.map((app, order) => {
          const target = step ? frameFor(step, app) : SCATTERED[app];
          const isLead = step?.lead === app;
          const delay = step && !isLead ? 0.06 + order * 0.07 : 0;
          return (
            <motion.div
              key={app}
              className="absolute p-[3px]"
              style={{ zIndex: isLead ? 20 : 12 + order }}
              initial={false}
              animate={pct(target)}
              transition={reduceMotion ? { duration: 0 } : { ...spring, delay }}
            >
              <MockWindowChrome app={APPS[app]} focused={isLead || !step} />
            </motion.div>
          );
        })}

        {/* Caption: which layout just snapped. */}
        <div className="pointer-events-none absolute inset-x-0 bottom-3 z-30 flex justify-center">
          <AnimatePresence mode="wait" initial={false}>
            {captionStep && (
              <motion.div
                key={captionStep.layout.id}
                className="glass flex items-center gap-2 rounded-full py-1.5 pr-3.5 pl-2 text-[12px] font-medium"
                initial={reduceMotion ? false : { opacity: 0, y: 6 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, y: -4, transition: { duration: 0.12 } }}
                transition={{ duration: 0.2, ease: "easeOut" }}
              >
                <LayoutGlyph zones={captionStep.layout.zones} active gap={2} className="h-4 w-6" />
                {captionStep.layout.name}
              </motion.div>
            )}
          </AnimatePresence>
        </div>
      </DesktopFrame>
    </div>
  );
}

export function PreviewBadge({ app }: { app: AppKind }) {
  return (
    <div className="flex flex-col items-center gap-1.5 text-center">
      <AppIcon app={APPS[app]} size={28} />
      <span className="text-[11px] font-semibold text-fg/80">{APPS[app].name}</span>
    </div>
  );
}
