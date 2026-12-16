# App Store metadata for Slab 1.0

Paste these into App Store Connect. Limits checked December 16, 2026 against [Platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information) and [App information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information). Counts below were measured, not estimated.

None of this text mentions Windows or Windows 11. See [APP_STORE.md: Mentioning other platforms](../APP_STORE.md#mentioning-other-platforms-2310-237-41) for why. Keep it that way in future edits.

---

## Name (max 30 characters)

```
Slab
```

App names are unique on the store. If App Store Connect says "Slab" is taken, use one of these, in order:

1. `Slab: Snap Layouts` (18)
2. `Slab Window Snap` (16)
3. `Slab – Window Snapping` (22 characters, 24 bytes; uses an en dash)

The name in App Store Connect can differ from `CFBundleDisplayName`, but keep them close so the menu bar app and the store listing look like the same product. Words in the name are indexed for search, so don't repeat them in keywords.

## Subtitle (max 30 characters)

```
Snap layouts for your windows
```

29 characters. Alternative: `Drag, snap and tile windows` (27).

## Promotional text (max 170 characters)

Can be changed at any time without a new review.

```
Drag a window to an edge, pick a layout, and Slab fills the rest of your screen. Snap Assist, a Layout Picker and custom layouts, all from the menu bar.
```

152 characters.

## Description (max 4,000 characters, plain text)

```
Slab brings snap layouts to your Mac. Drag a window to the edge of the screen, choose where it goes, and fill the rest of the screen with your other windows in a couple of clicks.

DRAG TO SNAP
Drag a window by its title bar to a screen edge or corner. A preview shows exactly where it will land.
• Left or right edge: half the screen
• Corners: a quarter
• Top edge: fill the screen
The bottom edge is ignored on purpose, so you don't snap by brushing the Dock.

LAYOUT FLYOUT
While you drag near an edge, a chooser slides out with six layouts: halves, top and bottom, a 2×2 grid, three columns, main and sidebar, and full screen. Drop the window on any zone.

SNAP ASSIST
After you snap a window, Slab offers your other open windows for the empty zones. Click one to place it.

LAYOUT PICKER
Press Control-Option-L to choose from 12 built-in layouts or your own, then assign windows to each zone.

CUSTOM LAYOUTS
Build your own layouts in a visual editor. Drag and resize zones, or type exact positions and sizes as percentages.

SNAP GROUPS AND UNSNAP
Windows you snap together form a group, and you can bring the whole group back at once. Unsnap returns a window to its size and position from before you snapped it.

KEYBOARD SHORTCUTS
Snap the front window to halves, quarters, thirds, the center or the full screen from the keyboard, and move it to another display. Every shortcut can be changed in Settings.

WORKS WITH YOUR SETUP
• Multiple displays: edges shared between screens don't trigger snaps
• Adjustable gaps between windows and hot-zone size
• Launch at login, only if you turn it on
• Import and export your settings as a file

PRIVATE BY DESIGN
Slab runs entirely on your Mac. No account, no network connection, no analytics. Nothing you do leaves your computer.

ABOUT ACCESSIBILITY ACCESS
To move and resize other apps' windows, macOS requires you to allow Slab in System Settings > Privacy & Security > Accessibility. Slab walks you through it on first launch and uses the access only to arrange windows.

Slab lives in the menu bar and stays out of your Dock. Requires macOS 13 Ventura or later.
```

About 2,100 characters. Before pasting, check every feature claim against the App Store build. If a feature is compiled out or behaves differently under the sandbox, remove it here (2.3.1 requires accurate metadata).

The "About Accessibility access" paragraph assumes the sandboxed build can get Accessibility permission. If the App Store build uses a different mechanism, rewrite it (see [APP_STORE.md: Read this first](../APP_STORE.md#read-this-first-the-sandbox-and-accessibility)).

## Keywords (max 100 bytes, comma-separated)

```
window manager,tiling,resize,split screen,grid,halves,quarters,thirds,arrange,organize,multitask
```

96 bytes. Notes:

- The limit is in **bytes**, so avoid symbols like × or – here.
- No spaces after commas; they count.
- "Slab", "snap", "layouts" and "windows" are already in the name and subtitle, which are indexed. Repeating them wastes bytes.
- No competitor names, no "Windows 11", no "Rectangle" or "Magnet" (2.3.7, 4.1).
- Each keyword must be longer than two characters.

## What's New (version 1.0)

App Store Connect doesn't show this field for the first version. Use this for the first update's template, or the GitHub release notes:

```
First release.
• Drag to snap, with a live preview
• Layout flyout with six layouts
• Snap Assist to fill the rest of the screen
• Layout Picker with 12 built-in layouts and your own
• Custom layout editor
• Keyboard shortcuts for halves, quarters, thirds and more
```

## Category

- **Primary:** Productivity. This must match `LSApplicationCategoryType = public.app-category.productivity` in the Info.plist; for Mac apps the App Store Connect category should match Xcode's.
- **Secondary:** Utilities.

## Copyright

```
2026 Anthony Chan
```

App Store Connect adds the © symbol. Use the seller name from your developer account (your legal name for an individual membership). This matches `NSHumanReadableCopyright` in `project.yml`.

## URLs

| Field | Value | Required |
|---|---|---|
| Privacy Policy URL | `https://anthonyych4n.github.io/slab/privacy/` | Yes (App Information) |
| Support URL | `https://anthonyych4n.github.io/slab/support/` | Yes. Must lead to real contact info |
| Marketing URL | `https://anthonyych4n.github.io/slab/` | No |

Verify these URLs before submitting and update them if you switch to a custom domain. The support page currently directs visitors to public GitHub Issues. Add a private contact option before inviting users to send sensitive reports.

Guideline 5.1.1(i) also requires the privacy policy link inside the app.

## Age rating

App Information ▸ Age Rating ▸ Edit. Apple revised the questionnaire in 2025 (new 13+, 16+ and 18+ tiers) and required answers by January 31, 2026 to submit updates ([Age rating updates](https://developer.apple.com/support/upcoming-requirements/requirement-20260131a), [Apple news](https://developer.apple.com/news/?id=ks775ehf)). A further set of questions about social features was reportedly added in 2026 ([Mac Observer](https://www.macobserver.com/news/app-store-age-rating-age-assurance-compliance-calendar/); not confirmed on an Apple page).

The question wording below is approximate. The exact list wasn't readable from Apple's pages for this guide. The rule is simple: Slab has none of this content or capability, so answer **None** or **No** to everything.

| Topic | Answer |
|---|---|
| Parental controls / age assurance built in | No |
| Unrestricted web access | No |
| User-generated content | No |
| Messaging, chat or social features | No |
| Advertising | No |
| Medical or treatment information | None |
| Health or wellness topics | None |
| Violence (cartoon, realistic, graphic), violent themes | None |
| Profanity or crude humor | None |
| Horror or fear themes | None |
| Mature or suggestive themes | None |
| Sexual content or nudity | None |
| Alcohol, tobacco or drug use or references | None |
| Simulated gambling | None |
| Gambling, contests | No |
| Loot boxes or paid random items | No |

Expected rating: **4+**.

## App Review Information

- Sign-in required: **No**
- Notes: paste [review-notes.md](review-notes.md)
- Contact: your name, phone and email (seen only by App Review)
