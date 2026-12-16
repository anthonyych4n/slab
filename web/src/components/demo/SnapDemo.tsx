"use client";

import { AnimatePresence, motion } from "motion/react";
import { useReducedMotion } from "../useReducedMotion";
import { useCallback, useEffect, useRef, useState } from "react";
import { FLYOUT_LAYOUTS, LAYOUTS, toFrame, type Layout, type Rect, type Unit } from "@/lib/layouts";
import { APPS, AppIcon, type AppKind } from "../apps";
import { DesktopFrame } from "../DesktopFrame";
import { PreviewBadge } from "../HeroDesktop";
import { LayoutGlyph } from "../LayoutGlyph";
import { MockWindowChrome } from "../MockWindow";
import { useElementSize } from "../useElementSize";

/* ------------------------------------------------------------------ */
/* Model                                                               */
/* ------------------------------------------------------------------ */

/** Rects in this file are fractions (0–1) of the work area unless named `px`. */
type Win = { frame: Rect; /** Pre-snap frame; non-null while snapped. */ restore: Rect | null };
type Edge = "left" | "right" | "top" | "tl" | "tr" | "bl" | "br";
type Target =
  | { kind: "edge"; edge: Edge; rect: Rect; label: string }
  | { kind: "flyout"; layout: Layout; zoneId: string; rect: Rect; label: string };
type Flyout = { anchor: "left" | "right" | "top"; x: number; y: number };
type Assist = { layout: Layout; filled: Record<string, AppKind> };
type Hud = { id: number; keys: string[]; label: string };

const APP_ORDER: AppKind[] = ["inbox", "terminal", "browser", "editor"];

const INITIAL_WINS: Record<AppKind, Win> = {
  editor: { frame: { x: 0.05, y: 0.07, w: 0.5, h: 0.62 }, restore: null },
  browser: { frame: { x: 0.4, y: 0.14, w: 0.5, h: 0.6 }, restore: null },
  terminal: { frame: { x: 0.16, y: 0.48, w: 0.4, h: 0.44 }, restore: null },
  inbox: { frame: { x: 0.57, y: 0.44, w: 0.37, h: 0.48 }, restore: null },
};

const unit = (layout: Layout, zoneId: string): Unit => layout.zones.find((z) => z.id === zoneId)!.unit;

/** What each edge or corner snaps to, and the layout Snap Assist then fills. */
const EDGE_SNAPS: Record<Edge, { unit: Unit; label: string; layout?: Layout; zoneId?: string }> = {
  left: { unit: unit(LAYOUTS.leftRight, "left"), label: "Left half", layout: LAYOUTS.leftRight, zoneId: "left" },
  right: { unit: unit(LAYOUTS.leftRight, "right"), label: "Right half", layout: LAYOUTS.leftRight, zoneId: "right" },
  top: { unit: unit(LAYOUTS.fullscreen, "full"), label: "Maximize" },
  tl: { unit: unit(LAYOUTS.quad, "topLeft"), label: "Top-left quarter", layout: LAYOUTS.quad, zoneId: "topLeft" },
  tr: { unit: unit(LAYOUTS.quad, "topRight"), label: "Top-right quarter", layout: LAYOUTS.quad, zoneId: "topRight" },
  bl: { unit: unit(LAYOUTS.quad, "bottomLeft"), label: "Bottom-left quarter", layout: LAYOUTS.quad, zoneId: "bottomLeft" },
  br: { unit: unit(LAYOUTS.quad, "bottomRight"), label: "Bottom-right quarter", layout: LAYOUTS.quad, zoneId: "bottomRight" },
};

/** ⌃⌥ shortcuts, matching the Mac app's defaults. */
const SHORTCUTS: Record<string, { key: string; label: string; unit?: Unit }> = {
  ArrowLeft: { key: "←", label: "Left half", unit: unit(LAYOUTS.leftRight, "left") },
  ArrowRight: { key: "→", label: "Right half", unit: unit(LAYOUTS.leftRight, "right") },
  ArrowUp: { key: "↑", label: "Top half", unit: unit(LAYOUTS.topBottom, "top") },
  ArrowDown: { key: "↓", label: "Bottom half", unit: unit(LAYOUTS.topBottom, "bottom") },
  Enter: { key: "↩", label: "Full screen", unit: unit(LAYOUTS.fullscreen, "full") },
  KeyZ: { key: "Z", label: "Unsnap" },
};

