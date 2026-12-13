import SwiftUI
import TappyCore

/// A round keycap showing the shape fitted on a Tappy button.
struct KeycapView: View {
    let label: ButtonLabel?
    var size: CGFloat = 34

    var body: some View {
        ZStack {
            Circle()
                .fill(.background)
                .shadow(color: .black.opacity(0.18), radius: 1, y: 1)
            Circle()
                .strokeBorder(.quaternary, lineWidth: 1)
            if let label {
                Image(systemName: label.symbolName)
                    .font(.system(size: size * 0.4, weight: .semibold))
                    .foregroundStyle(.primary)
            } else {
                Image(systemName: "questionmark")
                    .font(.system(size: size * 0.36, weight: .medium))
                    .foregroundStyle(.tertiary)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(label.map { "\($0.name) keycap" } ?? "No keycap chosen")
    }
}

extension ButtonLabel {
    var symbolName: String {
        switch self {
        case .cross: return "xmark"
        case .circle: return "circle"
        case .heart: return "heart.fill"
        case .coffee: return "cup.and.saucer.fill"
        }
    }

    var name: String {
        switch self {
        case .cross: return "Cross"
        case .circle: return "Circle"
        case .heart: return "Heart"
        case .coffee: return "Coffee"
        }
    }
}

/// A key-shaped pill, like the shortcut glyphs in macOS menus.
struct KeyPill: View {
    let text: String
    var highlighted = false

    var body: some View {
        Text(text)
            .font(.system(.body, design: .rounded).weight(.medium))
            .monospacedDigit()
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(highlighted ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.07))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(highlighted ? Color.accentColor : Color.primary.opacity(0.12), lineWidth: 1)
            )
    }
}

/// Small coloured dot + text describing the Tappy's state.
struct StatusBadge: View {
    @ObservedObject var state: AppState

    var color: Color {
        switch state.status {
        case .connected(seized: true): return .green
        case .connected(seized: false), .permissionMissing: return .orange
        case .notFound: return .secondary
        }
    }

    var body: some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 8, height: 8)
            Text(state.statusTitle)
        }
    }
}

extension Action {
    /// Short label for an action, given the button it belongs to.
    func summary(for button: ButtonID) -> String {
        switch self {
        case .original: return "Original (\(button.displayName))"
        case .none: return "Do Nothing"
        case .keyCombo(let combo): return combo.displayString
        case .media(let key): return key.title
        }
    }
}

extension ButtonID {
    func title(label: ButtonLabel?) -> String {
        if let label { return "\(label.name) Button" }
        return displayName
    }
}
