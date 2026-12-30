import AppKit
import SwiftUI
import SwitcherCore

/// Shared presentation tokens. Native semantic colors preserve contrast in both appearances.
enum SwitcherDesign {
    static let width: CGFloat = 400
    static let inset: CGFloat = 16
    static let radius: CGFloat = 10
    static let canvas = Color(nsColor: .windowBackgroundColor)
    static let border = Color.primary.opacity(0.08)
    static let accent = Color(
        nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? NSColor(srgbRed: 0.57, green: 0.73, blue: 0.72, alpha: 1)
                : NSColor(srgbRed: 30 / 255, green: 92 / 255, blue: 94 / 255, alpha: 1)
        })
    static let warning = Color(
        nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
                ? .systemOrange : NSColor(srgbRed: 217 / 255, green: 119 / 255, blue: 6 / 255, alpha: 1)
        })
    static let title = Font.system(size: 15, weight: .semibold)
    static let body = Font.system(size: 12)
    static let caption = Font.system(size: 11)

    static func motion(reduceMotion: Bool) -> Animation? {
        reduceMotion ? nil : .easeInOut(duration: 0.16)
    }
}

struct SurfaceCard: ViewModifier {
    var selected = false
    var hovering = false
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let opacity = scheme == .dark ? (selected ? 0.20 : 0.07) : (selected ? 1 : 0.52)
        content.background {
            RoundedRectangle(cornerRadius: SwitcherDesign.radius)
                .fill(.white.opacity(min(1, opacity + (hovering ? 0.11 : 0))))
                .shadow(color: .black.opacity(selected ? 0.06 : 0.04), radius: selected ? 2 : 3, y: 1)
        }
    }
}

struct AccountAvatar: View {
    let initials: String
    let selected: Bool

    var body: some View {
        Text(verbatim: initials)
            .font(.system(size: 11, weight: .semibold))
            .lineLimit(1)
            .foregroundStyle(.secondary)
            .frame(width: 28, height: 28)
            .background(Color.primary.opacity(0.065), in: RoundedRectangle(cornerRadius: 8))
            .overlay(alignment: .bottomTrailing) {
                if selected {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(SwitcherDesign.accent)
                        .background(SwitcherDesign.canvas, in: Circle())
                        .offset(x: 2, y: 2)
                }
            }
            .accessibilityHidden(true)
    }
}

struct StatusBadge: View {
    let title: String
    var color = SwitcherDesign.accent

    var body: some View {
        Text(title)
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(color)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(color.opacity(0.12), in: Capsule())
            .fixedSize()
    }
}

struct Hairline: View {
    var body: some View {
        Rectangle().fill(Color(nsColor: .separatorColor)).frame(height: 0.5)
    }
}

struct APIFieldStyle: ViewModifier {
    @FocusState private var focused: Bool

    func body(content: Content) -> some View {
        content
            .textFieldStyle(.plain)
            .focused($focused)
            .padding(.horizontal, 8)
            .frame(minHeight: 24)
            .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 5))
            .overlay {
                RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(
                        focused ? Color(nsColor: .keyboardFocusIndicatorColor) : SwitcherDesign.border,
                        lineWidth: focused ? 2 : 1
                    )
                    .allowsHitTesting(false)
            }
    }
}

struct QuietButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewState private var hovering = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(isEnabled ? Color.primary : Color.secondary)
            .background(
                Color.primary.opacity(
                    isEnabled ? (configuration.isPressed ? 0.11 : hovering ? 0.06 : 0) : 0),
                in: RoundedRectangle(cornerRadius: 7)
            )
            .contentShape(RoundedRectangle(cornerRadius: 7))
            .onHover { hovering = $0 }
            .animation(SwitcherDesign.motion(reduceMotion: reduceMotion), value: hovering)
            .animation(SwitcherDesign.motion(reduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

struct FormField<Content: View>: View {
    let model: AppModel
    let key: String
    @ViewBuilder let content: () -> Content

    static func labelWidth(for language: AppLanguage) -> CGFloat {
        L10n.resolvedLanguage(language) == .simplifiedChinese ? 64 : 110
    }

    var body: some View {
        HStack(spacing: 8) {
            Text(model.text(key))
                .foregroundStyle(.secondary)
                .frame(width: Self.labelWidth(for: model.settings.language), alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
            content()
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
        .frame(minHeight: 32)
    }
}

struct FieldGroup<Fields: View>: View {
    @ViewBuilder let fields: () -> Fields

    var body: some View {
        VStack(spacing: 2, content: fields)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .modifier(SurfaceCard())
            .tint(nil)
            .accentColor(nil)
    }
}

struct StatusNotice: View {
    let text: String
    var symbol = "arrow.triangle.branch"

    var body: some View {
        Label(text, systemImage: symbol)
            .font(SwitcherDesign.caption)
            .foregroundStyle(.secondary)
            .lineLimit(2)
            .help(text)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, SwitcherDesign.inset)
            .padding(.vertical, 8)
    }
}
