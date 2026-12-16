import SwiftUI

struct AboutPane: View {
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

                aboutActions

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

    private var aboutActions: some View {
        HStack(spacing: 10) {
            Button {
                NSWorkspace.shared.open(AppInfo.repositoryURL)
            } label: {
                Label("View on GitHub", systemImage: "arrow.up.right.square")
            }
            Link(destination: AppInfo.privacyURL) {
                Label("Privacy Policy", systemImage: "hand.raised")
            }
            Button {
                OnboardingController.show()
            } label: {
                Label("Welcome Guide", systemImage: "sparkles")
            }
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

    static let privacyURL = URL(string: "https://anthonyych4n.github.io/slab/privacy/")!
    static let repositoryURL = URL(string: "https://github.com/anthonyych4n/slab")!
}
