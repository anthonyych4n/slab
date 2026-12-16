/**
 * Site-wide links. Change them here and every button on the page follows.
 */
export const GITHUB_URL = "https://github.com/anthonyych4n/slab";

/**
 * Where "Download for macOS" goes.
 *
 * The repo has no GitHub Release yet, so this points at the releases page
 * (GitHub shows the latest release there, or an empty list until one exists).
 * Once a release ships a `Slab.dmg` asset, switch to the direct download:
 *
 *   export const DOWNLOAD_URL =
 *     "https://github.com/anthonyych4n/slab/releases/latest/download/Slab.dmg";
 */
export const DOWNLOAD_URL = "https://github.com/anthonyych4n/slab/releases/latest";

/**
 * Mac App Store listing. Leave empty until the app is live; while empty, no
 * "Mac App Store" button is shown anywhere.
 */
export const APP_STORE_URL = "";

export const ISSUES_URL = `${GITHUB_URL}/issues`;
export const BUNDLE_ID = "com.anthonychan.slab";

export const MIN_MACOS = "macOS 13 Ventura or later";

export const SITE_TITLE = "Slab: snap layouts for macOS";
export const SITE_DESCRIPTION =
  "Windows 11-style snap layouts for macOS. Drag a window to an edge, drop it on a layout, and fill the rest of your screen from the menu bar.";

/** Canonical origin for metadata, robots and the sitemap. */
export const SITE_URL = (
  process.env.NEXT_PUBLIC_SITE_URL ??
  (process.env.VERCEL_PROJECT_PRODUCTION_URL ? `https://${process.env.VERCEL_PROJECT_PRODUCTION_URL}` : "http://localhost:3000")
).replace(/\/$/, "");
