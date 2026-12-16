import SwiftUI
import Cocoa

// MARK: - Root

struct LayoutPickerRootView: View {
    @ObservedObject var model: LayoutPickerModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.6)
            ZStack {
                switch model.step {
                case .chooseLayout:
                    LayoutGridStep(model: model)
                        .transition(.offset(x: -28).combined(with: .opacity))
                case .arrange:
                    if let layout = model.layout {
                        ArrangeStep(model: model, layout: layout)
                            .transition(.offset(x: 28).combined(with: .opacity))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .clipped()
            Divider().opacity(0.6)
            footer
        }
        .frame(width: LayoutPickerWindow.size.width, height: LayoutPickerWindow.size.height)
        .glassPanel()
    }

    private var header: some View {
        HStack(spacing: Theme.Space.m) {
            ZStack {
                if model.step == .arrange {
                    Button(action: model.back) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 12, weight: .semibold))
                            .frame(width: 26, height: 26)
                            .background(Circle().fill(Color.primary.opacity(0.07)))
                    }
                    .buttonStyle(PressableStyle())
                    .help("Back to layouts")
                    .accessibilityLabel("Back to layouts")
                    .transition(.opacity)
                } else {
                    SlabMark(size: 26)
                        .transition(.opacity)
                }
            }
            .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 1) {
                Text(model.step == .arrange ? (model.layout?.name ?? "") : "Layouts")
                    .font(Theme.Typeface.title)
                Text(model.step == .arrange
                     ? "Click a zone, then a window. Or press 1–9."
                     : "Pick a layout, then place your windows.")
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            PanelCloseButton { model.onClose() }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var footer: some View {
        HStack(spacing: Theme.Space.l) {
            switch model.step {
            case .chooseLayout:
                KeyHint(keys: ["←→↑↓"], label: "Move")
                KeyHint(keys: ["⏎"], label: "Choose")
                KeyHint(keys: ["1–9"], label: "Quick pick")
                KeyHint(keys: ["esc"], label: "Close")
            case .arrange:
                KeyHint(keys: ["⇥"], label: "Next zone")
                KeyHint(keys: ["1–9"], label: "Assign window")
                KeyHint(keys: ["esc"], label: "Back")
            }
            Spacer()
            if model.step == .arrange {
                Button(action: model.apply) {
                    HStack(spacing: 6) {
                        Text(applyTitle)
                        Text("⏎").opacity(0.7)
                    }
                    .frame(minWidth: 120)
                }
                .buttonStyle(.borderedProminent)
                .disabled(model.assignments.isEmpty)
            }
        }
        .padding(.horizontal, 16)
        .frame(height: 46)
    }

    private var applyTitle: String {
        let n = model.assignments.count
        return n == 1 ? "Snap 1 Window" : "Snap \(n) Windows"
    }
}

// MARK: - Step 1: choose a layout

private struct LayoutGridStep: View {
    @ObservedObject var model: LayoutPickerModel

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: LayoutPickerModel.columns)

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVGrid(columns: columns, alignment: .leading, spacing: 10) {
                    Section {
                        ForEach(0..<model.builtIn.count, id: \.self) { tile($0) }
                    } header: {
                        sectionHeader("Built-in")
                    }
                    if !model.custom.isEmpty {
                        Section {
                            ForEach(model.builtIn.count..<model.layouts.count, id: \.self) { tile($0) }
                        } header: {
                            sectionHeader("Your layouts")
                        }
                    }
                }
                .padding(16)
            }
            .onChange(of: model.highlighted) { index in
                withAnimation(Theme.Motion.snappy) { proxy.scrollTo(index) }
            }
        }
    }

    private func sectionHeader(_ title: String) -> some View {
        Eyebrow(text: title)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 2)
    }

    private func tile(_ index: Int) -> some View {
        LayoutTile(layout: model.layouts[index],
                   number: index < 9 ? index + 1 : nil,
                   isHighlighted: model.highlighted == index)
            .id(index)
            .onHover { if $0 { model.highlighted = index } }
            .onTapGesture { model.choose(index) }
    }
}

private struct LayoutTile: View {
    let layout: AnyLayoutTemplate
    let number: Int?
    let isHighlighted: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            LayoutGlyph(zones: layout.zones, isActive: isHighlighted)
                .aspectRatio(16.0 / 10.0, contentMode: .fit)
            HStack(spacing: 6) {
                Text(layout.name)
                    .font(Theme.Typeface.label)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if let number {
                    KeyCap(text: "\(number)")
                }
            }
        }
        // 8 pt padding around 4 pt zones → 12 pt card radius (concentric).
        .padding(8)
        .cardSurface(highlighted: isHighlighted, radius: 12)
        .contentShape(Rectangle())
        .animation(Theme.Motion.hover, value: isHighlighted)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(layout.name)
        .accessibilityAddTraits(.isButton)
    }
}

