# Slab website

Slab’s website includes an animated desktop, an interactive snap demo, a layouts gallery, shortcuts, downloads, an FAQ, and the `/privacy` and `/support` pages. The static build uses no cookies. The private Vercel preview uses one sign-in cookie. Neither build adds analytics.

Built with Next.js (App Router), TypeScript, Tailwind CSS v4 and [Motion](https://motion.dev).

## Develop

Use Node 22 and Python 3 for the static preview server.

```bash
cd web
npm ci
npm run dev
```

Open [localhost on port 3000](http://localhost:3000). The development server uses the root path.

## Build and test

```bash
npm run lint
npm run typecheck
npx playwright install chromium --only-shell
export NEXT_PUBLIC_SITE_URL=https://anthonyych4n.github.io/slab
npm run build
npm test
npm start
```

Keep the same `NEXT_PUBLIC_SITE_URL` for build, tests and preview. Open [the preview](http://127.0.0.1:3000/slab/) with the path above, or omit the variable for a root deployment. Playwright starts a separate server on port 4173. Tests exercise the exported pages, title-bar drags, Snap Assist, keyboard shortcuts and the install links at desktop and phone sizes.

## Private preview

Use a dedicated Next.js project on Vercel. From this directory, link the project with `vercel link`. Add `SLAB_PREVIEW_PASSWORD` as a sensitive environment variable for Production and Preview in the Vercel dashboard. Run `vercel deploy --prod` to refresh the stable preview URL. This project uses direct deployments, so pushing to GitHub alone does not update it.

The [Vercel build](vercel.json) installs [Proxy](preview/proxy.ts) before compiling. It checks every request, including scripts, images, and metadata. A missing password leaves the site locked. A successful sign-in sets a signed, secure, HTTP-only cookie valid for 24 hours. Rotate the password in Vercel and redeploy to invalidate existing tickets on the new deployment. Keep the password out of source control and `NEXT_PUBLIC_*` variables.

Before sharing, use a private browser window to check that the home page and `/support/` require a password. Sign in, choose **Try the demo**, and drag a window to the edge. Local development and the static export are open, so keep them off public hosts while the preview is private.

## Public launch

[Website](../.github/workflows/website.yml) checks pull requests and pushes to `main`. To publish the tested `out/` directory, select GitHub Actions as the Pages source, set the repository Actions variable `PUBLISH_PUBLIC_SITE` to `true`, then run Website on `main`. This makes [the site](https://anthonyych4n.github.io/slab/) public without a password. Future pushes to `main` refresh it. Clearing the variable stops future publishes. Unpublish an existing site separately in Pages settings.

The workflow sets `NEXT_PUBLIC_HAS_DMG=true` only when the latest stable GitHub release contains a nonempty `Slab.dmg`. Until then, the primary action links to the source build instructions. The release workflow requests a site rebuild after publishing. To test the download state locally, export that flag before building and testing. Set `APP_STORE_URL` in [site.ts](src/lib/site.ts) only if a store listing goes live.

When adding a custom domain, [configure it in Pages](https://docs.github.com/en/pages/configuring-a-custom-domain-for-your-github-pages-site/managing-a-custom-domain-for-your-github-pages-site), set the Actions variable `SITE_URL` to its HTTPS origin, and run Website on `main`. Next derives the path prefix from that URL. Update the app’s About links and store metadata if the old links stop redirecting.

## Where things are

```
src/app/
  layout.tsx             Metadata, viewport, fonts (system stack)
  page.tsx               Section order
  privacy/page.tsx       Privacy policy (App Store requires a URL)
  support/page.tsx       Support: help, requirements, troubleshooting, uninstall
  robots.ts, sitemap.ts  /robots.txt and /sitemap.xml
  globals.css            Design tokens (light + dark), glass, keycaps, glyph zone states
  icon.svg               Favicon (the brand mark)
  social.png/route.ts   Generated 1200×630 social image (next/og)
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

The static host controls HTTP response headers.

## Motion and accessibility notes

- Interactive state changes use Motion springs with `bounce: 0`; hover transitions are 150 ms or less; only one-time section reveals are staggered.
- `prefers-reduced-motion`: the hero shows a still, tiled desktop; the demo keeps all behaviour but snaps instantly and fades its panels; reveals become plain fades.
- The demo's windows are focusable. With a window focused, ⌃⌥ + arrow keys snap it to halves, ⌃⌥↩ fills the screen and ⌃⌥Z unsnaps; results are announced through a live region. Snap Assist moves focus to its first choice and closes on Esc.
- White text on the accent uses `#0071e3` and accent-coloured text uses a deeper or lighter blue per mode, so both pass WCAG AA. Zones, borders and glows use system blue (`#007AFF` / `#0A84FF`).
