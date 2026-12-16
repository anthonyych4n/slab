# App Privacy answers and privacy manifest

These draft answers apply only to the sandboxed build, which excludes the MCP helper. Recheck the actual archive and its dependencies before submission.

## App Privacy

App Store Connect ▸ your app ▸ **App Privacy** ▸ **Get Started**.

**Question:** Do you or your third-party partners collect data from this app?
**Answer:** **No, we do not collect data from this app.**

The product page then shows **Data Not Collected**.

### Why this is correct

Apple defines "collect" as "transmitting data off the device in a way that allows you and/or your third-party partners to access it for a period longer than what is necessary to service the transmitted request in real time" ([App privacy details](https://developer.apple.com/app-store/app-privacy-details/)). Data that stays on the device isn't collected in this sense.

What Slab touches, and why none of it counts:

| Data | Where it goes | Collected? |
|---|---|---|
| Window titles, positions, sizes, owning app, window IDs (Accessibility API, `CGWindowListCopyWindowInfo`) | Memory only, to move windows | No. Never leaves the Mac |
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

Open **Settings → About → Privacy Policy** and verify that it loads [the published policy](https://anthonyych4n.github.io/slab/privacy/). The policy also covers the direct build’s optional local assistant access. That feature allows other software on the same account to read window titles and may expose them to the user’s AI provider.

## Privacy manifest

The source of truth is [PrivacyInfo.xcprivacy](../../Resources/PrivacyInfo.xcprivacy). It declares no tracking or collected data. The shared manifest describes these [Apple API reasons](https://developer.apple.com/documentation/bundleresources/app-privacy-configuration/nsprivacyaccessedapitypes/nsprivacyaccessedapitype).

| Category | Reason | Use |
| --- | --- | --- |
| User defaults | `CA92.1` | Slab stores layouts and preferences in its own domain. |
| System boot time | `35F9.1` | The direct build uses `systemUptime` to time out local socket operations and wait for an app window to appear. |

The direct build also checks file type, ownership and permissions on its local socket. Review the archive’s privacy report again if you change socket handling, add analytics, or change how the helper communicates.

### Check the built app

After archiving, confirm the manifest is in the bundle:

```bash
ls "<archive>/Products/Applications/Slab.app/Contents/Resources/PrivacyInfo.xcprivacy"
```

In Xcode's Organizer you can also right-click the archive ▸ **Generate Privacy Report** to see the combined manifest of the app and its packages.
