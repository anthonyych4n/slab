import SwiftUI

// MARK: - Editor sheet

/// Sheet for creating or changing a custom layout. Three parts:
///   • Canvas: drag zones to move them, drag a corner to resize. Edges are
///     magnetic: they catch on halves, thirds, quarters, fifths and on the
///     other zones' edges. Hold ⌥ to drag freely.
///   • Inspector: the zone list, plus exact Left / Top / Width / Height
///     percentages for the selected zone.
///   • Toolbar: add, split and delete zones.
/// Canvas and inspector share state, so you can drag roughly and then type
/// exact values.
struct CustomLayoutEditor: View {
    let request: LayoutEditorRequest
    let onSave: (CustomLayout) -> Void

    @Environment(\.dismiss) private var dismiss

    @State private var layoutID = UUID().uuidString
    @State private var name = "Custom Layout"
    @State private var zones: [EditableZone] = []
    @State private var selectedZoneID: UUID?
    @State private var isDragging = false
    @State private var didBootstrap = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            HStack(spacing: 0) {
                canvasPanel
                Divider()
                inspector
                    .frame(width: 256)
            }
            Divider()
            toolbar
        }
        .frame(width: 840, height: 570)
        .onAppear(perform: bootstrap)
    }

    // MARK: Bootstrap

    private func bootstrap() {
        guard !didBootstrap else { return }
        didBootstrap = true
        switch request {
        case .new:
            // Start from halves: people iterate from a working layout more
            // happily than from an empty screen.
            zones = [
                EditableZone(label: "Left",  unitRect: CGRect(x: 0,   y: 0, width: 0.5, height: 1)),
                EditableZone(label: "Right", unitRect: CGRect(x: 0.5, y: 0, width: 0.5, height: 1))
            ]
        case .edit(let layout):
            layoutID = layout.id
            name = layout.name
            zones = layout.zones.map(EditableZone.init(from:))
        case .duplicate(let template):
            name = "\(template.name) Copy"
            zones = template.zones.map(EditableZone.init(from:))
        }
        selectedZoneID = zones.first?.id
    }

    private var subtitle: String {
        switch request {
        case .new:                  return "New layout"
        case .edit:                 return "Editing layout"
        case .duplicate(let source): return "Copy of \(source.name)"
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 12) {
            LayoutGlyph(zones: zones.map { $0.toLayoutZone() }, isActive: true, gap: 2, radius: 2.5)
                .frame(width: 46, height: 29)
            VStack(alignment: .leading, spacing: 1) {
                TextField("Layout name", text: $name)
                    .textFieldStyle(.plain)
                    .font(.system(size: 17, weight: .semibold))
                Text(subtitle)
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Menu {
                ForEach(builtInLayouts) { layout in
                    Button(layout.name) { applyTemplate(layout) }
                }
            } label: {
                Label("Start From", systemImage: "square.on.square")
            }
            .fixedSize()
            .help("Replace the zones with a built-in layout")
            Button("Cancel") { dismiss() }
                .keyboardShortcut(.cancelAction)
            Button("Save") { save() }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(zones.isEmpty || name.trimmingCharacters(in: .whitespaces).isEmpty)
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 12)
    }

    // MARK: Canvas

    private var canvasPanel: some View {
        GeometryReader { geo in
            // Fixed 16:10 mock display rather than the real screen size, so
            // the editor reads the same on any monitor.
            let canvas = aspectFitRect(in: geo.size, aspect: 16.0 / 10.0)
            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.primary.opacity(0.05))
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.10), lineWidth: 0.5)
                    )
                    .frame(width: canvas.width, height: canvas.height)
                    .offset(x: canvas.minX, y: canvas.minY)
                    // Tap on empty canvas deselects.
                    .onTapGesture { selectedZoneID = nil }

                GuideLines(canvas: canvas, emphasized: isDragging)

                ForEach($zones) { $zone in
                    ZoneCanvasView(
                        zone: $zone,
                        canvas: canvas,
                        isSelected: zone.id == selectedZoneID,
                        magnets: magnets(excluding: zone.id),
                        isDragging: $isDragging,
                        onSelect: { selectedZoneID = zone.id }
                    )
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(Theme.Motion.hover, value: isDragging)
    }

    /// Edges a dragged zone can catch on: common fractions plus every other
    /// zone's edges, so neighbours line up without pixel-hunting.
    private func magnets(excluding id: UUID) -> Magnets {
        let fractions: [CGFloat] = [0, 0.2, 0.25, 0.3, 1.0 / 3, 0.4, 0.5, 0.6, 2.0 / 3, 0.7, 0.75, 0.8, 1]
        var xs = fractions, ys = fractions
        for other in zones where other.id != id {
            xs += [other.unitRect.minX, other.unitRect.maxX]
            ys += [other.unitRect.minY, other.unitRect.maxY]
        }
        return Magnets(xs: xs, ys: ys)
    }

    /// Fit a target aspect inside available size, returning the framed rect.
    private func aspectFitRect(in size: CGSize, aspect: CGFloat) -> CGRect {
        guard size.width > 0, size.height > 0 else { return .zero }
        let availableAspect = size.width / size.height
        if availableAspect > aspect {
            let h = size.height
            let w = h * aspect
            return CGRect(x: (size.width - w) / 2, y: 0, width: w, height: h)
        } else {
            let w = size.width
            let h = w / aspect
            return CGRect(x: 0, y: (size.height - h) / 2, width: w, height: h)
        }
    }

    // MARK: Inspector

    private var inspector: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Eyebrow(text: "Zones")
                Spacer()
                Text("\(zones.count)")
                    .font(Theme.Typeface.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 8)

            ScrollView {
                VStack(spacing: 2) {
                    ForEach(zones) { zone in
                        zoneListRow(zone)
                    }
                }
                .padding(.horizontal, 8)
            }
            .frame(maxHeight: 170)

            Divider().padding(.vertical, 10)

            if let idx = zones.firstIndex(where: { $0.id == selectedZoneID }) {
                zoneInspector(boundZone: $zones[idx])
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "cursorarrow.click")
                        .font(.system(size: 20))
                        .foregroundStyle(.tertiary)
                    Text("Select a zone to set its exact size.")
                        .font(Theme.Typeface.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity)
                .padding(.top, 20)
            }
            Spacer(minLength: 0)
        }
    }

    private func zoneListRow(_ zone: EditableZone) -> some View {
        let selected = zone.id == selectedZoneID
        return HStack(spacing: 8) {
            RegionGlyph(unitRect: zone.unitRect)
                .frame(width: 22, height: 14)
            Text(zone.label.isEmpty ? "Untitled" : zone.label)
                .font(.system(size: 12, weight: selected ? .semibold : .regular))
                .lineLimit(1)
            Spacer()
            Text(zone.sizeDescription)
                .font(.system(size: 10))
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: Theme.Radius.row, style: .continuous)
                .fill(selected ? Color.accentColor.opacity(0.14) : Color.clear)
        )
        .contentShape(Rectangle())
        .onTapGesture { selectedZoneID = zone.id }
    }

    private func zoneInspector(boundZone: Binding<EditableZone>) -> some View {
        // Percentages shown directly; clamping happens in EditableZone's
        // setters so users can't type invalid values.
        VStack(alignment: .leading, spacing: 10) {
            Eyebrow(text: "Selected zone")
            VStack(alignment: .leading, spacing: 4) {
                Text("Name").font(Theme.Typeface.caption).foregroundStyle(.secondary)
                TextField("Zone name", text: boundZone.label)
                    .textFieldStyle(.roundedBorder)
            }
            HStack(spacing: 10) {
                percentField("Left", value: boundZone.unitX)
                percentField("Top", value: boundZone.unitTop)
            }
            HStack(spacing: 10) {
                percentField("Width", value: boundZone.unitW)
                percentField("Height", value: boundZone.unitH)
            }
        }
        .padding(.horizontal, 16)
    }

    private func percentField(_ label: String, value: Binding<CGFloat>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(Theme.Typeface.caption).foregroundStyle(.secondary)
            HStack(spacing: 4) {
                TextField("", value: Binding(
                    get: { value.wrappedValue * 100 },
                    set: { value.wrappedValue = clamp01($0 / 100) }
                ), format: .number.precision(.fractionLength(0...2)))
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                Text("%").font(Theme.Typeface.caption).foregroundStyle(.secondary)
            }
        }
    }

    // MARK: Toolbar

    private var toolbar: some View {
        HStack(spacing: 8) {
            Button { addZone() } label: {
                Label("Add Zone", systemImage: "plus.rectangle")
            }
            Button { splitSelected(horizontal: false) } label: {
                Label("Split Left & Right", systemImage: "rectangle.split.2x1")
            }
            .disabled(selectedZoneID == nil)
            Button { splitSelected(horizontal: true) } label: {
                Label("Split Top & Bottom", systemImage: "rectangle.split.1x2")
            }
            .disabled(selectedZoneID == nil)
            Button(role: .destructive) { deleteSelected() } label: {
                Label("Delete", systemImage: "trash")
            }
            .disabled(selectedZoneID == nil || zones.count <= 1)
            Spacer()
            KeyHint(keys: ["⌥"], label: "Drag freely")
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 10)
        .background(.bar)
    }

    // MARK: Actions

    private func applyTemplate(_ layout: AnyLayoutTemplate) {
        withAnimation(Theme.Motion.snappy) {
            zones = layout.zones.map(EditableZone.init(from:))
            selectedZoneID = zones.first?.id
        }
    }

    private func addZone() {
        // A 30% × 30% zone in the middle; drag or type it into place.
        let new = EditableZone(
            label: "Zone \(zones.count + 1)",
            unitRect: CGRect(x: 0.35, y: 0.35, width: 0.3, height: 0.3)
        )
        withAnimation(Theme.Motion.snappy) {
            zones.append(new)
            selectedZoneID = new.id
        }
    }

    private func splitSelected(horizontal: Bool) {
        guard let id = selectedZoneID,
              let idx = zones.firstIndex(where: { $0.id == id }) else { return }
        let zone = zones[idx]
        let r = zone.unitRect
        let first: EditableZone
        let second: EditableZone
        if horizontal {
            // Top and bottom halves (unitRect is Y-up, so "top" has the larger y).
            first  = EditableZone(label: "\(zone.label) Top",
                                  unitRect: CGRect(x: r.minX, y: r.minY + r.height / 2, width: r.width, height: r.height / 2))
            second = EditableZone(label: "\(zone.label) Bottom",
                                  unitRect: CGRect(x: r.minX, y: r.minY, width: r.width, height: r.height / 2))
        } else {
            first  = EditableZone(label: "\(zone.label) Left",
                                  unitRect: CGRect(x: r.minX, y: r.minY, width: r.width / 2, height: r.height))
            second = EditableZone(label: "\(zone.label) Right",
                                  unitRect: CGRect(x: r.minX + r.width / 2, y: r.minY, width: r.width / 2, height: r.height))
        }
        withAnimation(Theme.Motion.snappy) {
            zones.remove(at: idx)
            zones.insert(contentsOf: [first, second], at: idx)
            selectedZoneID = first.id
        }
    }

    private func deleteSelected() {
        guard let id = selectedZoneID,
              let idx = zones.firstIndex(where: { $0.id == id }) else { return }
        withAnimation(Theme.Motion.snappy) {
            zones.remove(at: idx)
            selectedZoneID = zones.first?.id
        }
    }

    private func save() {
        let layout = CustomLayout(
            id: layoutID,
            name: name.trimmingCharacters(in: .whitespaces),
            icon: "rectangle.dashed",
            zones: zones.map { $0.toLayoutZone() }
        )
        onSave(layout)
        dismiss()
    }
}

