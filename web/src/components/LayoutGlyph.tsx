import { toFrame, type Zone } from "@/lib/layouts";

export type ZoneState = "idle" | "considered" | "highlighted";

/**
 * A layout in miniature, drawn the same way as the Mac app's `LayoutGlyph`:
 * zones from their unit rects, inset by half the gap so neighbours never touch.
 *
 * Either pass explicit state (`active`, `highlightedZone`) or set `hoverable`
 * to let CSS drive it (card hover tints every zone, zone hover lights one).
 */
export function LayoutGlyph({
  zones,
  active = false,
  highlightedZone,
  hoverable = false,
  gap = 3,
  className = "",
  label,
}: {
  zones: Zone[];
  active?: boolean;
  highlightedZone?: string | null;
  hoverable?: boolean;
  gap?: number;
  className?: string;
  label?: string;
}) {
  const half = gap / 2;
  return (
    <div
      className={`relative ${hoverable ? "glyph-hover" : ""} ${className}`}
      role={label ? "img" : undefined}
      aria-label={label}
      aria-hidden={label ? undefined : true}
    >
      {zones.map((zone) => {
        const f = toFrame(zone.unit, 100, 100);
        const state: ZoneState =
          zone.id === highlightedZone ? "highlighted" : active ? "considered" : "idle";
        return (
          <div
            key={zone.id}
            className="zone absolute"
            data-state={state}
            style={{
              left: `calc(${f.x}% + ${half}px)`,
              top: `calc(${f.y}% + ${half}px)`,
              width: `calc(${f.w}% - ${gap}px)`,
              height: `calc(${f.h}% - ${gap}px)`,
            }}
          />
        );
      })}
    </div>
  );
}
