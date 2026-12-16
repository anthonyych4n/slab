import SwiftUI
import KeyboardShortcuts
import ApplicationServices

// MARK: - Panes

enum SettingsPane: String, CaseIterable, Identifiable {
    case general, shortcuts, layouts, assistants, about

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general:   return "General"
        case .shortcuts: return "Shortcuts"
        case .layouts:   return "Layouts"
        case .assistants: return "AI Assistants"
        case .about:     return "About"
        }
    }

    var symbol: String {
        switch self {
        case .general:   return "gearshape.fill"
        case .shortcuts: return "command"
        case .layouts:   return "rectangle.split.3x1.fill"
        case .assistants: return "sparkles"
        case .about:     return "info"
        }
    }

    /// Icon tile color, System Settings style.
    var tint: Color {
        switch self {
        case .general:   return Color(nsColor: .systemGray)
        case .shortcuts: return Color(nsColor: .systemBlue)
        case .layouts:   return Color(nsColor: .systemIndigo)
        case .assistants: return Color(nsColor: .systemTeal)
        case .about:     return Color(nsColor: .systemOrange)
        }
    }
}

// MARK: - Root

struct PreferencesView: View {
    @State private var pane: SettingsPane

    init(initialPane: SettingsPane = .general) {
        _pane = State(initialValue: initialPane)
    }

    var body: some View {
        HStack(spacing: 0) {
            SettingsSidebar(selection: $pane)
                .frame(width: 214)
            Divider()
            ZStack {
                switch pane {
                case .general:   GeneralPane().transition(.opacity)
                case .shortcuts: ShortcutsPane().transition(.opacity)
                case .layouts:   LayoutsPane().transition(.opacity)
                case .assistants: AssistantsPane().transition(.opacity)
                case .about:     AboutPane().transition(.opacity)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(nsColor: .windowBackgroundColor))
            .animation(.easeOut(duration: 0.15), value: pane)
        }
        .frame(width: PreferencesWindow.size.width, height: PreferencesWindow.size.height)
        .ignoresSafeArea()
    }
}

// MARK: - Sidebar

private struct SettingsSidebar: View {
    @Binding var selection: SettingsPane
    @State private var trusted = AXIsProcessTrusted()
    private let poll = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 10) {
                SlabMark(size: 30)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Slab")
                        .font(.system(size: 15, weight: .semibold))
                    Text("Version \(AppInfo.version)")
                        .font(Theme.Typeface.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 8)
            .padding(.top, 50)   // clears the traffic lights
            .padding(.bottom, 18)

            ForEach(SettingsPane.allCases) { pane in
                SidebarRow(pane: pane, isSelected: selection == pane) { selection = pane }
            }

            Spacer()

            HStack(spacing: 6) {
                Circle()
                    .fill(trusted ? Color.green : Color.orange)
                    .frame(width: 7, height: 7)
                Text(trusted ? "Accessibility on" : "Accessibility off")
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 8)
            .help(trusted ? "Slab can move and resize windows." : "Slab needs Accessibility access to move windows.")
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 14)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(VisualEffectBackground(material: .sidebar, blending: .behindWindow))
        .onReceive(poll) { _ in trusted = AXIsProcessTrusted() }
    }
}

private struct SidebarRow: View {
    let pane: SettingsPane
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: pane.symbol)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white)
                    .frame(width: 22, height: 22)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(pane.tint.gradient)
                    )
                Text(pane.title)
                    .font(Theme.Typeface.body)
                    .foregroundStyle(isSelected ? Color.white : Color.primary)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .frame(height: 32)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
                    .fill(isSelected ? Color.accentColor : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Page scaffolding

private struct PaneHeader: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(Theme.Typeface.paneTitle)
            Text(subtitle)
                .font(Theme.Typeface.body)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// A pane built from a grouped Form under a fixed header.
struct FormPage<Content: View>: View {
    let title: String
    let subtitle: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(spacing: 0) {
            PaneHeader(title: title, subtitle: subtitle)
                .padding(.horizontal, 30)
                .padding(.top, 40)
                .padding(.bottom, 2)
            Form { content }
                .formStyle(.grouped)
                .scrollContentBackground(.hidden)
        }
    }
}

/// A setting's name with a line of explanation under it.
struct SettingLabel: View {
    let title: String
    let detail: String