// MARK: - Editable zone (working model)

/// Mutable working model used by the editor. Converted to `LayoutZone`
/// (which is immutable) on save. Uses individual percentage accessors so
/// the inspector can two-way bind each field independently.
struct EditableZone: Identifiable {
    let id: UUID
    var label: String
    var unitRect: CGRect

    init(id: UUID = UUID(), label: String, unitRect: CGRect) {
        self.id = id
        self.label = label
        self.unitRect = unitRect
    }

    init(from zone: LayoutZone) {
        // Use the saved id only if it parses as a UUID; legacy ids (e.g.
        // "left", "right" from built-in layouts) get a fresh UUID so the
        // editor's internal Identifiable behavior stays consistent.
        self.id = UUID(uuidString: zone.id) ?? UUID()
        self.label = zone.label
        self.unitRect = zone.unitRect
    }

    func toLayoutZone() -> LayoutZone {
        LayoutZone(id: id.uuidString, label: label, unitRect: unitRect)
    }

    /// "50 × 100%"
    var sizeDescription: String {
        "\(Int((unitRect.width * 100).rounded())) × \(Int((unitRect.height * 100).rounded()))%"
    }

    // Two-way accessors so the numeric inspector can edit individual axes.
    var unitX: CGFloat {
        get { unitRect.minX }
        set { unitRect.origin.x = min(clamp01(newValue), max(0, 1 - unitRect.width)) }
    }
    /// Distance from the top of the screen. People think top-down; the model
    /// is Y-up, so this converts both ways.
    var unitTop: CGFloat {
        get { 1 - unitRect.maxY }
        set { unitRect.origin.y = clamp01(1 - clamp01(newValue) - unitRect.height) }
    }
    var unitW: CGFloat {
        get { unitRect.width }
        set { unitRect.size.width = min(clamp01(max(0.05, newValue)), max(0, 1 - unitRect.minX)) }
    }
    var unitH: CGFloat {
        get { unitRect.height }
        set { unitRect.size.height = min(clamp01(max(0.05, newValue)), max(0, 1 - unitRect.minY)) }
    }
}

