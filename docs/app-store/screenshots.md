# Screenshots for the Mac App Store

## Requirements

Checked December 16, 2026 against [Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications) and [Upload app previews and screenshots](https://developer.apple.com/help/app-store-connect/manage-app-information/upload-app-previews-and-screenshots).

- **Required** for Mac apps.
- **Aspect ratio 16:10**, at exactly one of: **1280×800**, **1440×900**, **2560×1600**, **2880×1800** pixels.
- **1 to 10** screenshots.
- **PNG or JPEG.** No alpha channel or transparency.
- One set covers all Macs; there are no per-model sizes.

Use **2880×1800**. It's the largest and looks sharp on Retina screens.

### App preview video (optional)

Up to 3 per language; 1920×1080, landscape; 15–30 seconds; `.mov`, `.m4v` or `.mp4` (H.264) or ProRes 422 HQ; up to 500 MB ([App preview specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/app-preview-specifications)). A preview isn't required. For Slab, a short clip of a drag-to-snap and Snap Assist would sell the app better than stills, so consider it for a later version.

## Shot list

Order matters: the first two or three show up in search results. Each shot gets a short caption, either added in an image editor as a band above the screenshot or left out. Captions must not mention Windows (see [APP_STORE.md](../APP_STORE.md#mentioning-other-platforms-2310-237-41)).

| # | Shot | What's on screen | Caption idea |
|---|---|---|---|
| 1 | Snap flyout | A window mid-drag at the top edge, the six-layout flyout open, one zone highlighted, a tidy desktop behind | Drag to an edge. Pick a layout. |
| 2 | Snap Assist | One window snapped left; Snap Assist offering two other windows for the right zones | Fill the rest of the screen in one click |
| 3 | Layout Picker | The Layout Picker (⌃⌥L) with built-in and custom layouts visible | Twelve layouts, or make your own |
| 4 | Finished layout | Three real-looking windows (e.g. Safari, Notes, Calendar) tiled in Main + 2, with gaps on | Every window in its place |
| 5 | Custom layout editor | Settings ▸ the layout editor with draggable zones and the X/Y/W/H fields | Design your own layouts |
| 6 | Settings: shortcuts | The shortcuts pane with the default ⌃⌥ shortcuts | Snap from the keyboard |
| 7 | Menu bar popover | The menu bar popover open, with the snap-by-dragging toggle and Layout Picker row | Lives in your menu bar |

Five to seven shots is plenty. If you only make three, use 1, 2 and 3.

## Set up the Mac

1. **Display resolution.** For a 2880×1800 capture with no resizing, set the display to "looks like 1440×900" on a Retina display: System Settings ▸ Displays ▸ pick the 1440×900 option (on some MacBooks you need **Advanced…** ▸ *Show resolutions as list*). Screenshots on Retina come out at 2× the point size, so 1440×900 points become 2880×1800 pixels.
   - Many recent MacBooks (e.g. 13-inch Air at 1470×956) aren't 16:10. If 1440×900 isn't offered, capture at any size and crop/resize afterward (below).
2. **Tidy desktop.**
   - Use a plain, light wallpaper (System Settings ▸ Wallpaper). Avoid photos with faces or brands.
   - Hide desktop icons: `defaults write com.apple.finder CreateDesktop false; killall Finder` (undo with `true`).
   - Remove other menu bar extras (hold ⌘ and drag them out, or quit those apps), so Slab's icon stands out.
   - Turn on Do Not Disturb so no notifications appear.
   - Set the clock to something neutral, or hide it: System Settings ▸ Control Center ▸ Clock Options.
   - Use Light mode for the main set. Dark mode shots can come later.
3. **Content in the windows.** Use your own sample content: a Notes note, a Calendar week, a Safari page of your own website. Don't show other companies' content or logos prominently (4.1, 2.3.7). No personal data: no real emails, names or files.
4. **Slab settings.** Turn on a small window gap so tiled windows read as separate. Use the default shortcuts so screenshot 6 matches the app.

## Capture

Press **⌘⇧5** to open the Screenshot toolbar.

- **Whole screen** (recommended): choose *Capture Entire Screen*. This avoids transparent window shadows, which App Store Connect rejects.
- **Drag shots (1, 2):** the flyout only shows while you hold the mouse. In the ⌘⇧5 toolbar ▸ **Options** ▸ **Timer** ▸ 5 or 10 seconds. Click Capture, then start dragging a window to the top edge and hold it until the shot is taken.
- **Popover (7):** open the popover, then use the timer the same way. The popover closes if you click elsewhere.
- **Options** ▸ uncheck *Show Mouse Pointer* for static shots. Keep the pointer for drag shots; it shows what's happening.
- Save to a folder like `~/Desktop/slab-shots`.

Avoid single-window captures (⌘⇧4, then Space). They add a transparent shadow, and the alpha channel will be rejected.

## Fix size and transparency

Check a file:

```bash
sips -g pixelWidth -g pixelHeight -g hasAlpha shot.png
```

Resize a 16:10 capture to 2880×1800 and drop the alpha channel by converting to JPEG:

```bash
mkdir -p out
for f in *.png; do
  sips -z 1800 2880 "$f" --out "out/${f%.png}.png" >/dev/null
  sips -s format jpeg -s formatOptions 92 "out/${f%.png}.png" --out "out/${f%.png}.jpg" >/dev/null
done
sips -g pixelWidth -g pixelHeight out/*.jpg
```

If the capture isn't 16:10 (e.g. 2940×1912), crop first: `sips -c <height> <width>` crops around the center. For 2940 wide, 16:10 height is 1837.5, so crop to `sips -c 1837 2940` and then resize to 2880×1800. Or crop in Preview: Tools ▸ Adjust Size, then Tools ▸ Crop. Check that no menu bar content is cut off.

## Upload

App Store Connect ▸ your app ▸ the version ▸ **Previews and Screenshots** ▸ macOS ▸ drag files in. Drag to reorder. Screenshots are tied to the version but carry over to later versions until you change them.

Rule from [Guideline 2.3.3](https://developer.apple.com/app-store/review/guidelines/#2.3.3): screenshots must show the app in use, not only title art or a login screen. Every shot above shows real UI.