/* Flyout geometry: the same numbers as `FlyoutGeometry` in SnapFlyoutWindow.swift. */
const FLY = { cols: 3, cardW: 120, cardH: 80, cardPad: 6, spacing: 6, inset: 10, header: 36 };
const FLY_ROWS = Math.ceil(FLYOUT_LAYOUTS.length / FLY.cols);
const FLY_W = FLY.inset * 2 + FLY.cols * FLY.cardW + (FLY.cols - 1) * FLY.spacing;
const FLY_H = FLY.header + FLY_ROWS * FLY.cardH + (FLY_ROWS - 1) * FLY.spacing + FLY.inset;
const FLY_EDGE_INSET = 6;
const FLY_STICKY = 24;

function cardFrame(i: number): Rect {
  const row = Math.floor(i / FLY.cols);
  const col = i % FLY.cols;
  return {
    x: FLY.inset + col * (FLY.cardW + FLY.spacing),
    y: FLY.header + row * (FLY.cardH + FLY.spacing),
    w: FLY.cardW,
    h: FLY.cardH,
  };
}

const inside = (r: Rect, x: number, y: number) => x >= r.x && x <= r.x + r.w && y >= r.y && y <= r.y + r.h;
const clamp = (v: number, lo: number, hi: number) => Math.max(lo, Math.min(hi, v));

/** Which flyout zone is under a point in the flyout's own (unscaled) space. */
function flyoutHit(x: number, y: number): { layout: Layout; zoneId: string } | null {
  for (let i = 0; i < FLYOUT_LAYOUTS.length; i++) {
    const card = cardFrame(i);
    if (!inside(card, x, y)) continue;
    const layout = FLYOUT_LAYOUTS[i];
    const g = { x: card.x + FLY.cardPad, y: card.y + FLY.cardPad, w: card.w - FLY.cardPad * 2, h: card.h - FLY.cardPad * 2 };
    // Over the card's padding: treat it as the nearest edge of the glyph.
    const gx = clamp(x, g.x, g.x + g.w - 0.01);
    const gy = clamp(y, g.y, g.y + g.h - 0.01);
    const zone =
      layout.zones.find((z) => {
        const f = toFrame(z.unit, g.w, g.h);
        return inside({ x: g.x + f.x, y: g.y + f.y, w: f.w, h: f.h }, gx, gy);
      }) ?? layout.zones[0];
    return { layout, zoneId: zone.id };
  }
  return null;
}

/* ------------------------------------------------------------------ */
/* Component                                                           */
/* ------------------------------------------------------------------ */