// MARK: - Magnets

/// Unit-space positions edges snap to while dragging.
struct Magnets {
    let xs: [CGFloat]
    let ys: [CGFloat]

    /// Snap `value` to the nearest target within `threshold`, or leave it.
    static func snap(_ value: CGFloat, to targets: [CGFloat], threshold: CGFloat) -> CGFloat {
        nearestTarget(to: value, in: targets, threshold: threshold) ?? value
    }

    private static func nearestTarget(to value: CGFloat, in targets: [CGFloat], threshold: CGFloat) -> CGFloat? {
        var best: CGFloat?
        var bestDistance = threshold
        for t in targets {
            let d = abs(value - t)
            if d < bestDistance {
                bestDistance = d
                best = t
            }
        }
        return best
    }

    /// The offset that best snaps either edge of a span [lo, hi] (used when
    /// moving a zone: whichever edge is closer to a magnet wins).
    static func offset(lo: CGFloat, hi: CGFloat, targets: [CGFloat], threshold: CGFloat) -> CGFloat {
        let lowOffset = nearestTarget(to: lo, in: targets, threshold: threshold).map { $0 - lo }
        let highOffset = nearestTarget(to: hi, in: targets, threshold: threshold).map { $0 - hi }
        switch (lowOffset, highOffset) {
        case let (low?, high?): return abs(low) <= abs(high) ? low : high
        case let (low?, nil): return low
        case let (nil, high?): return high
        case (nil, nil): return 0
        }
    }

