import SwiftUI

enum ClockdTheme {
    static let obsidian = Color(red: 11 / 255, green: 11 / 255, blue: 12 / 255)
    static let surface = Color(red: 21 / 255, green: 21 / 255, blue: 23 / 255)
    static let hairline = Color.white.opacity(0.08)
    static let textPrimary = Color(red: 245 / 255, green: 245 / 255, blue: 245 / 255)
    static let textSecondary = Color(red: 156 / 255, green: 163 / 255, blue: 175 / 255)
    static let amber = Color(red: 242 / 255, green: 201 / 255, blue: 76 / 255)
    static let amberDeep = Color(red: 229 / 255, green: 184 / 255, blue: 59 / 255)
    static let danger = Color(red: 239 / 255, green: 68 / 255, blue: 68 / 255)
}

struct ClockdCardModifier: ViewModifier {
    var highlighted: Bool = false

    func body(content: Content) -> some View {
        content
            .padding(14)
            .background(ClockdTheme.surface)
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(
                        highlighted ? ClockdTheme.amber.opacity(0.45) : ClockdTheme.hairline,
                        lineWidth: 1
                    )
            )
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }
}

extension View {
    func clockdCard(highlighted: Bool = false) -> some View {
        modifier(ClockdCardModifier(highlighted: highlighted))
    }
}