    init(_ title: String, detail: String) {
        self.title = title
        self.detail = detail
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail)
                .font(Theme.Typeface.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A labelled slider with its current value, captions for both ends and a
/// small live preview on the right.
private struct SliderSetting<Preview: View>: View {
    let title: String
    let detail: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step: Double = 2
    let valueText: String
    let minLabel: String
    let maxLabel: String
    @ViewBuilder var preview: () -> Preview

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                SettingLabel(title, detail: detail)
                Spacer()
                Text(valueText)
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 14) {
                VStack(spacing: 2) {
                    Slider(value: $value, in: range, step: step)
                        .accessibilityLabel(title)
                        .accessibilityValue(valueText)
                    HStack {
                        Text(minLabel)
                        Spacer()
                        Text(maxLabel)
                    }
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(.secondary)
                }
                preview()
                    .frame(width: 64, height: 40)
            }
        }
    }
}

// MARK: - General

private struct GeneralPane: View {
    @AppStorage("snapOnDragEnabled") private var snapOnDrag = true
    @AppStorage("hotZoneThreshold") private var threshold: Double = 20
    @AppStorage("restoreSizeOnDragOut") private var restoreOnDragOut = true
    @AppStorage("cycleSizesOnRepeat") private var cycleSizes = true
    @AppStorage("windowGap") private var gap: Double = 0
    @State private var launchAtLogin = Defaults.launchAtLogin
    @State private var trusted = AXIsProcessTrusted()
    @State private var backupError: String?
    private let poll = Timer.publish(every: 2, on: .main, in: .common).autoconnect()

    var body: some View {
        FormPage(title: "General", subtitle: "How and when Slab snaps your windows.") {
            Section {
                AccessCard(trusted: trusted)
            }
            snappingSection
            windowsSection
            Section("System") {
                Toggle(isOn: $launchAtLogin) {
                    SettingLabel("Open at login", detail: "Start Slab automatically when you log in.")
                }
                .onChange(of: launchAtLogin) { Defaults.launchAtLogin = $0 }
            }
            Section("Backup") {
                HStack {
                    SettingLabel("Settings file", detail: "Your layouts and snapping preferences, as JSON.")
                    Spacer()
                    Button("Import…", action: importConfig)
                    Button("Export…", action: exportConfig)
                }
            }
        }
        .onAppear {
            // Slab clamps the stored value to this range when it reads it, so
            // show what actually happens for values saved by older versions.
            let range = Defaults.hotZoneRange.asDoubles
            threshold = min(max(threshold, range.lowerBound), range.upperBound)
        }
        .onReceive(poll) { _ in trusted = AXIsProcessTrusted() }
        .alert("That didn't work",
               isPresented: Binding(get: { backupError != nil }, set: { if !$0 { backupError = nil } })) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(backupError ?? "")
        }
    }

    private var snappingSection: some View {
        Section("Snapping") {
            Toggle(isOn: $snapOnDrag) {
                SettingLabel("Snap by dragging",
                             detail: "Drag a window by its title bar to a screen edge or corner.")
            }

            SliderSetting(title: "Edge sensitivity",
                          detail: "How close to an edge the cursor has to get before a snap is offered.",
                          value: $threshold,
                          range: Defaults.hotZoneRange.asDoubles,
                          valueText: "\(Int(threshold)) pt",
                          minLabel: "Precise",
                          maxLabel: "Forgiving") {
                HotZonePreview(threshold: threshold)
            }
            .disabled(!snapOnDrag)
            .opacity(snapOnDrag ? 1 : 0.5)

            Toggle(isOn: $restoreOnDragOut) {
                SettingLabel("Restore size when dragged away",
                             detail: "A snapped window gets its earlier size back as soon as you drag it out.")
            }
            .disabled(!snapOnDrag)
        }
    }

    private var windowsSection: some View {
        Section("Windows") {
            SliderSetting(title: "Window gaps",
                          detail: "Space between snapped windows and around the screen edges.",
                          value: $gap,
                          range: Defaults.windowGapRange.asDoubles,
                          valueText: gap == 0 ? "None" : "\(Int(gap)) pt",
                          minLabel: "Edge to edge",
                          maxLabel: "Roomy") {
                GapPreview(gap: gap)
            }

            Toggle(isOn: $cycleSizes) {
                SettingLabel("Cycle sizes on repeat",
                             detail: "Press a half-screen shortcut again to switch between ½, ⅓ and ⅔.")
            }
        }
    }

    private func exportConfig() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "slab-config.json"
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try Defaults.exportConfig(to: url)
        } catch {
            backupError = "Slab couldn't save the settings file. \(error.localizedDescription)"
        }
    }

    private func importConfig() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try Defaults.importConfig(from: url)
        } catch {
            backupError = "That file isn't a Slab settings file, or it's damaged. \(error.localizedDescription)"
        }
    }
}