    /// Hold ⌥ to drag without magnets.
    static var enabled: Bool { !NSEvent.modifierFlags.contains(.option) }
}

/// Faint thirds / quarters / halves guides, stronger while dragging.
private struct GuideLines: View {
    let canvas: CGRect
    let emphasized: Bool

    private let fractions: [CGFloat] = [0.25, 1.0 / 3, 0.5, 2.0 / 3, 0.75]

    var body: some View {
        Path { path in
            for f in fractions {
                let x = canvas.minX + f * canvas.width
                path.move(to: CGPoint(x: x, y: canvas.minY + 6))
                path.addLine(to: CGPoint(x: x, y: canvas.maxY - 6))
                let y = canvas.minY + f * canvas.height
                path.move(to: CGPoint(x: canvas.minX + 6, y: y))
                path.addLine(to: CGPoint(x: canvas.maxX - 6, y: y))
            }
        }
        .stroke(Color.primary.opacity(emphasized ? 0.16 : 0.05),
                style: StrokeStyle(lineWidth: 0.5, dash: [3, 3]))
        .allowsHitTesting(false)
    }
}

// MARK: - Canvas zone (with drag-move + corner-resize)

private struct ZoneCanvasView: View {
    @Binding var zone: EditableZone
    let canvas: CGRect
    let isSelected: Bool
    let magnets: Magnets
    @Binding var isDragging: Bool
    let onSelect: () -> Void

