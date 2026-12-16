# Shipping Slab on the Mac App Store

This guide takes you from no Apple account to a live Mac App Store listing for Slab. It also covers the direct-download build (Developer ID + notarization) that the GitHub release workflow produces.

It was researched on **December 16, 2026**. Apple changes these rules often. Each fact links to its source. Where something couldn't be confirmed, the text says so.

Material to paste into App Store Connect is in [`docs/app-store/`](app-store/):

- [metadata.md](app-store/metadata.md): name, subtitle, description, keywords, categories, URLs, age rating
- [review-notes.md](app-store/review-notes.md): App Review notes
- [screenshots.md](app-store/screenshots.md): sizes and shot list
- [privacy.md](app-store/privacy.md): App Privacy answers and privacy manifest notes

---

## Read this first: the sandbox and Accessibility

Slab moves other apps' windows through the Accessibility API (`AXUIElement`). Every Mac App Store app must be sandboxed ([Guideline 2.4.5(i)](https://developer.apple.com/app-store/review/guidelines/#2.4.5)). Apple's own App Sandbox documentation lists **"Use of accessibility APIs in assistive apps"** under functionality that is *incompatible* with App Sandbox ([Protecting user data with App Sandbox](https://developer.apple.com/documentation/security/protecting-user-data-with-app-sandbox)).

Apple's Developer Technical Support has said the same thing repeatedly:

- April 2025: "It's not possible for a sandboxed app to use the Accessibility privilege", except through temporary exception entitlements ([forum thread 780626](https://developer.apple.com/forums/thread/780626)).
- May 2024: asked whether `AXUIElementCreateApplication` works in a sandboxed app, DTS answered "No." ([thread 756130](https://developer.apple.com/forums/thread/756130)).
- November 2026: asked whether a sandboxed app can manage other apps' windows with user consent, DTS said no public API or entitlement allows it and recommended Developer ID distribution instead ([thread 854711](https://developer.apple.com/forums/thread/854711)).

Developers report the same behavior. A sandboxed build never shows the Accessibility prompt and can't be added to the list by hand ([thread 810677](https://developer.apple.com/forums/thread/810677)). Cross-app AX calls fail with `kAXErrorCannotComplete` ([thread 707680](https://developer.apple.com/forums/thread/707680)).

**Precedents don't help.** Magnet ([listing](https://apps.apple.com/app/id441258766), on sale since 2011) and Moom 3 are on the store because they shipped before Apple required sandboxing in 2012. Moom's developer says Moom 4 "cannot be sandboxed, as its use of the Accessibility API makes that impossible" and sells it only directly ([Daring Fireball, Oct 2024](https://daringfireball.net/linked/2024/10/09/moom-4-app-store)). DTS confirms that "some apps shipped on the store before sandboxing was required" ([thread 707680](https://developer.apple.com/forums/thread/707680)). Rectangle, Loop and Amethyst ship outside the store.

**What this means for the `AppStore` configuration.** As designed (sandbox on, only `app-sandbox` and `files.user-selected.read-write` entitlements), the App Store build will most likely run but be unable to move or resize any window. App Review would then reject it under 2.1 (it doesn't work) or 4.2 (no useful function). Do this before you spend money or time on the rest of this guide:

1. Install Xcode (step 2 below; a free Apple Account is enough, no paid membership).
2. Build and run the `Slab App Store` scheme on your Mac.
3. Check whether Slab appears in System Settings ▸ Privacy & Security ▸ Accessibility, and whether ⌃⌥← moves a window.
4. If it doesn't work, you have three options:
   - **Ship direct download only.** This is what Apple DTS recommends. The release workflow already does it (see [the last section](#direct-download-developer-id--notarization)).
   - **Redesign the App Store build around a different mechanism.** One developer reports getting a window manager approved in 2026 by moving windows through the Shortcuts app's built-in Move Window and Resize Window actions, triggered from a companion shortcut, instead of AX ([Blake Crosley, July 2026, updated October 2026](https://blakecrosley.com/blog/window-manager-mac-app-store-sandbox)). This is one developer's account, not Apple guidance, and it would be a much smaller feature set than Slab (no drag-to-snap preview, for example). It hasn't been verified for this guide.
   - **Ask for a temporary exception entitlement.** DTS mentions these as the only exception and warns that App Review takes a dim view of them ([thread 854711](https://developer.apple.com/forums/thread/854711)). Not recommended.

The rest of this guide is still correct for the submission process itself. Follow it if your sandboxed test passes, or if you change the App Store build so it does.

---

## Checklist

Account and tools

- [ ] Apple Account with two-factor authentication
- [ ] Apple Developer Program membership (99 USD/year) approved
- [ ] Xcode installed, signed in (Xcode ▸ Settings ▸ Accounts)
- [ ] XcodeGen installed (`brew install xcodegen`)
- [ ] Sandboxed `Slab App Store` build tested: Accessibility grant works and windows move ([see above](#read-this-first-the-sandbox-and-accessibility))

App Store Connect

- [ ] Agreements signed (Business section)
- [ ] App record created: macOS, name, bundle ID `com.anthonychan.slab`, SKU
- [ ] EU trader status declared (Digital Services Act)
- [ ] `/privacy` and `/support` pages live on the website
- [ ] Privacy policy link also reachable inside the app (Guideline 5.1.1(i))
- [ ] Metadata pasted from [metadata.md](app-store/metadata.md)
- [ ] Screenshots uploaded (16:10, see [screenshots.md](app-store/screenshots.md))
- [ ] App Privacy answered: Data Not Collected ([privacy.md](app-store/privacy.md))
- [ ] Age rating questionnaire answered
- [ ] Price (Free or a tier) and availability set
- [ ] Review notes and demo video link pasted ([review-notes.md](app-store/review-notes.md))

Build

- [ ] `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` set in `project.yml`
- [ ] `xcodegen generate`
- [ ] Archive with the `Slab App Store` scheme
- [ ] Private API string absent from the binary (`strings` check below)
- [ ] Validate, then Distribute to App Store Connect
- [ ] Build processed; tested in TestFlight
- [ ] Build attached to the version; Submit for Review

---

## 1. Join the Apple Developer Program

You need a paid membership to sign for the App Store, use TestFlight, or notarize. A free Apple Account only gets you a "Personal Team" in Xcode for running apps on your own Mac ([Membership details](https://developer.apple.com/programs/whats-included/)).

**Cost.** 99 USD per membership year, shown in local currency at checkout ([Enroll](https://developer.apple.com/programs/enroll/)). Fee waivers exist only for nonprofits, accredited schools and government entities.

**Individual or organization?**

| | Individual | Organization |
|---|---|---|
| Who | You, or a sole proprietorship | A legal entity (LLC, corporation, etc.) |
| Seller name on the store | Your legal name | The company's legal name |
| D-U-N-S Number | Not needed | Required (free in most places) |
| Also needs | Apple Account with 2FA, legal age | Legal binding authority, a website and work email on the company's domain |

Source: [Enrollment help](https://developer.apple.com/support/enrollment/). Apple doesn't accept DBAs or trade names for organizations. A sole proprietor enrolls as an individual.

If you plan to form a company later, enrolling as an individual now is fine. Contact Apple to convert later.

**D-U-N-S timing (organizations only).** Look up your company first on Apple's D-U-N-S page. If it isn't listed, request one from Dun & Bradstreet for free. Allow up to 5 business days to get the number, then up to 2 more business days before Apple can see it ([D-U-N-S help](https://developer.apple.com/support/D-U-N-S/)).

**Steps**

1. Turn on two-factor authentication for your Apple Account.
2. Enroll in the **Apple Developer** app (iPhone, iPad or Mac) or at [developer.apple.com/programs/enroll](https://developer.apple.com/programs/enroll/). Use your legal name exactly as on your ID. An alias or nickname delays approval.
3. Verify your identity if asked, and pay.
4. Wait for the confirmation email. Apple says to contact them if it hasn't arrived within 24 hours of purchase. Organizations pay only after Apple verifies the entity. Forum reports in 2026 describe some enrollments stuck in "Pending" for weeks, so start early.

---

## 2. Install Xcode and sign in

The current release is **Xcode 27.3**, which needs **macOS Tahoe 26.6 or later** ([Xcode support](https://developer.apple.com/support/xcode/)). If your Mac can't run Tahoe 26.6, Xcode 26.6 runs on Tahoe 26.2 and later.

Upload SDK rules: since April 28, 2026, uploads must be built with Xcode 26 or later. Apple's page lists iOS, iPadOS, tvOS, visionOS and watchOS SDKs and doesn't mention macOS ([Upcoming requirements](https://developer.apple.com/news/upcoming-requirements/)). Use the latest Xcode anyway.

1. Install Xcode from the Mac App Store, or download it from [developer.apple.com/download](https://developer.apple.com/download/all/).
2. Open it once and let it install its components.
3. Point the command-line tools at it:
   ```bash
   sudo xcode-select -s /Applications/Xcode.app
   xcodebuild -version
   ```
4. Xcode ▸ Settings ▸ Accounts ▸ **+** ▸ Apple Account. Sign in. Your team appears once your membership is active.
5. Install XcodeGen: `brew install xcodegen`.

---

## 3. Certificates, identifiers and signing

### Use automatic signing

`project.yml` already sets `CODE_SIGN_STYLE: Automatic`. With automatic signing, Xcode creates the development certificate, the App ID and the provisioning profile for you, and creates distribution certificates when you distribute. For a solo developer this is the right choice.

You only need manual signing for CI. The App Store build isn't in CI here, so stay automatic.

### Which certificate is for what

| Certificate | Used for |
|---|---|
| Apple Development | Running and debugging on your own Mac |
| Apple Distribution | Signing the app for the Mac App Store and TestFlight |
| Mac Installer Distribution | Signing the `.pkg` that's uploaded to the Mac App Store |
| Developer ID Application | Signing the direct-download app (outside the store). Account Holder only; up to 5 ([Developer ID certificates](https://developer.apple.com/help/account/create-certificates/create-developer-id-certificates)) |
| Developer ID Installer | Signing a `.pkg` installer for direct download. Not needed for a `.dmg` |

Apple's certificate-types help page wasn't reachable when this was written, so the App Store rows above come from Xcode's standard behavior rather than a checked page. Xcode's Distribute App flow creates the right App Store certificates if they're missing.

### Register the bundle ID

Xcode registers `com.anthonychan.slab` automatically the first time you build with your team selected. To check, open [Certificates, Identifiers & Profiles](https://developer.apple.com/account/resources/identifiers/list) ▸ Identifiers. No extra capabilities are needed (no iCloud, no push).

---

## 4. Create the app record in App Store Connect

1. Sign in at [appstoreconnect.apple.com](https://appstoreconnect.apple.com).
2. **Business** ▸ accept the latest agreements. You can't add an app until the Account Holder has signed them ([Add a new app](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app)). A free app doesn't need the Paid Apps Agreement. Without it, "you can only offer your app for free" ([Set a price](https://developer.apple.com/help/app-store-connect/manage-app-pricing/set-a-price)).
3. **Apps** ▸ **+** ▸ **New App**, then fill in:
   - **Platforms:** macOS
   - **Name:** see [metadata.md](app-store/metadata.md). 2–30 characters ([App information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information)). Names are unique across the store. If "Slab" is taken you'll get an error here; try the fallbacks in metadata.md. You can change the name until you first submit.
   - **Primary language:** English (U.S.)
   - **Bundle ID:** `com.anthonychan.slab` (it appears in the menu once Xcode has registered it)
   - **SKU:** any private ID you'll recognize, e.g. `SLAB-MAC-001`. Customers never see it.
   - **User access:** Full Access
4. Under **App Information**, set the category (Productivity, matching `LSApplicationCategoryType` in the Info.plist; for Mac apps the category in App Store Connect should match Xcode), the Privacy Policy URL, and Content Rights (Slab contains no third-party content).

---

## 5. Build, archive and upload

### Set the version

In `project.yml`:

- `MARKETING_VERSION`: the user-facing version, e.g. `1.0`.
- `CURRENT_PROJECT_VERSION`: the build number. Every upload needs a new, higher one, e.g. `1`, then `2`.

### Archive in Xcode

1. Generate the project:
   ```bash
   xcodegen generate
   open Slab.xcodeproj
   ```
2. Pick the **Slab App Store** scheme in the toolbar, and **Any Mac** as the destination.
3. Select the Slab target ▸ **Signing & Capabilities** ▸ set **Team** to your team. (To make this stick across `xcodegen generate`, add `DEVELOPMENT_TEAM: <TEAMID>` to the target's settings in `project.yml`. Your team ID is in [Membership details](https://developer.apple.com/account#MembershipDetailsCard).) Check that **App Sandbox** shows up under capabilities for this configuration.
4. **Product ▸ Archive.** The Organizer opens when it finishes.
5. Check that the private API is gone from the App Store binary:
   ```bash
   strings "<path to archive>/Products/Applications/Slab.app/Contents/MacOS/Slab" | grep _AXUIElementGetWindow
   ```
   This must print nothing. `Core/WindowManager.swift` looks the symbol up by name with `dlsym`, so the name is a string in the binary unless `APP_STORE` compiles it out. App Review's scan can see strings. (In the Organizer, right-click the archive ▸ Show in Finder ▸ right-click ▸ Show Package Contents to find the path.)
6. In the Organizer, select the archive ▸ **Validate App**. Fix anything it reports.
7. **Distribute App** ▸ **App Store Connect** ▸ follow the prompts (automatic signing; upload). Xcode creates the distribution certificates if needed and uploads.
8. Wait for the email saying the build has finished processing (usually minutes, sometimes longer).

Apple's Organizer docs weren't readable as text when this was written, so the menu labels in step 7 may differ slightly in your Xcode version.

### Command-line alternative

```bash
xcodegen generate

xcodebuild archive \
  -project Slab.xcodeproj \
  -scheme "Slab App Store" \
  -configuration AppStore \
  -destination "generic/platform=macOS" \
  -archivePath build/Slab-AppStore.xcarchive \
  DEVELOPMENT_TEAM=<TEAMID>

xcodebuild -exportArchive \
  -archivePath build/Slab-AppStore.xcarchive \
  -exportOptionsPlist ExportOptions-AppStore.plist \
  -exportPath build/export \
  -allowProvisioningUpdates
```

`ExportOptions-AppStore.plist` (not committed; keep it outside the repo or add it later):

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>method</key>
  <string>app-store-connect</string>
  <key>destination</key>
  <string>upload</string>
  <key>teamID</key>
  <string>TEAMID</string>
  <key>signingStyle</key>
  <string>automatic</string>
</dict>
</plist>
```

- `method` is `app-store-connect` since Xcode 15.3. The old `app-store` value still works but is deprecated ([forum thread 811338](https://developer.apple.com/forums/thread/811338); Bitrise notes).
- `destination: upload` sends the build straight to App Store Connect using the account signed in to Xcode. With `destination: export` you get a signed `.pkg` in `build/export` instead, which you can upload with Apple's **Transporter** app (free on the Mac App Store).
- For headless upload, `xcodebuild -exportArchive` also accepts an App Store Connect API key: `-authenticationKeyPath`, `-authenticationKeyID`, `-authenticationKeyIssuerID`. Confirm the flags with `xcodebuild -help` on your Xcode version; they weren't checked against an Apple page for this guide.

One upload rule worth knowing: since February 18, 2025, macOS uploads must not contain the `com.apple.quarantine` extended attribute on any file ([Upcoming requirements](https://developer.apple.com/news/upcoming-requirements/)). Builds made by Xcode are fine. If you ever repackage a downloaded copy, clear it with `xattr -cr Slab.app` first.

---

## 6. TestFlight for Mac

TestFlight works for Mac apps built with Xcode 13 or later ([TestFlight overview](https://developer.apple.com/help/app-store-connect/test-a-beta-version/overview-of-testflight)).

1. App Store Connect ▸ your app ▸ **TestFlight**. The processed build appears under macOS builds.
2. Answer the export compliance question if asked. Because the Info.plist sets `ITSAppUsesNonExemptEncryption = NO`, you shouldn't be asked.
3. **Internal testing:** add yourself (and up to 100 App Store Connect users) to an internal group. No review needed.
4. **External testing:** up to 10,000 people by email or public link. The first build needs Beta App Review.
5. Install the **TestFlight** app on your Mac, accept the invite, install Slab.
6. Test the sandboxed build properly: first-run onboarding, the Accessibility grant, drag-to-snap, every shortcut, the Layout Picker, Snap Assist, import/export, launch at login. TestFlight builds expire after 90 days.

---

## 7. Store listing and compliance

Everything below is on the app's page in App Store Connect.

### Metadata

Paste from [metadata.md](app-store/metadata.md). Limits ([Platform version information](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information), [App information](https://developer.apple.com/help/app-store-connect/reference/app-information/app-information)):

| Field | Limit |
|---|---|
| Name | 30 characters |
| Subtitle | 30 characters |
| Promotional text | 170 characters (editable any time, no review) |
| Description | 4,000 characters, plain text |
| Keywords | 100 **bytes**, comma-separated |
| What's New | 4,000 characters (not shown for version 1.0) |
| Support URL | Required; must lead to real contact info |
| Copyright | Required; year then owner |

### Screenshots

Mac screenshots are required: 16:10, at 1280×800, 1440×900, 2560×1600 or 2880×1800; 1 to 10 of them; PNG or JPEG, no transparency ([Screenshot specifications](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications)). Shot list and capture steps: [screenshots.md](app-store/screenshots.md).

### App Privacy

App Store Connect ▸ your app ▸ **App Privacy**. Answer "No, we do not collect data from this app." Reasoning and the privacy manifest: [privacy.md](app-store/privacy.md).

### Age rating

App Information ▸ Age Rating ▸ answer the questionnaire. Apple updated it (new 13+, 16+, 18+ tiers) and required answers by January 31, 2026 to submit updates ([Age rating updates](https://developer.apple.com/support/upcoming-requirements/requirement-20260131a)). Slab has none of the listed content, so every answer is "None" or "No". Expected result: **4+**. Answers in [metadata.md](app-store/metadata.md#age-rating).

### Price and availability

1. **Pricing and Availability** ▸ **Add Pricing** ▸ pick Free (or a price tier; paid needs the Paid Apps Agreement plus tax and banking info).
2. **App Availability** ▸ **Set Up Availability** ▸ All Countries or Regions ([Availability](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/manage-availability-for-your-app-on-the-app-store)).

### EU trader status (Digital Services Act)

You must declare whether you're a "trader" even if you don't sell in the EU ([DSA trader requirements](https://developer.apple.com/help/app-store-connect/manage-compliance-information/manage-european-union-digital-services-act-trader-requirements)). Apps without a status were removed from EU storefronts on February 18, 2025 and stay off until a status is provided and verified ([Apple news](https://developer.apple.com/news/?id=einwn76m), [TechCrunch](https://techcrunch.com/2025/02/18/apple-purges-apps-without-contact-info-from-eu-app-store-as-dsa-deadline-hits)).

- Go to **Business** (or the app's App Information page) ▸ Digital Services Act ▸ declare your status.
- **Trader:** you sell or monetize in connection with a business. Apple shows your address, phone and email to EU customers. As an individual you can give a P.O. box. Apple verifies email and phone, and asks for a document proving your name and address.
- **Non-trader:** a hobbyist not acting for a business. No contact details shown; EU customers are told consumer-protection rights don't apply.
- A free hobby app can usually be non-trader. A paid app, or any app tied to a business, usually means trader. This is a legal judgment; Apple won't decide it for you.

### Export compliance

`ITSAppUsesNonExemptEncryption = NO` in the Info.plist means Slab uses no encryption, or only exempt encryption ([Complying with encryption export regulations](https://developer.apple.com/documentation/security/complying-with-encryption-export-regulations)). Slab makes no network calls, so NO is accurate. With the key set, App Store Connect skips the encryption questions for each build.

---

## 8. Submit for review

1. On the app page, open the **1.0 Prepare for Submission** version.
2. Under **Build**, click **+** and pick the processed build.
3. Fill in **App Review Information**:
   - Sign-in required: **No**.
   - Contact name, phone, email: yours (App Review uses these only to reach you).
   - **Notes:** paste [review-notes.md](app-store/review-notes.md), including the demo video link.
4. **Version Release:** choose *Manually release this version* for 1.0, so you control the launch moment.
5. **Add for Review** ▸ **Submit to App Review**.

### Timeline

Apple says it typically reviews at least 50% of submissions in under 24 hours and 90% in under 48 hours ([App Review](https://developer.apple.com/distribute/app-review/)). Complex apps and apps rejected repeatedly take longer. Statuses go Waiting for Review ▸ In Review ▸ Pending Developer Release (or Ready for Distribution) or Rejected ([statuses](https://developer.apple.com/help/app-store-connect/reference/app-information/app-and-submission-statuses)). After release, allow up to 24 hours for the app to show in every storefront ([Guidelines: After You Submit](https://developer.apple.com/app-store/review/guidelines/#after-you-submit)).

An expedited review exists for critical timing issues, such as a crash fix. Don't use it for a launch date ([App Review](https://developer.apple.com/distribute/app-review/)).

### Rejections and appeals

- Messages from App Review appear on the app's **App Review** page in App Store Connect (people still call this the "Resolution Center"; Apple's docs no longer use that name).
- To reply: open the app ▸ the unresolved-issues link ▸ **Reply to App Review**. You can attach files (a screen recording helps). You can keep replying until you resubmit ([Reply to App Review messages](https://developer.apple.com/help/app-store-connect/manage-submissions-to-app-review/reply-to-app-review-messages)).
- Many rejections are a misunderstanding. Reply first, calmly, with specifics: the guideline, what the reviewer saw, what the app actually does, and steps to see it.
- If you still disagree, file **one** appeal per rejection with the App Review Board, after replying to the message ([Appeal](https://developer.apple.com/help/app-review/after-submitting-for-review/appeal-to-the-app-review-board)). Don't appeal to ask for status or speed.
- If you fix the issue instead, upload a new build (higher build number), attach it, and resubmit.

---

## 9. Release and updates

- **Release:** with manual release, click **Release This Version** when you're ready.
- **Phased release** (for updates, not 1.0's first release): spreads automatic updates over 7 days (1%, 2%, 5%, 10%, 20%, 50%, 100%). You can pause up to 30 days. Anyone can still download it manually from the store ([Phased release](https://developer.apple.com/help/app-store-connect/update-your-app/release-a-version-update-in-phases)). Choose it under **Version Release** on the update's version page.
- **Updates:**
  1. Bump `MARKETING_VERSION` (e.g. `1.0.1` or `1.1`) and `CURRENT_PROJECT_VERSION` in `project.yml`.
  2. `xcodegen generate`, archive the `Slab App Store` scheme, upload.
  3. App Store Connect ▸ **+** next to macOS App ▸ new version number.
  4. Write **What's New** (required for every update), attach the build, submit.
- Updates must go through the Mac App Store. Don't add Sparkle or any other updater to the App Store build ([2.4.5(vii)](https://developer.apple.com/app-store/review/guidelines/#2.4.5)).
- Keep the App Store and direct-download version numbers in step so support is simple.

---

## Review risks specific to Slab

| Risk | Guideline | How the project addresses it | Status |
|---|---|---|---|
| Sandbox blocks Accessibility | 2.4.5(i), 2.1 | `AppStore` config turns the sandbox on | **Open.** See [Read this first](#read-this-first-the-sandbox-and-accessibility) |
| Private API | 2.5.1 | `APP_STORE` compiles out `_AXUIElementGetWindow` | Check with `strings` |
| Downloaded or extra code | 2.4.5(iv), 2.5.2 | `APP_STORE` compiles out the MCP helper | OK if the helper isn't bundled |
| Auto-launch without consent | 2.4.5(iii) | Login item only via a Settings toggle, off by default | OK |
| Privacy | 5.1.1 | No collection; privacy manifest; `/privacy` page | Needs an in-app link |
| Other platforms in metadata | 2.3.10, 2.3.7, 4.1 | Metadata avoids "Windows" | OK with metadata.md |
| Reviewer can't test | 2.1 | Review notes, demo video, onboarding | OK with review-notes.md |
| Minimum functionality | 4.2 | Native UI, many features | OK if AX works |

### App Sandbox and Accessibility (2.4.5(i), 2.1)

Covered at the top. To restate the decision: if the sandboxed build can't move windows, don't submit it. A window manager that can't move windows will be rejected, and repeated rejections slow later reviews ([Guidelines: After You Submit](https://developer.apple.com/app-store/review/guidelines/#after-you-submit)).

The other APIs Slab uses are less of a problem in the sandbox, but test each one in the sandboxed build:

- **Global hotkeys** (KeyboardShortcuts, via Carbon `RegisterEventHotKey`): widely used by sandboxed Mac App Store apps.
- **Global mouse monitors** (`NSEvent.addGlobalMonitorForEvents` for drags): mouse monitoring doesn't need Accessibility in the way key monitoring does. DTS points sandboxed apps to Input Monitoring with `CGEventTap` for input listening ([thread 780626](https://developer.apple.com/forums/thread/780626)). Not verified for this exact use; test it.
- **`CGWindowListCopyWindowInfo`:** returns window bounds and owners. Window titles need Screen Recording permission on recent macOS. Slab shouldn't ask for Screen Recording in the App Store build; it's a second permission prompt reviewers may question.
- **`NSOpenPanel` / `NSSavePanel`:** covered by `com.apple.security.files.user-selected.read-write`.
- **`SMAppService.mainApp`:** works in the sandbox on macOS 13+ ([SMAppService](https://developer.apple.com/documentation/servicemanagement/smappservice)).

### Public APIs only (2.5.1)

"Apps may only use public APIs and must run on the currently shipping OS" ([2.5.1](https://developer.apple.com/app-store/review/guidelines/#2.5.1)). `_AXUIElementGetWindow` is private. The `APP_STORE` Swift condition must remove the whole code path, including the `"_AXUIElementGetWindow"` string passed to `dlsym`, not just the call. Run the `strings` check in [section 5](#archive-in-xcode) on every App Store archive.

The App Store build then matches AX windows to `CGWindowID`s by public means (PID plus frame and title matching). That fallback must be good enough for Snap Assist and snap groups to behave well; test it with several windows from the same app.

### Mac App Store requirements (2.4.5)

[2.4.5](https://developer.apple.com/app-store/review/guidelines/#2.4.5), point by point for Slab:

- (i) Sandboxed: yes, in the `AppStore` config.
- (ii) Packaged by Xcode, self-contained, nothing installed in shared locations: yes. Don't embed the MCP helper or any command-line tool in the App Store bundle.
- (iii) No auto-launch or login item without consent; no processes left running after quit; no automatic Dock icon or desktop shortcuts: Slab registers the login item only when the user turns on Launch at Login in Settings (`Settings/Defaults.swift` calls `SMAppService.mainApp.register()` from that toggle). Keep it off by default. `LSUIElement` means no Dock icon. Quitting from the menu bar must fully quit.
- (iv) No downloading code or standalone apps: Slab has no network use.
- (v) No root or setuid: none.
- (vi) No license screen, keys or own copy protection: none.
- (vii) Updates only through the Mac App Store: no updater in the App Store build.
- (viii) Runs on the current OS, no deprecated or optional tech: test on the latest macOS (Tahoe 26.x) before submitting. Carbon hotkey registration is old but still supported; it's what KeyboardShortcuts uses.
- (ix) Localizations in the single bundle: yes.

### Data and privacy (5.1.1, 5.1.2)

Slab collects nothing and makes no network requests, so App Privacy is "Data Not Collected" ([privacy.md](app-store/privacy.md)). Two things still need doing:

- [5.1.1(i)](https://developer.apple.com/app-store/review/guidelines/#5.1.1) says the privacy policy link must be in the App Store Connect metadata **and within the app**. Add a "Privacy Policy" link (to `https://<your-domain>/privacy`) somewhere in the app, e.g. Settings ▸ About or the menu bar popover. This is not in the project yet.
- [5.1.1(ii)](https://developer.apple.com/app-store/review/guidelines/#5.1.1): permission purpose strings must say clearly why. `NSAccessibilityUsageDescription` ("Slab needs Accessibility access to move and resize windows.") is good. The onboarding window explains it further.

### Mentioning other platforms (2.3.10, 2.3.7, 4.1)

2.3.10: don't include "names, icons, or imagery of other mobile platforms or alternative app marketplaces" in the app or its metadata. Windows isn't a mobile platform, so the rule doesn't strictly name it. But 2.3.7 bars stuffing metadata with trademarked terms or popular app names, and 4.1(c) bars using another developer's brand without approval. Reviewers apply these loosely.

Recommendation: keep "Windows" and "Windows 11" out of the App Store name, subtitle, keywords, description, What's New and screenshots. Describe the behavior instead: "snap layouts", "drag to an edge", "tile windows". The README and website can keep the "Windows 11-style" pitch; App Review doesn't read them. Ready-made wording is in [metadata.md](app-store/metadata.md).

Also check that nothing **inside** the App Store build says "Windows 11" (onboarding, Settings, tooltips). Search before archiving:

```bash
grep -rn -i "windows 1\|windows-style\|windows style" App Core Overlay Layouts Settings Design Resources
```

### App completeness and testability (2.1)

The reviewer must be able to see the app work. For Slab that means granting Accessibility on a review Mac.

- The review notes ([review-notes.md](app-store/review-notes.md)) give exact steps, including where the permission lives, and say there's no login.
- Record a 1–2 minute screen recording of the full flow (first launch, granting Accessibility, a drag-to-snap, two shortcuts, the Layout Picker). Upload it unlisted (YouTube, Vimeo, or a file on your site) and paste the link in the notes.
- The onboarding window must handle the case where the permission is granted while it's open (refresh without a relaunch), and Slab must not crash or hang while waiting.
- No placeholder text or dead buttons anywhere, including Settings panes that only apply to the direct-download build (hide them in `APP_STORE`).

### Minimum functionality (4.2)

"Your app should include features, content, and UI that elevate it beyond a repackaged website" ([4.2](https://developer.apple.com/app-store/review/guidelines/#4.2)). Slab is native, with drag-to-snap, a layout flyout, Snap Assist, a Layout Picker, a custom layout editor and many shortcuts. That clears 4.2 easily, but only if the windowing works in the sandbox. If it doesn't, the app has nothing left to review.

---

## Direct download (Developer ID + notarization)

This is the `Release` configuration: not sandboxed, signed with Developer ID, notarized, distributed as `Slab.dmg` on GitHub Releases. It can keep the private API and the MCP helper, since App Review never sees it. It still must be notarized: Developer ID software built after June 1, 2019 needs notarization and the Hardened Runtime (`ENABLE_HARDENED_RUNTIME: true` is already set) ([Notarizing macOS software](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)).

`.github/workflows/release.yml` runs on any pushed `v*` tag: build `Release`, sign with Developer ID, notarize with an App Store Connect API key, staple, build `Slab.dmg`, publish the GitHub Release. The website's download button points at the latest release.

### One-time setup: Developer ID certificate

Only the **Account Holder** can create Developer ID certificates (you, as a solo member).

1. Xcode ▸ Settings ▸ Accounts ▸ select your team ▸ **Manage Certificates…** ▸ **+** ▸ **Developer ID Application**.
2. Open **Keychain Access** ▸ login keychain ▸ My Certificates. Find "Developer ID Application: <your name> (<TEAMID>)". Expand it to check the private key is there.
3. Right-click the certificate ▸ **Export…** ▸ format **Personal Information Exchange (.p12)** ▸ set a strong password.
4. Base64-encode it for GitHub:
   ```bash
   base64 -i DeveloperID.p12 | pbcopy
   ```
5. Keep the `.p12` and its password in a password manager. Delete loose copies.

### One-time setup: App Store Connect API key (for notarization)

1. App Store Connect ▸ **Users and Access** ▸ **Integrations** ▸ **App Store Connect API**. The first time, the Account Holder must click **Request Access** and accept the terms ([App Store Connect API](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api)).
2. **Team Keys** ▸ **Generate API Key** (or **+**). Name it `Slab notarization`. Access: **Developer** is enough for notarization in most reports; use **App Manager** if notarization is refused. (Apple's page links the role table but doesn't state the minimum role for notarytool; this wasn't verified.)
3. **Download** the `.p8` file. You can download it only once. If you lose it, revoke the key and make a new one.
4. Note the **Key ID** (in the key's row, about 10 characters) and the **Issuer ID** (top of the Team Keys page, a UUID).
5. Base64-encode the key: `base64 -i AuthKey_<KEYID>.p8 | pbcopy`.

Test it locally first (notarytool ships with the Command Line Tools):

```bash
xcrun notarytool history --key AuthKey_<KEYID>.p8 --key-id <KEYID> --issuer <ISSUER_ID>
```

### GitHub repository secrets

Repository ▸ **Settings** ▸ **Secrets and variables** ▸ **Actions** ▸ **New repository secret**:

| Secret | Value |
|---|---|
| `DEVELOPER_ID_P12_BASE64` | Base64 of the exported `.p12` |
| `DEVELOPER_ID_P12_PASSWORD` | The `.p12` export password |
| `APPLE_TEAM_ID` | Your 10-character team ID |
| `NOTARY_KEY_ID` | The API Key ID |
| `NOTARY_ISSUER_ID` | The Issuer ID |
| `NOTARY_KEY_P8_BASE64` | Base64 of `AuthKey_<KEYID>.p8` |

### What the workflow does (and how to do it by hand)

```bash
# 1. Archive and export with Developer ID (ExportOptions: method = developer-id)
xcodebuild archive -project Slab.xcodeproj -scheme Slab -configuration Release \
  -destination "generic/platform=macOS" -archivePath build/Slab.xcarchive
xcodebuild -exportArchive -archivePath build/Slab.xcarchive \
  -exportOptionsPlist ExportOptions-DeveloperID.plist -exportPath build/export

# 2. Notarize the app (zip it first; you can't staple a zip)
ditto -c -k --keepParent build/export/Slab.app build/Slab.zip
xcrun notarytool submit build/Slab.zip \
  --key AuthKey_<KEYID>.p8 --key-id <KEYID> --issuer <ISSUER_ID> --wait

# 3. Staple the ticket to the app
xcrun stapler staple build/export/Slab.app

# 4. Build the DMG, sign it, notarize and staple it too
hdiutil create -volname Slab -srcfolder build/export/Slab.app -ov -format UDZO build/Slab.dmg
codesign --sign "Developer ID Application: <name> (<TEAMID>)" --timestamp build/Slab.dmg
xcrun notarytool submit build/Slab.dmg --key AuthKey_<KEYID>.p8 --key-id <KEYID> --issuer <ISSUER_ID> --wait
xcrun stapler staple build/Slab.dmg

# 5. Check
spctl --assess --type open --context context:primary-signature -v build/Slab.dmg
spctl --assess --type execute -v build/export/Slab.app
```

The `--wait`, `ditto`, and `stapler staple` usage follow [Customizing the notarization workflow](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow). The `--key`, `--key-id` and `--issuer` flags are from `xcrun notarytool submit --help`.

If notarization fails, get the log:

```bash
xcrun notarytool log <submission-id> --key AuthKey_<KEYID>.p8 --key-id <KEYID> --issuer <ISSUER_ID>
```

### Releasing

1. Bump `MARKETING_VERSION` and `CURRENT_PROJECT_VERSION` in `project.yml`, commit.
2. `git tag v1.0.0 && git push origin v1.0.0`.
3. Watch the Actions run. When it's done, the GitHub Release has `Slab.dmg` and the website's button serves it.

The direct-download build can include its own updater (Sparkle, for example), since 2.4.5(vii) applies only to the App Store build.