private struct AccessCard: View {
    let trusted: Bool

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: trusted ? "checkmark.shield.fill" : "exclamationmark.shield.fill")
                .font(.system(size: 18))
                .foregroundStyle(trusted ? Color.green : Color.orange)
                .frame(width: 36, height: 36)
                .background(Circle().fill((trusted ? Color.green : Color.orange).opacity(0.14)))
            VStack(alignment: .leading, spacing: 2) {
                Text(trusted ? "Slab can arrange your windows" : "Turn on Accessibility access")
                    .font(Theme.Typeface.title)
                Text(trusted
                     ? "Accessibility access is on, so snapping works everywhere."
                     : "Slab moves and resizes windows through the Accessibility API. Nothing snaps until it's on.")
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 8)
            if !trusted {
                Button("Open Settings") { PermissionsChecker.openAccessibilitySettings() }
                    .buttonStyle(.borderedProminent)
            }
        }
        .padding(.vertical, 4)
        .animation(Theme.Motion.snappy, value: trusted)
    }
}

/// A little screen with the snap hot zones drawn on its left, right and top
/// edges at the chosen width. The bottom edge never snaps, so it has none.
private struct HotZonePreview: View {
    let threshold: Double

    var body: some View {
        GeometryReader { geo in
            let band = max(2, CGFloat(threshold) / Defaults.hotZoneRange.upperBound * geo.size.width * 0.18)
            ZStack(alignment: .topLeading) {
                Color.primary.opacity(0.07)
                Rectangle()
                    .fill(Color.accentColor.opacity(0.55))
                    .frame(width: band, height: geo.size.height)
                Rectangle()
                    .fill(Color.accentColor.opacity(0.55))
                    .frame(width: band, height: geo.size.height)
                    .offset(x: geo.size.width - band)
                Rectangle()
                    .fill(Color.accentColor.opacity(0.55))
                    .frame(width: geo.size.width, height: band)
            }
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 5, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
            )
        }
        .animation(Theme.Motion.snappy, value: threshold)
        .accessibilityHidden(true)
    }
}

/// A little screen tiled "Main + 2" with the chosen window gap, scaled down.
/// At zero gap the windows still show a hairline so they read as separate.
private struct GapPreview: View {
    let gap: Double

    var body: some View {
        let g = CGFloat(gap) / Defaults.windowGapRange.upperBound * 6
        let spacing = max(g, 1)
        let tileRadius = max(1.5, 5 - g)
        HStack(spacing: spacing) {
            tile(tileRadius)
            VStack(spacing: spacing) {
                tile(tileRadius)
                tile(tileRadius)
            }
        }
        .padding(g)
        .background(Color.primary.opacity(0.07))
        .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.12), lineWidth: 0.5)
        )
        .animation(Theme.Motion.snappy, value: gap)
        .accessibilityHidden(true)
    }

    private func tile(_ radius: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: radius, style: .continuous)
            .fill(Color.accentColor.opacity(0.55))
    }
}

private extension ClosedRange where Bound == CGFloat {
    var asDoubles: ClosedRange<Double> { Double(lowerBound)...Double(upperBound) }
}

// MARK: - Shortcuts

private struct ShortcutsPane: View {
    /// Bumped after "Restore Defaults" so every recorder rebuilds with the
    /// restored values.
    @State private var resetToken = UUID()

    var body: some View {
        FormPage(title: "Shortcuts", subtitle: "Click a shortcut, then press the keys you want. Delete clears it.") {
            ForEach(HotkeyGroup.allCases, id: \.self) { group in
                let actions = HotkeyAction.allCases.filter { $0.group == group }
                if !actions.isEmpty {
                    Section(group.title) {
                        ForEach(actions, id: \.self) { ShortcutRow(action: $0) }
                    }
                }
            }
            Section {
                HStack {
                    Text("Changed your mind?")
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Restore Defaults") {
                        HotkeyManager.resetAllToDefaults()
                        resetToken = UUID()
                    }
                }
            }
        }
        .id(resetToken)
    }
}

