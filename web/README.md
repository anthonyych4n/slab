# Slab website

The showcase and download page for Slab: a single landing page with an animated hero, an interactive snap demo, the layouts gallery, shortcuts, download and FAQ. Static, no backend.

Built with Next.js (App Router), TypeScript, Tailwind CSS v4 and [Motion](https://motion.dev).

## Develop

Requires Node 20.9 or later (Node 22 recommended).

```bash
cd web
npm install
npm run dev        # http://localhost:3000
```

## Build and lint

```bash
npm run build      # production build; every route is prerendered as static
npm run lint
npm start          # serve the production build locally
```

## Deploy to Vercel

1. Import the `slab` repository in Vercel.
2. Set **Root Directory** to `web`. Vercel detects Next.js; keep the default build command (`next build`) and output settings.
3. Optional: set `NEXT_PUBLIC_SITE_URL` (for example `https://slab.example.com`) so Open Graph and Twitter image URLs use your domain. Without it, the Vercel production URL is used.

There are no other environment variables, serverless functions or databases.

## Change the download link

All outbound links live in [`src/lib/site.ts`](src/lib/site.ts):

- `DOWNLOAD_URL`: every "Download" button. It points at `https://github.com/anthonyych4n/slab/releases/latest` for now, because the repo has no release yet. Once a release ships a `Slab.dmg` asset, switch it to `https://github.com/anthonyych4n/slab/releases/latest/download/Slab.dmg` (the comment above the constant has the exact line).
- `GITHUB_URL`, `MIN_MACOS`, and the page title and description.

## Where things are

```
src/app/
  layout.tsx             Metadata, viewport, fonts (system stack)
  page.tsx               Section order
  globals.css            Design tokens (light + dark), glass, keycaps, glyph zone states
  icon.svg               Favicon (the brand mark)
  opengraph-image.tsx    Generated 1200×630 social image (next/og)
src/lib/
  layouts.ts             The 12 built-in layouts, copied from Layouts/BuiltInLayouts.swift
  site.ts                Links and copy constants
src/components/
  HeroDesktop.tsx        The looping snap animation in the hero
  demo/SnapDemo.tsx      The interactive "Try it" desktop (lazy-loaded via DemoLoader)
  LayoutGlyph.tsx        A layout drawn in miniature, same rules as the app's LayoutGlyph
  SlabMark.tsx           Brand mark, proportions from Design/SlabMark.swift
  ...                    One file per page section
```

### Keeping it in step with the Mac app

- **Layouts.** `src/lib/layouts.ts` mirrors `Layouts/BuiltInLayouts.swift` (unit rects are Y-up, as in the app; `toFrame` converts to CSS space). Update both together.
- **Flyout geometry.** `FLY` in `SnapDemo.tsx` uses the numbers from `FlyoutGeometry` in `Overlay/SnapFlyoutWindow.swift` (3 columns, 120×80 cards, 6 px card padding and spacing, 10 px inset, 36 px header), scaled down on small screens.
- **Design tokens.** Radii (zone 4, card 10, panel 20), the accent and glass treatment follow `Design/Theme.swift`.

## Motion and accessibility notes

- Interactive state changes use Motion springs with `bounce: 0`; hover transitions are 150 ms or less; only one-time section reveals are staggered.
- `prefers-reduced-motion`: the hero shows a still, tiled desktop; the demo keeps all behaviour but snaps instantly and fades its panels; reveals become plain fades.
- The demo's windows are focusable. With a window focused, ⌃⌥ + arrow keys snap it to halves, ⌃⌥↩ fills the screen and ⌃⌥Z unsnaps; results are announced through a live region. Snap Assist moves focus to its first choice and closes on Esc.
- White text on the accent uses `#0071e3` and accent-coloured text uses a deeper or lighter blue per mode, so both pass WCAG AA. Zones, borders and glows use system blue (`#007AFF` / `#0A84FF`).