export default function SnapDemo() {
  const reduceMotion = useReducedMotion();
  const workRef = useRef<HTMLDivElement>(null);
  const { width: W, height: H } = useElementSize(workRef);

  const [wins, setWins] = useState(INITIAL_WINS);
  const [order, setOrder] = useState<AppKind[]>(APP_ORDER);
  const [focused, setFocused] = useState<AppKind | null>(null);
  const [dragging, setDragging] = useState<AppKind | null>(null);
  const [target, setTarget] = useState<Target | null>(null);
  const [flyout, setFlyout] = useState<Flyout | null>(null);
  const [assist, setAssist] = useState<Assist | null>(null);
  const [hud, setHud] = useState<Hud | null>(null);
  const [announcement, setAnnouncement] = useState("");

  const flyoutRef = useRef<Flyout | null>(null);
  const targetRef = useRef<Target | null>(null);
  const winsRef = useRef(wins);
  const drag = useRef<{
    app: AppKind;
    pointerId: number;
    offX: number;
    offY: number;
    startX: number;
    startY: number;
    moved: boolean;
    box: DOMRect;
  } | null>(null);
  const windowEls = useRef<Partial<Record<AppKind, HTMLDivElement | null>>>({});
  const assistRef = useRef<HTMLDivElement>(null);
  const hudSeq = useRef(0);
  const hudTimer = useRef<ReturnType<typeof setTimeout> | undefined>(undefined);

  useEffect(() => {
    winsRef.current = wins;
  }, [wins]);

  const flyScale = clamp(W / 980, 0.56, 1);
  const portrait = H > W;

  const raise = useCallback((app: AppKind) => {
    setOrder((o) => (o[o.length - 1] === app ? o : [...o.filter((a) => a !== app), app]));
  }, []);

  const snapTo = useCallback(
    (app: AppKind, rect: Rect, label: string) => {
      setWins((all) => {
        const w = all[app];
        return { ...all, [app]: { frame: rect, restore: w.restore ?? w.frame } };
      });
      raise(app);
      setAnnouncement(`${APPS[app].name} snapped to ${label}.`);
    },
    [raise],
  );

  /* ---------------- Dragging ---------------- */

  const localPoint = (e: React.PointerEvent, box: DOMRect) => ({ x: e.clientX - box.left, y: e.clientY - box.top });

  const updateFlyout = (next: Flyout | null) => {
    flyoutRef.current = next;
    setFlyout(next);
  };
  const updateTarget = (next: Target | null) => {
    targetRef.current = next;
    setTarget(next);
  };

  function onTitlePointerDown(app: AppKind, e: React.PointerEvent<HTMLDivElement>) {
    if (e.button !== 0 || !workRef.current) return;
    e.preventDefault();
    windowEls.current[app]?.focus({ preventScroll: true });
    setFocused(app);
    raise(app);
    setAssist(null);
    const box = workRef.current.getBoundingClientRect();
    const p = localPoint(e, box);
    const f = winsRef.current[app].frame;
    try {
      e.currentTarget.setPointerCapture(e.pointerId);
    } catch {
      // Synthetic or already-released pointers can't be captured; dragging still works while over the title bar.
    }
    drag.current = {
      app,
      pointerId: e.pointerId,
      offX: p.x - f.x * box.width,
      offY: p.y - f.y * box.height,
      startX: p.x,
      startY: p.y,
      moved: false,
      box,
    };
  }

  function onTitlePointerMove(e: React.PointerEvent<HTMLDivElement>) {
    const d = drag.current;
    if (!d || d.pointerId !== e.pointerId) return;
    const { width: bw, height: bh } = d.box;
    const p = localPoint(e, d.box);

    if (!d.moved) {
      if (Math.hypot(p.x - d.startX, p.y - d.startY) < 4) return;
      d.moved = true;
      setDragging(d.app);
      // Dragging a snapped window restores its old size under the cursor,
      // keeping the grab point at the same spot along the title bar.
      const w = winsRef.current[d.app];
      if (w.restore) {
        const fx = w.frame.x * bw;
        const fw = w.frame.w * bw;
        const rw = w.restore.w * bw;
        d.offX = ((p.x - fx) / fw) * rw;
        d.offY = Math.min(d.offY, 14);
        setWins((all) => ({ ...all, [d.app]: { frame: { ...w.restore!, x: 0, y: 0 }, restore: null } }));
      }
    }

    // Move the window, keeping its title bar reachable.
    setWins((all) => {
      const f = all[d.app].frame;
      const pw = f.w * bw;
      const x = clamp(p.x - d.offX, -pw + 60, bw - 60);
      const y = clamp(p.y - d.offY, 0, bh - 30);
      return { ...all, [d.app]: { ...all[d.app], frame: { ...f, x: x / bw, y: y / bh } } };
    });

    // Edge and corner hot zones. The pointer can leave the desktop while
    // captured; anything past an edge counts as that edge.
    const hot = 16;
    const corner = Math.max(36, Math.min(bw, bh) * 0.14);
    const atLeft = p.x <= hot;
    const atRight = p.x >= bw - hot;
    const atTop = p.y <= hot;
    let edge: Edge | null = null;
    if (atLeft) edge = p.y <= corner ? "tl" : p.y >= bh - corner ? "bl" : "left";
    else if (atRight) edge = p.y <= corner ? "tr" : p.y >= bh - corner ? "br" : "right";
    else if (atTop) edge = p.x <= corner ? "tl" : p.x >= bw - corner ? "tr" : "top";
    // The bottom edge is ignored on purpose, as in the app (it's where the Dock lives).

    // Flyout: open at the left, right or top edge; stay open while the
    // pointer is on it or in a 24px margin around it.
    const s = clamp(bw / 980, 0.56, 1);
    const fw = FLY_W * s;
    const fh = FLY_H * s;
    let fly = flyoutRef.current;
    const onFlyout =
      fly && inside({ x: fly.x - FLY_STICKY, y: fly.y - FLY_STICKY, w: fw + FLY_STICKY * 2, h: fh + FLY_STICKY * 2 }, p.x, p.y);
    if (!onFlyout) {
      if (edge === "left" || edge === "right" || edge === "top") {
        const i = FLY_EDGE_INSET;
        fly =
          edge === "top"
            ? { anchor: "top", x: clamp(p.x - fw / 2, i, bw - fw - i), y: i }
            : { anchor: edge, x: edge === "left" ? i : bw - fw - i, y: clamp(p.y - fh / 2, i, bh - fh - i) };
      } else {
        fly = null;
      }
      updateFlyout(fly);
    }

    // What would we snap to? A flyout zone wins over the edge itself.
    let next: Target | null = null;
    if (fly) {
      const hit = flyoutHit((p.x - fly.x) / s, (p.y - fly.y) / s);
      if (hit) {
        const zone = hit.layout.zones.find((z) => z.id === hit.zoneId)!;
        next = {
          kind: "flyout",
          layout: hit.layout,
          zoneId: hit.zoneId,
          rect: toFrame(zone.unit),
          label: `${hit.layout.name}, ${zone.label}`,
        };
      }
    }
    if (!next && edge) {
      const snap =
        edge === "top" && bh > bw ? { unit: unit(LAYOUTS.topBottom, "top"), label: "Top half" } : EDGE_SNAPS[edge];
      next = { kind: "edge", edge, rect: toFrame(snap.unit), label: snap.label };
    }
    const prev = targetRef.current;
    if (
      prev?.label !== next?.label ||
      (prev?.kind === "flyout" && next?.kind === "flyout" && prev.layout.id !== next.layout.id)
    ) {
      updateTarget(next);
    }
  }

  function endDrag(e: React.PointerEvent<HTMLDivElement>, cancelled: boolean) {
    const d = drag.current;
    if (!d || d.pointerId !== e.pointerId) return;
    drag.current = null;
    setDragging(null);
    const t = targetRef.current;
    updateFlyout(null);
    updateTarget(null);
    if (cancelled || !d.moved || !t) return;

    snapTo(d.app, t.rect, t.label);

    // Snap Assist: offer the other windows for the rest of this layout.
    let layout: Layout | undefined;
    let zoneId: string | undefined;
    if (t.kind === "flyout") {
      layout = t.layout;
      zoneId = t.zoneId;
    } else {
      layout = EDGE_SNAPS[t.edge].layout;
      zoneId = EDGE_SNAPS[t.edge].zoneId;
      if (t.edge === "top" && portrait) {
        layout = LAYOUTS.topBottom;
        zoneId = "top";
      }
    }
    if (layout && zoneId && layout.zones.length > 1) {
      setAssist({ layout, filled: { [zoneId]: d.app } });
    }
  }

  /* ---------------- Snap Assist ---------------- */

  const remainingZones = assist ? assist.layout.zones.filter((z) => !assist.filled[z.id]) : [];
  const candidates = assist ? APP_ORDER.filter((a) => !Object.values(assist.filled).includes(a)).reverse() : [];
  const assistOpen = assist !== null && remainingZones.length > 0 && candidates.length > 0;

  function pickFromAssist(zoneId: string, app: AppKind) {
    if (!assist) return;
    const zone = assist.layout.zones.find((z) => z.id === zoneId)!;
    snapTo(app, toFrame(zone.unit), `${assist.layout.name}, ${zone.label}`);
    setAssist({ ...assist, filled: { ...assist.filled, [zoneId]: app } });
  }

  useEffect(() => {
    if (!assistOpen) return;
    const onKey = (e: KeyboardEvent) => {
      if (e.key === "Escape") setAssist(null);
    };
    const onDown = (e: PointerEvent) => {
      if (!assistRef.current?.contains(e.target as Node)) setAssist(null);
    };
    document.addEventListener("keydown", onKey);
    document.addEventListener("pointerdown", onDown, true);
    return () => {
      document.removeEventListener("keydown", onKey);
      document.removeEventListener("pointerdown", onDown, true);
    };
  }, [assistOpen]);

  // Move keyboard focus into Snap Assist when it opens.
  const assistKey = assist ? `${assist.layout.id}:${Object.keys(assist.filled).join(",")}` : "";
  useEffect(() => {
    if (!assistOpen) return;
    const id = requestAnimationFrame(() => {
      assistRef.current?.querySelector<HTMLButtonElement>("button")?.focus({ preventScroll: true });
    });
    return () => cancelAnimationFrame(id);
  }, [assistOpen, assistKey]);

  /* ---------------- Keyboard ---------------- */

  function onWindowKeyDown(app: AppKind, e: React.KeyboardEvent) {
    if (!e.ctrlKey || !e.altKey || e.metaKey) return;
    const sc = SHORTCUTS[e.code];
    if (!sc) return;
    e.preventDefault();
    setAssist(null);
    clearTimeout(hudTimer.current);
    hudSeq.current += 1;
    setHud({ id: hudSeq.current, keys: ["⌃", "⌥", sc.key], label: sc.label });
    hudTimer.current = setTimeout(() => setHud(null), 1400);
    if (sc.unit) {
      snapTo(app, toFrame(sc.unit), sc.label);
    } else {
      const w = winsRef.current[app];
      if (w.restore) {
        setWins((all) => ({ ...all, [app]: { frame: w.restore!, restore: null } }));
        setAnnouncement(`${APPS[app].name} restored to its previous size.`);
      }
    }
  }

  useEffect(() => () => clearTimeout(hudTimer.current), []);

  function reset() {
    setWins(INITIAL_WINS);
    setOrder(APP_ORDER);
    setAssist(null);
    setFocused(null);
    setAnnouncement("Desktop reset.");
  }

  /* ---------------- Render ---------------- */

  const px = (r: Rect) => ({ x: r.x * W, y: r.y * H, width: r.w * W, height: r.h * H });
  const ready = W > 0 && H > 0;
  const winSpring = reduceMotion ? { duration: 0 } : ({ type: "spring", bounce: 0, visualDuration: 0.35 } as const);
  const panelFade = { duration: reduceMotion ? 0.12 : 0.16, ease: "easeOut" } as const;

  const previewRect = target ? px(target.rect) : null;
  const flyHighlight = target?.kind === "flyout" ? target : null;

  return (
    <div>
      <DesktopFrame
        className="aspect-[4/3] w-full select-none sm:aspect-[16/10]"
        workAreaRef={workRef}
        workAreaProps={{
          onPointerDown: (e) => {
            if (e.target === e.currentTarget) setFocused(null);
          },
        }}
      >
        {ready &&
          order.map((app, z) => {
            const w = wins[app];
            const isDragging = dragging === app;
            return (
              <motion.div
                key={app}
                ref={(el) => {
                  windowEls.current[app] = el;
                }}
                role="group"
                aria-label={`${APPS[app].name} window${w.restore ? ", snapped" : ""}`}
                aria-describedby="demo-keyboard-help"
                tabIndex={0}
                onFocus={() => {
                  setFocused(app);
                  raise(app);
                }}
                onKeyDown={(e) => onWindowKeyDown(app, e)}
                className="group absolute top-0 left-0 p-[3px] outline-none"
                style={{ zIndex: isDragging ? 52 : 10 + z }}
                initial={false}
                animate={px(w.frame)}
                transition={isDragging ? { duration: 0 } : winSpring}
              >
                <div className="h-full w-full rounded-[13px] group-focus-visible:outline-2 group-focus-visible:outline-offset-1 group-focus-visible:outline-accent">
                  <MockWindowChrome
                    app={APPS[app]}
                    focused={focused === app}
                    titleBarProps={{
                      onPointerDown: (e) => onTitlePointerDown(app, e),
                      onPointerMove: onTitlePointerMove,
                      onPointerUp: (e) => endDrag(e, false),
                      onPointerCancel: (e) => endDrag(e, true),
                      className: isDragging ? "cursor-grabbing" : "cursor-grab",
                      style: { touchAction: "none" },
                    }}
                  />
                </div>
              </motion.div>
            );
          })}

        {/* Snap preview */}
        <AnimatePresence>
          {previewRect && dragging && (
            <motion.div
              key="preview"
              className="pointer-events-none absolute top-0 left-0 z-50 p-[6px]"
              initial={
                reduceMotion
                  ? { opacity: 0, ...previewRect }
                  : { opacity: 0, x: previewRect.x + 7, y: previewRect.y + 7, width: previewRect.width - 14, height: previewRect.height - 14 }
              }
              animate={{ opacity: 1, ...previewRect }}
              exit={{ opacity: 0, transition: { duration: 0.12, ease: "easeOut" } }}
              transition={
                reduceMotion
                  ? { duration: 0.12 }
                  : { type: "spring", bounce: 0, visualDuration: 0.25, opacity: { duration: 0.14, ease: "easeOut" } }
              }
            >
              <div className="snap-preview flex h-full w-full items-center justify-center overflow-hidden">
                <PreviewBadge app={dragging} />
              </div>
            </motion.div>
          )}
        </AnimatePresence>

        {/* Layout flyout */}
        <AnimatePresence>
          {flyout && dragging && (
            <motion.div
              key="flyout"
              className="glass pointer-events-none absolute top-0 left-0 z-[60] origin-top-left overflow-hidden"
              style={{ width: FLY_W, height: FLY_H, left: flyout.x, top: flyout.y, borderRadius: 20, scale: flyScale }}
              initial={{
                opacity: 0,
                x: reduceMotion ? 0 : flyout.anchor === "left" ? -10 : flyout.anchor === "right" ? 10 : 0,
                y: reduceMotion || flyout.anchor !== "top" ? 0 : -10,
              }}
              animate={{ opacity: 1, x: 0, y: 0 }}
              exit={{ opacity: 0, transition: { duration: 0.08 } }}
              transition={panelFade}
              aria-hidden
            >
              <div className="flex items-center gap-2 px-3.5" style={{ height: FLY.header }}>
                <AppIcon app={APPS[dragging]} size={16} />
                <span className="text-[12px] font-semibold">Snap {APPS[dragging].name}</span>
                <span className="ml-auto text-[10px] font-semibold tracking-wide text-subtle uppercase">Drop on a zone</span>
              </div>
              {FLYOUT_LAYOUTS.map((layout, i) => {
                const c = cardFrame(i);
                const hovered = flyHighlight?.layout.id === layout.id;
                return (
                  <div
                    key={layout.id}
                    className="absolute rounded-[10px] transition-[background-color] duration-100 ease-out"
                    style={{
                      left: c.x,
                      top: c.y,
                      width: c.w,
                      height: c.h,
                      padding: FLY.cardPad,
                      background: hovered ? "var(--fill-strong)" : "var(--fill)",
                    }}
                  >
                    <LayoutGlyph
                      zones={layout.zones}
                      active={hovered}
                      highlightedZone={hovered ? flyHighlight.zoneId : null}
                      className="h-full w-full"
                    />
                  </div>
                );
              })}
            </motion.div>
          )}
        </AnimatePresence>

        {/* Snap Assist */}
        <div ref={assistRef}>
          <AnimatePresence>
            {assistOpen &&
              remainingZones.map((zone) => {
                const r = px(toFrame(zone.unit));
                const compact = r.width < 170 || r.height < 120;
                return (
                  <motion.div
                    key={`${assist.layout.id}-${zone.id}`}
                    className="absolute z-[55] p-[6px]"
                    style={{ left: r.x, top: r.y, width: r.width, height: r.height }}
                    initial={{ opacity: 0, scale: reduceMotion ? 1 : 0.98 }}
                    animate={{ opacity: 1, scale: 1 }}
                    exit={{ opacity: 0, transition: { duration: 0.12 } }}
                    transition={panelFade}
                  >
                    <div
                      role="dialog"
                      aria-label={`Snap Assist: choose a window for ${zone.label}`}
                      className="glass flex h-full w-full flex-col overflow-hidden rounded-[20px]"
                      style={{ padding: compact ? 6 : 10 }}
                    >
                      {!compact && (
                        <p className="px-1 pt-0.5 pb-2 text-[10px] font-semibold tracking-wide text-subtle uppercase">
                          Snap Assist · {zone.label}
                        </p>
                      )}
                      <ul className={`grid min-h-0 flex-1 content-start gap-1.5 overflow-auto ${compact ? "" : "grid-cols-[repeat(auto-fill,minmax(110px,1fr))]"}`}>
                        {candidates.map((app) => (
                          <li key={app}>
                            <button
                              type="button"
                              onClick={() => pickFromAssist(zone.id, app)}
                              className="flex w-full items-center gap-2 rounded-[10px] bg-fill px-2 py-1.5 text-left text-[12px] font-medium transition-[background-color,scale] duration-100 ease-out hover:bg-fill-strong active:scale-[0.96] focus-visible:outline-offset-0"
                              style={compact ? { padding: "3px 6px", fontSize: 11 } : undefined}
                            >
                              <AppIcon app={APPS[app]} size={compact ? 14 : 18} />
                              <span className="truncate">{APPS[app].name}</span>
                            </button>
                          </li>
                        ))}
                      </ul>
                    </div>
                  </motion.div>
                );
              })}
          </AnimatePresence>
        </div>

        {/* Shortcut HUD */}
        <div className="pointer-events-none absolute inset-x-0 bottom-4 z-[70] flex justify-center">
          <AnimatePresence>
            {hud && (
              <motion.div
                key={hud.id}
                className="glass flex items-center gap-2 rounded-full py-1.5 pr-3.5 pl-2"
                initial={{ opacity: 0, y: reduceMotion ? 0 : 6 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, transition: { duration: 0.15 } }}
                transition={{ duration: 0.14, ease: "easeOut" }}
                aria-hidden
              >
                <span className="flex gap-1">
                  {hud.keys.map((k) => (
                    <kbd key={k} className="keycap">
                      {k}
                    </kbd>
                  ))}
                </span>
                <span className="text-[12px] font-medium">{hud.label}</span>
              </motion.div>
            )}
          </AnimatePresence>
        </div>
      </DesktopFrame>

      <div className="mt-4 flex flex-col items-start justify-between gap-3 text-[13px] text-muted sm:flex-row sm:items-center">
        <p id="demo-keyboard-help">
          {portrait ? "Drag a title bar to the left, right or top edge." : "Drag a window by its title bar to an edge or corner."} Or focus a
          window and press <kbd className="keycap">⌃</kbd> <kbd className="keycap">⌥</kbd> with an arrow key.
        </p>
        <button
          type="button"
          onClick={reset}
          className="shrink-0 rounded-full bg-fill px-3.5 py-1.5 text-[13px] font-medium text-fg transition-[background-color,scale] duration-150 ease-out hover:bg-fill-strong active:scale-[0.96]"
        >
          Reset desktop
        </button>
      </div>
      <p className="sr-only" aria-live="polite">
        {announcement}
      </p>
    </div>
  );
}
