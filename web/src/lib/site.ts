export const GITHUB_URL = "https://github.com/anthonyych4n/slab";
export const RELEASES_URL = `${GITHUB_URL}/releases`;

// The Pages workflow checks for an actual asset on the latest public release.
export const HAS_DMG = process.env.NEXT_PUBLIC_HAS_DMG === "true";
export const DOWNLOAD_URL = HAS_DMG ? `${RELEASES_URL}/latest/download/Slab.dmg` : "/#download";
export const APP_STORE_URL = "";
export const ISSUES_URL = `${GITHUB_URL}/issues`;
export const BUNDLE_ID = "com.anthonychan.slab";
export const MIN_MACOS = "macOS 13 Ventura or later";
export const SITE_TITLE = "Slab · Snap layouts for macOS";
export const SITE_DESCRIPTION =
  "Drag a window to an edge, drop it on a layout, and fill the rest of your Mac screen in two clicks.";

export const SITE_URL = (process.env.NEXT_PUBLIC_SITE_URL || "http://localhost:3000").replace(/\/$/, "");
