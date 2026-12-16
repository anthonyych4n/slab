/**
 * Slab's built-in layouts, copied from `Layouts/BuiltInLayouts.swift`.
 *
 * `unit` values are fractions of the screen in the Mac app's Y-up space
 * (y = 0 is the bottom edge). Use `toFrame` to get a top-left (CSS) rect.
 */
export type Unit = { x: number; y: number; w: number; h: number };
export type Zone = { id: string; label: string; unit: Unit };
export type Layout = { id: string; name: string; zones: Zone[] };
/** A rect in CSS space (top-left origin), in whatever unit the caller uses. */
export type Rect = { x: number; y: number; w: number; h: number };

const T = 1 / 3;
const TT = 2 / 3;

const z = (id: string, label: string, x: number, y: number, w: number, h: number): Zone => ({
  id,
  label,
  unit: { x, y, w, h },
});

export const LAYOUTS = {
  leftRight: {
    id: "leftRight",
    name: "Left | Right",
    zones: [z("left", "Left", 0, 0, 0.5, 1), z("right", "Right", 0.5, 0, 0.5, 1)],
  },
  leftThird: {
    id: "leftThird",
    name: "⅓ | ⅔",
    zones: [z("left", "Left", 0, 0, T, 1), z("right", "Right", T, 0, TT, 1)],
  },
  rightThird: {
    id: "rightThird",
    name: "⅔ | ⅓",
    zones: [z("left", "Left", 0, 0, TT, 1), z("right", "Right", TT, 0, T, 1)],
  },
  leftThirty: {
    id: "leftThirty",
    name: "30 | 70",
    zones: [z("left", "Left", 0, 0, 0.3, 1), z("right", "Right", 0.3, 0, 0.7, 1)],
  },
  rightThirty: {
    id: "rightThirty",
    name: "70 | 30",
    zones: [z("left", "Left", 0, 0, 0.7, 1), z("right", "Right", 0.7, 0, 0.3, 1)],
  },
  topBottom: {
    id: "topBottom",
    name: "Top | Bottom",
    zones: [z("top", "Top", 0, 0.5, 1, 0.5), z("bottom", "Bottom", 0, 0, 1, 0.5)],
  },
  threeCol: {
    id: "threeCol",
    name: "Three Columns",
    zones: [
      z("left", "Left", 0, 0, T, 1),
      z("center", "Center", T, 0, T, 1),
      z("right", "Right", TT, 0, T, 1),
    ],
  },
  mainLeftTwoRight: {
    id: "mainLeftTwoRight",
    name: "Main + 2",
    zones: [
      z("main", "Main", 0, 0, TT, 1),
      z("topRight", "Top Right", TT, 0.5, T, 0.5),
      z("bottomRight", "Bottom Right", TT, 0, T, 0.5),
    ],
  },
  twoLeftMainRight: {
    id: "twoLeftMainRight",
    name: "2 + Main",
    zones: [
      z("topLeft", "Top Left", 0, 0.5, T, 0.5),
      z("bottomLeft", "Bottom Left", 0, 0, T, 0.5),
      z("main", "Main", T, 0, TT, 1),
    ],
  },
  quad: {
    id: "quad",
    name: "2 × 2 Grid",
    zones: [
      z("topLeft", "Top Left", 0, 0.5, 0.5, 0.5),
      z("topRight", "Top Right", 0.5, 0.5, 0.5, 0.5),
      z("bottomLeft", "Bottom Left", 0, 0, 0.5, 0.5),
      z("bottomRight", "Bottom Right", 0.5, 0, 0.5, 0.5),
    ],
  },
  mainSidebar: {
    id: "mainSidebar",
    name: "Main + Sidebar",
    zones: [z("main", "Main", 0, 0, TT, 1), z("sidebar", "Sidebar", TT, 0, T, 1)],
  },
  fullscreen: {
    id: "fullscreen",
    name: "Full Screen",
    zones: [z("full", "Full", 0, 0, 1, 1)],
  },
} satisfies Record<string, Layout>;

/** All 12 built-in layouts, in the Layout Picker's order. */
export const BUILT_IN_LAYOUTS: Layout[] = [
  LAYOUTS.leftRight,
  LAYOUTS.leftThird,
  LAYOUTS.rightThird,
  LAYOUTS.threeCol,
  LAYOUTS.mainSidebar,
  LAYOUTS.quad,
  LAYOUTS.mainLeftTwoRight,
  LAYOUTS.twoLeftMainRight,
  LAYOUTS.topBottom,
  LAYOUTS.leftThirty,
  LAYOUTS.rightThirty,
  LAYOUTS.fullscreen,
];

/** The six layouts in the drag-to-edge flyout. */
export const FLYOUT_LAYOUTS: Layout[] = [
  LAYOUTS.leftRight,
  LAYOUTS.topBottom,
  LAYOUTS.quad,
  LAYOUTS.threeCol,
  LAYOUTS.mainSidebar,
  LAYOUTS.fullscreen,
];

/** A zone's rect in a top-left space of the given size (Y-up → Y-down). */
export function toFrame(unit: Unit, width = 1, height = 1): Rect {
  return {
    x: unit.x * width,
    y: (1 - unit.y - unit.h) * height,
    w: unit.w * width,
    h: unit.h * height,
  };
}