private struct ShortcutRow: View {
    let action: HotkeyAction

    var body: some View {
        HStack(spacing: 12) {
            Group {
                if let rect = action.regionUnitRect {
                    RegionGlyph(unitRect: rect)
                } else {
                    Image(systemName: action.symbolName)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.accentColor)
                }
            }
            .frame(width: 30, height: 19)
            Text(action.displayName)
            Spacer()
            KeyboardShortcuts.Recorder(for: action.shortcutName)
        }
    }
}

// MARK: - Layouts

/// What the layout editor sheet is opened for.
enum LayoutEditorRequest: Identifiable {
    case new
    case edit(CustomLayout)
    case duplicate(AnyLayoutTemplate)

    var id: String {
        switch self {
        case .new:                return "new"
        case .edit(let layout):   return "edit-\(layout.id)"
        case .duplicate(let l):   return "duplicate-\(l.id)"
        }
    }
}

private struct LayoutsPane: View {
    @State private var customLayouts: [CustomLayout] = Defaults.customLayouts
    @State private var editorRequest: LayoutEditorRequest?

    private let columns = [GridItem(.adaptive(minimum: 150, maximum: 190), spacing: 14)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                PaneHeader(title: "Layouts",
                           subtitle: "Design your own, or start from a built-in layout and change it.")

                VStack(alignment: .leading, spacing: 10) {
                    Eyebrow(text: "Your layouts")
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
                        NewLayoutCard { editorRequest = .new }
                        ForEach(customLayouts) { layout in
                            SettingsLayoutCard(
                                layout: AnyLayoutTemplate(layout),
                                onEdit: { editorRequest = .edit(layout) },
                                onDuplicate: { editorRequest = .duplicate(AnyLayoutTemplate(layout)) },
                                onDelete: { delete(layout) }
                            )
                        }
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Eyebrow(text: "Built-in")
                    LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
                        ForEach(builtInLayouts) { layout in
                            SettingsLayoutCard(
                                layout: layout,
                                onEdit: nil,
                                onDuplicate: { editorRequest = .duplicate(layout) },
                                onDelete: nil
                            )
                        }
                    }
                }
            }
            .padding(.horizontal, 30)
            .padding(.top, 40)
            .padding(.bottom, 30)
        }
        .sheet(item: $editorRequest) { request in
            CustomLayoutEditor(request: request) { save($0) }
        }
        .onAppear { customLayouts = Defaults.customLayouts }
    }

    private func save(_ layout: CustomLayout) {
        if let idx = customLayouts.firstIndex(where: { $0.id == layout.id }) {
            customLayouts[idx] = layout
        } else {
            customLayouts.append(layout)
        }
        Defaults.customLayouts = customLayouts
    }

    private func delete(_ layout: CustomLayout) {
        withAnimation(Theme.Motion.snappy) {
            customLayouts.removeAll { $0.id == layout.id }
        }
        Defaults.customLayouts = customLayouts
    }
}

/// A layout card. Custom layouts (with `onEdit`) open on double-click and
/// have Edit / Duplicate / Delete; built-ins offer "Customize", which opens a
/// copy in the editor.
private struct SettingsLayoutCard: View {
    let layout: AnyLayoutTemplate
    let onEdit: (() -> Void)?
    let onDuplicate: () -> Void
    let onDelete: (() -> Void)?

    @State private var hovering = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LayoutGlyph(zones: layout.zones, isActive: hovering)
                .aspectRatio(16.0 / 10.0, contentMode: .fit)
            HStack(spacing: 6) {
                Text(layout.name)
                    .font(Theme.Typeface.label)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if onEdit != nil {
                    Menu {
                        menuItems
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .foregroundStyle(.secondary)
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .fixedSize()
                    .help("More")
                } else {
                    Button("Customize", action: onDuplicate)
                        .buttonStyle(.plain)
                        .font(Theme.Typeface.micro)
                        .foregroundStyle(Color.accentColor)
                        .opacity(hovering ? 1 : 0)
                }
            }
            .frame(height: 18)
        }
        .padding(8)
        .cardSurface(highlighted: hovering, radius: 12)
        .contentShape(Rectangle())
        .onHover { hovering = $0 }
        .animation(Theme.Motion.hover, value: hovering)
        .onTapGesture(count: 2) { (onEdit ?? onDuplicate)() }
        .contextMenu { menuItems }
    }

    @ViewBuilder private var menuItems: some View {
        if let onEdit {
            Button("Edit…", action: onEdit)
            Button("Duplicate", action: onDuplicate)
            if let onDelete {
                Divider()
                Button("Delete", role: .destructive, action: onDelete)
            }
        } else {
            Button("Customize a Copy…", action: onDuplicate)
        }
    }
}

