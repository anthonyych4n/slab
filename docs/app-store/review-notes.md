# App Review notes

Paste the block below into App Store Connect ▸ your version ▸ **App Review Information** ▸ **Notes**. Set **Sign-in required** to No.

Before pasting:

1. Replace `<DEMO VIDEO URL>` with an unlisted link to a 1–2 minute screen recording (YouTube unlisted, Vimeo, or a file on your website). Show: first launch, granting Accessibility, a drag to the left edge, the flyout, ⌃⌥← and ⌃⌥→, the Layout Picker, and Snap Assist.
2. Check every step against the **App Store** build (`Slab App Store` scheme, `AppStore` config), not the direct-download build. If something is compiled out or behaves differently in the sandbox, change the notes.
3. Keep the wording factual. Guideline 2.1 asks for detailed explanations of non-obvious features in the notes ([Guidelines: Before You Submit](https://developer.apple.com/app-store/review/guidelines/#before-you-submit)).

The Accessibility steps assume the sandboxed build can get Accessibility permission. That's unconfirmed and may not be possible; see [APP_STORE.md: Read this first](../APP_STORE.md#read-this-first-the-sandbox-and-accessibility). If the App Store build uses another mechanism, rewrite the "Why Accessibility" and "Setup" parts.

---

```
WHAT SLAB DOES
Slab is a menu bar window manager. It snaps the windows of other apps into layouts: halves, quarters, thirds, grids and custom layouts. You drag a window to a screen edge, or use a keyboard shortcut, or pick a layout from the Layout Picker.

Slab has no Dock icon (LSUIElement). Look for the Slab icon (a split rectangle) in the menu bar.

NO ACCOUNT, NO NETWORK
There is no login, no account, no in-app purchase and no network use. All settings stay on the Mac in UserDefaults. No demo account is needed.

WHY ACCESSIBILITY IS NEEDED
Moving and resizing another app's windows is only possible through the macOS Accessibility API (AXUIElement). Slab uses it only to read the position and size of windows and to set them when the user snaps a window. It does not read window contents, keystrokes or text. The first-run window explains this and links to System Settings. Without the permission, Slab shows a message asking for it and does nothing else.

SETUP (about 30 seconds)
1. Launch Slab. The "Welcome to Slab" window opens.
2. Click "Grant Access" (or "Open Settings"). System Settings opens at Privacy & Security > Accessibility.
3. Turn on the switch next to Slab. Enter the Mac's password if asked.
4. Return to the Welcome window. It changes to "You're all set". Click "Start Snapping".
If the Welcome window was closed: click the Slab menu bar icon. The popover shows the permission status and a button to open the right Settings page.

HOW TO TEST
Open two or three windows from any apps (for example Safari, Notes and Finder).

1. Drag to snap: drag a window by its title bar to the LEFT edge of the screen. A translucent preview shows the left half. Release: the window fills the left half.
2. Layout flyout: drag another window to the TOP edge and pause. A panel of six layouts slides out. Drop the window on any zone of any layout.
3. Snap Assist: after a snap, Slab offers your other open windows for the empty zones. Click one to place it.
4. Keyboard: click a window, then press Control-Option-Left Arrow (left half) and Control-Option-Right Arrow (right half). Control-Option-Return fills the screen. Control-Option-Z restores the window's previous size and position.
5. Layout Picker: press Control-Option-L (or menu bar icon > Layout Picker). Choose a layout, then click a window for each zone.
6. Settings: menu bar icon > Settings. Change shortcuts, gaps, the hot-zone size, and create a custom layout in the layout editor. Import/Export uses the standard open and save panels.
7. Launch at Login is OFF by default. It turns on only when the user enables it in Settings (SMAppService).

DEMO VIDEO
A screen recording of the full flow, including granting Accessibility:
<DEMO VIDEO URL>

PRIVACY
Slab collects no data. Privacy policy: https://<your-domain>/privacy
Support: https://<your-domain>/support
```

---

## If App Review asks a follow-up

Reply on the app's **App Review** page in App Store Connect ([Reply to App Review messages](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/reply-to-app-review-messages)). Attach a fresh screen recording if the question is "we couldn't get it to work". Typical questions and short answers:

- **"Why does the app need Accessibility?"** Point to the "Why Accessibility is needed" section above. Moving other apps' windows has no other public API.
- **"The app didn't do anything."** Usually Accessibility wasn't granted, or the reviewer tried a full-screen (native) window, which can't be snapped. Say so, and attach the video.
- **"The app launches at login without consent."** It doesn't. Launch at Login is off until the user turns it on in Settings (Guideline 2.4.5(iii)).
