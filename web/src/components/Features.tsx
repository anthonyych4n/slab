import type { ReactNode } from "react";
import { LAYOUTS, type Zone } from "@/lib/layouts";
import { DisplaysIcon } from "./icons";
import { Keys } from "./Keys";
import { LayoutGlyph } from "./LayoutGlyph";
import { Reveal } from "./Reveal";
import { SectionHeading } from "./SectionHeading";

const CUSTOM_ZONES: Zone[] = [
  { id: "a", label: "A", unit: { x: 0, y: 0, w: 0.58, h: 1 } },
  { id: "b", label: "B", unit: { x: 0.58, y: 0.38, w: 0.42, h: 0.62 } },
  { id: "c", label: "C", unit: { x: 0.58, y: 0, w: 0.42, h: 0.38 } },
];

const glyph = "h-[52px] w-[84px]";

const FEATURES: { title: string; body: string; visual: ReactNode }[] = [
  {
    title: "Drag to snap",
    body: "Drag a window to an edge or corner. A frosted preview shows exactly where it will land: halves, quarters, or full screen.",
    visual: <LayoutGlyph zones={LAYOUTS.leftRight.zones} active highlightedZone="left" className={glyph} />,
  },
  {
    title: "Layout flyout",
    body: "Hold a window at the left, right, or top edge and six layouts slide out. Drop it on any zone.",
    visual: (
      <div className="flex gap-1.5">
        {[LAYOUTS.quad, LAYOUTS.threeCol, LAYOUTS.mainSidebar].map((l) => (
          <span key={l.id} className="rounded-[7px] bg-fill p-[3px]">
            <LayoutGlyph zones={l.zones} gap={2} className="h-[30px] w-[44px]" />
          </span>
        ))}
      </div>
    ),
  },
  {
    title: "Snap Assist",
    body: "After a snap, Slab offers your other windows for the zones that are left, so a full layout takes two clicks.",
    visual: <LayoutGlyph zones={LAYOUTS.mainLeftTwoRight.zones} active highlightedZone="main" className={glyph} />,
  },
  {
    title: "Layout Picker",
    body: "Open all 12 built-in layouts, plus yours, and assign windows to each zone from the keyboard.",
    visual: <Keys keys={["⌃", "⌥", "L"]} label="Control Option L" />,
  },
  {
    title: "Custom layouts",
    body: "Design your own in a visual editor with draggable, resizable zones and exact X, Y, W and H percentages.",
    visual: <LayoutGlyph zones={CUSTOM_ZONES} hoverable className={glyph} />,
  },
  {
    title: "Snap groups",
    body: "Windows snapped within a few seconds of each other form a group. Bring the whole set back with one shortcut.",
    visual: <Keys keys={["⌃", "⌥", "G"]} label="Control Option G" />,
  },
  {
    title: "Unsnap",
    body: "Put a window back to the size and position it had before you snapped it.",
    visual: <Keys keys={["⌃", "⌥", "Z"]} label="Control Option Z" />,
  },
  {
    title: "Multi-monitor aware",
    body: "Edges shared with another display don't trigger snaps, so moving windows between screens works as usual.",
    visual: <DisplaysIcon className="h-9 w-14 text-muted" />,
  },
  {
    title: "Rebindable shortcuts",
    body: "Every shortcut can be changed in Preferences, and Reset to Defaults puts them back.",
    visual: (
      <span className="inline-flex h-8 items-center gap-2 rounded-[8px] bg-raised px-2.5 text-[12px] font-medium text-muted shadow-card">
        <span className="size-1.5 rounded-full bg-accent" aria-hidden />
        Record shortcut
      </span>
    ),
  },
];

export function Features() {
  return (
    <section id="features" aria-labelledby="features-title" className="mx-auto max-w-6xl px-5 py-24 sm:py-32">
      <SectionHeading id="features-title" eyebrow="Features" title="Everything you liked about snapping on Windows.">
        Built natively for macOS with AppKit and SwiftUI. It sits in your menu bar and stays out of the way until you drag.
      </SectionHeading>
      <ul className="grid gap-4 sm:grid-cols-2 lg:grid-cols-3">
        {FEATURES.map((f, i) => (
          <li key={f.title}>
            <Reveal delay={(i % 3) * 0.08} className="h-full">
              <div className="flex h-full flex-col rounded-[20px] bg-raised p-6 shadow-card transition-shadow duration-150 ease-out hover:shadow-card-hover">
                <div className="mb-6 flex h-14 items-center">{f.visual}</div>
                <h3 className="text-[17px] font-semibold tracking-[-0.01em]">{f.title}</h3>
                <p className="mt-1.5 text-[15px] leading-relaxed text-muted">{f.body}</p>
              </div>
            </Reveal>
          </li>
        ))}
      </ul>
    </section>
  );
}