    /// Cached unitRect at the start of a gesture so deltas apply against a
    /// stable baseline instead of accumulating.
    @State private var gestureStart: CGRect?

    /// Magnet reach: about 7 points on screen, expressed in unit space.
    private var thresholdX: CGFloat { canvas.width > 0 ? 7 / canvas.width : 0 }
    private var thresholdY: CGFloat { canvas.height > 0 ? 7 / canvas.height : 0 }

    var body: some View {
        // unitRect is Y-up; the canvas is Y-down. Flip when projecting.
        let frame = projected(zone.unitRect, into: canvas).insetBy(dx: 2, dy: 2)
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)

        ZStack {
            shape
                .fill(isSelected ? Color.accentColor : Color.accentColor.opacity(0.20))
                .overlay(
                    shape.strokeBorder(isSelected ? Color.white.opacity(0.35) : Color.accentColor.opacity(0.5),
                                       lineWidth: isSelected ? 1 : 0.75)
                )
                .overlay(
                    shape.fill(LinearGradient(colors: [Color.white.opacity(0.22), Color.white.opacity(0)],
                                              startPoint: .top, endPoint: .center))
                        .opacity(isSelected ? 1 : 0)
                )
            VStack(spacing: 2) {
                Text(zone.label)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                if frame.height > 44 {
                    Text(zone.sizeDescription)
                        .font(.system(size: 10))
                        .monospacedDigit()
                        .opacity(0.75)
                }
            }
            .foregroundStyle(isSelected ? Color.white : Color.primary)
            .padding(.horizontal, 6)
        }
        .frame(width: max(0, frame.width), height: max(0, frame.height))
        .position(x: frame.midX, y: frame.midY)
        .contentShape(Rectangle())
        .onTapGesture { onSelect() }
        .gesture(moveGesture)
        .overlay(alignment: .topLeading) {
            if isSelected {
                // Four corner handles. Each resizes the zone toward the
                // corner it represents.
                ZStack {
                    handle(at: .topLeading,     frame: frame)
                    handle(at: .topTrailing,    frame: frame)
                    handle(at: .bottomLeading,  frame: frame)
                    handle(at: .bottomTrailing, frame: frame)
                }
            }
        }
        .animation(Theme.Motion.hover, value: isSelected)
    }

    private func handle(at corner: Corner, frame: CGRect) -> some View {
        let p = cornerPoint(corner, in: frame)
        return Circle()
            .fill(Color.white)
            .overlay(Circle().strokeBorder(Color.accentColor, lineWidth: 2))
            .frame(width: 12, height: 12)
            .shadow(color: .black.opacity(0.2), radius: 2, y: 1)
            .frame(width: 22, height: 22)   // bigger hit area than the dot
            .contentShape(Circle())
            .position(x: p.x, y: p.y)
            .gesture(resizeGesture(corner: corner))
    }

    // MARK: Gestures

    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                onSelect()
                if gestureStart == nil { gestureStart = zone.unitRect; isDragging = true }
                guard let start = gestureStart, canvas.width > 0, canvas.height > 0 else { return }
                // Translation comes in SwiftUI's Y-down space. Convert to
                // unit deltas, flipping Y for the unitRect's Y-up convention.
                let dx = value.translation.width  / canvas.width
                let dy = -value.translation.height / canvas.height
                var r = start
                r.origin.x = min(max(0, start.origin.x + dx), 1 - r.width)
                r.origin.y = min(max(0, start.origin.y + dy), 1 - r.height)
                if Magnets.enabled {
                    r.origin.x += Magnets.offset(lo: r.minX, hi: r.maxX, targets: magnets.xs, threshold: thresholdX)
                    r.origin.y += Magnets.offset(lo: r.minY, hi: r.maxY, targets: magnets.ys, threshold: thresholdY)
                    r.origin.x = min(max(0, r.origin.x), 1 - r.width)
                    r.origin.y = min(max(0, r.origin.y), 1 - r.height)
                }
                zone.unitRect = r
            }
            .onEnded { _ in
                gestureStart = nil
                isDragging = false
            }
    }

    private func resizeGesture(corner: Corner) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                if gestureStart == nil { gestureStart = zone.unitRect; isDragging = true }
                guard let start = gestureStart, canvas.width > 0, canvas.height > 0 else { return }
                let dx = value.translation.width  / canvas.width
                let dy = -value.translation.height / canvas.height
                let minSize: CGFloat = 0.05
                let magnet = Magnets.enabled

                // Work with edges, then rebuild the rect. Each corner moves
                // two edges; the opposite edges stay put.
                var minX = start.minX, maxX = start.maxX
                var minY = start.minY, maxY = start.maxY
                func snapX(_ v: CGFloat) -> CGFloat { magnet ? Magnets.snap(v, to: magnets.xs, threshold: thresholdX) : v }
                func snapY(_ v: CGFloat) -> CGFloat { magnet ? Magnets.snap(v, to: magnets.ys, threshold: thresholdY) : v }

                switch corner {
                case .topLeading:
                    minX = min(snapX(clamp01(start.minX + dx)), maxX - minSize)
                    maxY = max(snapY(clamp01(start.maxY + dy)), minY + minSize)
                case .topTrailing:
                    maxX = max(snapX(clamp01(start.maxX + dx)), minX + minSize)
                    maxY = max(snapY(clamp01(start.maxY + dy)), minY + minSize)
                case .bottomLeading:
                    minX = min(snapX(clamp01(start.minX + dx)), maxX - minSize)
                    minY = min(snapY(clamp01(start.minY + dy)), maxY - minSize)
                case .bottomTrailing:
                    maxX = max(snapX(clamp01(start.maxX + dx)), minX + minSize)
                    minY = min(snapY(clamp01(start.minY + dy)), maxY - minSize)
                }
                zone.unitRect = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
            }
            .onEnded { _ in
                gestureStart = nil
                isDragging = false
            }
    }

    // MARK: Projection

    /// Map a unitRect (Y-up, 0..1) into the canvas's pixel coordinates
    /// (Y-down). The canvas rect is the actual drawn frame within its
    /// parent GeometryReader.
    private func projected(_ unit: CGRect, into canvas: CGRect) -> CGRect {
        CGRect(
            x: canvas.minX + unit.minX * canvas.width,
            y: canvas.minY + (1 - unit.minY - unit.height) * canvas.height,
            width: unit.width  * canvas.width,
            height: unit.height * canvas.height
        )
    }

    private func cornerPoint(_ corner: Corner, in r: CGRect) -> CGPoint {
        switch corner {
        case .topLeading:     return CGPoint(x: r.minX, y: r.minY)
        case .topTrailing:    return CGPoint(x: r.maxX, y: r.minY)
        case .bottomLeading:  return CGPoint(x: r.minX, y: r.maxY)
        case .bottomTrailing: return CGPoint(x: r.maxX, y: r.maxY)
        }
    }

    private enum Corner { case topLeading, topTrailing, bottomLeading, bottomTrailing }
}

// MARK: - Helpers

private func clamp01(_ v: CGFloat) -> CGFloat { max(0, min(1, v)) }