private struct NewLayoutCard: View {
    let action: () -> Void
    @State private var hovering = false

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 8) {
                ZStack {
                    RoundedRectangle(cornerRadius: Theme.Radius.zone, style: .continuous)
                        .strokeBorder(Color.accentColor.opacity(hovering ? 0.8 : 0.45),
                                      style: StrokeStyle(lineWidth: 1, dash: [4, 3]))
                    Image(systemName: "plus")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(Color.accentColor)
                }
                .aspectRatio(16.0 / 10.0, contentMode: .fit)
                Text("New Layout")
                    .font(Theme.Typeface.label)
                    .foregroundStyle(Color.accentColor)
                    .frame(height: 18)
            }
            .padding(8)
            .cardSurface(highlighted: hovering, radius: 12)
        }
        .buttonStyle(PressableStyle())
        .onHover { hovering = $0 }
        .animation(Theme.Motion.hover, value: hovering)
    }
}

// MARK: - About

private struct AboutPane: View {
    private let featured: [HotkeyAction] = [.snapLeft, .snapRight, .snapFull, .openPicker, .unsnap, .restoreGroup]

    var body: some View {
        ScrollView {
            VStack(spacing: 18) {
                LayoutDemoView()
                    .frame(width: 400)
                    .shadow(color: .black.opacity(0.18), radius: 18, y: 8)
                    .padding(.top, 44)

                VStack(spacing: 4) {
                    Text("Slab")
                        .font(Theme.Typeface.display)
                    Text("Snap layouts for your Mac · Version \(AppInfo.version)")
                        .foregroundStyle(.secondary)
                }

                HStack(spacing: 10) {
                    Button {
                        NSWorkspace.shared.open(AppInfo.repositoryURL)
                    } label: {
                        Label("View on GitHub", systemImage: "arrow.up.right.square")
                    }
                    Button {
                        OnboardingController.show()
                    } label: {
                        Label("Welcome Guide", systemImage: "sparkles")
                    }
                }

                VStack(alignment: .leading, spacing: 10) {
                    Eyebrow(text: "Handy shortcuts")
                    LazyVGrid(columns: [GridItem(.flexible(), spacing: 18), GridItem(.flexible(), spacing: 18)],
                              alignment: .leading, spacing: 10) {
                        ForEach(featured, id: \.self) { action in
                            HStack(spacing: 10) {
                                Group {
                                    if let rect = action.regionUnitRect {
                                        RegionGlyph(unitRect: rect)
                                    } else {
                                        Image(systemName: action.symbolName)
                                            .font(.system(size: 12, weight: .medium))
                                            .foregroundStyle(Color.accentColor)
                                    }
                                }
                                .frame(width: 26, height: 16)
                                Text(action.displayName)
                                    .font(Theme.Typeface.label)
                                    .lineLimit(1)
                                Spacer(minLength: 4)
                                KeyCap(text: action.shortcutDescription ?? "—")
                            }
                        }
                    }
                }
                .padding(16)
                .cardSurface(highlighted: false, radius: 14)
                .frame(maxWidth: 520)

                if let copyright = AppInfo.copyright {
                    Text(copyright)
                        .font(Theme.Typeface.caption)
                        .foregroundStyle(.tertiary)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.horizontal, 30)
            .padding(.bottom, 30)
        }
    }
}

// MARK: - App info

enum AppInfo {
    static var version: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0"
    }

    static var copyright: String? {
        Bundle.main.object(forInfoDictionaryKey: "NSHumanReadableCopyright") as? String
    }

    static let repositoryURL = URL(string: "https://github.com/anthonyych4n/slab")!
}
