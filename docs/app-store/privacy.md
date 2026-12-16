# App Privacy answers and privacy manifest

## App Privacy ("nutrition label")

App Store Connect ▸ your app ▸ **App Privacy** ▸ **Get Started**.

**Question:** Do you or your third-party partners collect data from this app?
**Answer:** **No, we do not collect data from this app.**

The product page then shows **Data Not Collected**.

### Why this is correct

Apple defines "collect" as "transmitting data off the device in a way that allows you and/or your third-party partners to access it for a period longer than what is necessary to service the transmitted request in real time" ([App privacy details](https://developer.apple.com/app-store/app-privacy-details/)). Data that stays on the device isn't collected in this sense.

What Slab touches, and why none of it counts:

| Data | Where it goes | Collected? |
|---|---|---|
| Window positions, sizes, owning app, window IDs (Accessibility API, `CGWindowListCopyWindowInfo`) | Memory only, to move windows | No. Never leaves the Mac |
| Mouse drag events (global monitor) | Memory only, to detect a drag to an edge | No |
| Settings: shortcuts, layouts, gaps, toggles | `UserDefaults` on the Mac | No |
| Exported settings file | A file the user picks with `NSSavePanel` | No. The user saves it locally |
| Login item state | macOS (`SMAppService`) | No |

The App Store build has:

- No network requests (no `URLSession`, no web views, no update checks).
- No analytics, crash-reporting or advertising SDKs. The only dependency is [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts), which stores shortcuts in `UserDefaults` and makes no network calls.
- No accounts and no sign-in.
- No tracking, so no App Tracking Transparency prompt (5.1.2(i)).

Apple's own crash reports and App Store analytics, shared by users who opt in, are handled by Apple and aren't something you declare.

### Keep it true

Revisit these answers **before** you submit any build that adds:

- **The AI-assistant (MCP) helper.** It's compiled out of the App Store build by `APP_STORE`. If it ever ships there, work out what it sends off the device (window titles, app names, layouts, prompts) and to whom (an AI provider counts as a third-party partner). Window titles can contain document names and other personal content. You'd likely need to declare data types such as "Other User Content" or "Product Interaction", update the privacy policy, add a consent step (5.1.1(ii), 5.1.2(i)), and possibly change the export-compliance answer if it uses networking. It would also need review against 2.4.5(iv) and 2.5.2 (no downloading or running code that changes the app's features).
- Any network call (update checks, a "what's new" feed, remote layouts).
- Crash reporting or analytics of any kind, including "anonymous" ones.
- Sign-in, sync or cloud backup.

Changing the label doesn't need a new build; you edit it in App Store Connect. But the label must match what the build being reviewed does.

## Privacy policy

A privacy policy URL is required (App Information ▸ Privacy Policy URL), and Guideline 5.1.1(i) also requires a link **inside the app**. The policy must say what's collected, how, how it's used, retention and deletion, and how to revoke consent ([5.1.1](https://developer.apple.com/app-store/review/guidelines/#5.1.1)).

For Slab, the `/privacy` page can be short. It should say:

- Slab doesn't collect, store off-device, sell or share any personal data.
- Slab uses macOS Accessibility only to read and change the position and size of windows, on the Mac. It doesn't read window contents or keystrokes.
- Settings are stored locally in macOS user defaults. Deleting the app (and `~/Library/Containers/com.anthonychan.slab` for the App Store build) removes them.
- There are no third-party analytics or advertising services.
- Questions: link to `/support`.
- Note that the website itself may have its own analytics (e.g. Vercel Analytics) if you add any, and say what it collects. This is about the website, not the app.
- The date of the last update.

The in-app link isn't in the project yet. Add a "Privacy Policy" item that opens `https://<your-domain>/privacy`, e.g. in Settings ▸ About or the menu bar popover.

## Privacy manifest (`PrivacyInfo.xcprivacy`)

The project adds `PrivacyInfo.xcprivacy` to the app bundle. That's the required file name for a bundled privacy manifest ([Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files)).

Expected contents:

| Key | Value | Why |
|---|---|---|
| `NSPrivacyTracking` | `false` | No tracking |
| `NSPrivacyTrackingDomains` | empty array | No tracking domains |
| `NSPrivacyCollectedDataTypes` | empty array | Nothing collected |
| `NSPrivacyAccessedAPITypes` | one entry: `NSPrivacyAccessedAPICategoryUserDefaults` with reason `CA92.1` | Slab reads and writes its own settings |

`CA92.1`: "Declare this reason to access user defaults to read and write information that is only accessible to the app itself" ([NSPrivacyAccessedAPITypeReasons](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitypereasons)). Slab uses only its own defaults domain, so this fits. Don't use App Group defaults or read other apps' defaults, or the reason changes.

Example:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>NSPrivacyTracking</key>
  <false/>
  <key>NSPrivacyTrackingDomains</key>
  <array/>
  <key>NSPrivacyCollectedDataTypes</key>
  <array/>
  <key>NSPrivacyAccessedAPITypes</key>
  <array>
    <dict>
      <key>NSPrivacyAccessedAPIType</key>
      <string>NSPrivacyAccessedAPICategoryUserDefaults</string>
      <key>NSPrivacyAccessedAPITypeReasons</key>
      <array>
        <string>CA92.1</string>
      </array>
    </dict>
  </array>
</dict>
</plist>
```

### Is it required on macOS?

Partly, as of December 2026:

- Apple says collected-data declarations apply "on all platforms", but required-reason API declarations apply "on iOS, iPadOS, tvOS, visionOS, and watchOS". macOS isn't on that second list ([Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files), [Describing use of required reason API](https://developer.apple.com/documentation/bundleresources/describing-use-of-required-reason-api)).
- So App Store Connect probably won't reject a Mac build without the `UserDefaults` entry today. Include it anyway: it's accurate, costs nothing, and covers you if Apple extends the rule to macOS.

Other required-reason API categories, checked against the code on December 16, 2026: Slab doesn't use file timestamp APIs, system boot time (`systemUptime`, `mach_absolute_time`), disk space, or active keyboard lists. `ProcessInfo` is used only for `processIdentifier`, which isn't a required-reason API. Re-check if you add code in these areas.

### Check the built app

After archiving, confirm the manifest is in the bundle:

```bash
ls "<archive>/Products/Applications/Slab.app/Contents/Resources/PrivacyInfo.xcprivacy"
```

In Xcode's Organizer you can also right-click the archive ▸ **Generate Privacy Report** to see the combined manifest of the app and its packages.