// MARK: - Step 2: arrange windows

private struct ArrangeStep: View {
    @ObservedObject var model: LayoutPickerModel
    let layout: AnyLayoutTemplate

    var body: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: Theme.Space.m) {
                Eyebrow(text: "Your screen")
                screen
                Spacer(minLength: 0)
            }
            .padding(16)
            .frame(maxWidth: .infinity)

            Divider().opacity(0.6)

            WindowList(model: model)
                .frame(width: 260)
        }
    }

    /// The layout at screen proportions. Each zone shows who's going there;
    /// the active zone is lit.
    private var screen: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.primary.opacity(0.05))
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.primary.opacity(0.08), lineWidth: 0.5)
                )
            LayoutGlyph(zones: layout.zones,
                        highlightedZone: model.activeZoneID,
                        filledZones: Set(model.assignments.keys),
                        gap: 6,
                        radius: 8) { zone, rect in
                ZoneAssignment(window: model.assignments[zone.id],
                               zone: zone,
                               isActive: model.activeZoneID == zone.id,
                               size: rect.size)
                    .contentShape(Rectangle())
                    .onTapGesture { model.selectZone(zone.id) }
            }
            // 6 pt padding around 8 pt zones → 14 pt screen radius.
            .padding(6)
        }
        .aspectRatio(16.0 / 10.0, contentMode: .fit)
    }
}

private struct ZoneAssignment: View {
    let window: WindowInfo?
    let zone: LayoutZone
    let isActive: Bool
    let size: CGSize

    var body: some View {
        let compact = size.height < 70 || size.width < 90
        VStack(spacing: compact ? 3 : 6) {
            if let window {
                AppIconView(icon: window.appIcon, size: compact ? 18 : min(34, size.height * 0.32))
                    .shadow(color: .black.opacity(0.15), radius: 2, y: 1)
                if size.height >= 44 {
                    Text(window.appName)
                        .font(.system(size: compact ? 10 : 11, weight: .semibold))
                        .lineLimit(1)
                }
            } else {
                Image(systemName: "plus")
                    .font(.system(size: compact ? 10 : 13, weight: .semibold))
                    .opacity(0.75)
                if !compact {
                    Text(zone.label)
                        .font(.system(size: 10, weight: .medium))
                        .lineLimit(1)
                }
            }
        }
        .foregroundStyle(isActive ? Color.white : (window == nil ? Color.secondary : Color.primary))
        .padding(4)
        .frame(width: size.width, height: size.height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(window.map { "\(zone.label): \($0.appName)" } ?? "\(zone.label): empty")
        .accessibilityAddTraits(.isButton)
    }
}

private struct WindowList: View {
    @ObservedObject var model: LayoutPickerModel

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Space.s) {
            HStack(spacing: 4) {
                Eyebrow(text: "Open windows")
                Spacer()
                if let zone = model.activeZone {
                    Text("to \(zone.label)")
                        .font(Theme.Typeface.caption)
                        .foregroundStyle(Color.accentColor)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 16)

            if model.windows.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "macwindow.on.rectangle")
                        .font(.system(size: 22))
                        .foregroundStyle(.tertiary)
                    Text("No other windows are open.")
                        .font(Theme.Typeface.caption)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    LazyVStack(spacing: 2) {
                        ForEach(Array(model.windows.enumerated()), id: \.element.id) { index, window in
                            WindowRow(window: window,
                                      number: index < 9 ? index + 1 : nil,
                                      zoneLabel: model.zoneLabel(for: window)) {
                                model.assign(window)
                            }
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
                }
            }
        }
    }
}

private struct WindowRow: View {
    let window: WindowInfo
    let number: Int?
    let zoneLabel: String?
    let onSelect: () -> Void

    @State private var hovering = false

    var body: some View {
        Button(action: onSelect) {
            HStack(spacing: 10) {
                AppIconView(icon: window.appIcon, size: 24)
                VStack(alignment: .leading, spacing: 1) {
                    Text(window.appName)
                        .font(.system(size: 12, weight: .medium))
                        .lineLimit(1)
                    if !window.windowTitle.isEmpty && window.windowTitle != window.appName {
                        Text(window.windowTitle)
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
                Spacer(minLength: 4)
                if let zoneLabel {
                    Text(zoneLabel)
                        .font(Theme.Typeface.micro)
                        .foregroundStyle(Color.accentColor)
                        .lineLimit(1)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(Color.accentColor.opacity(0.12)))
                }
                if let number {
                    KeyCap(text: "\(number)")
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
                    .fill(Color.primary.opacity(hovering ? 0.07 : 0))
            )
        }
        .buttonStyle(PressableStyle())
        .onHover { hovering = $0 }
        .animation(Theme.Motion.hover, value: hovering)
    }
}
