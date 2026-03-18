import SwiftUI

// MARK: - Colors

extension Color {
    static let nudgePrimary = Color(red: 0/255, green: 134/255, blue: 227/255)     // #0086E3
    static let nudgeBackground = Color(red: 37/255, green: 37/255, blue: 35/255)   // #252523
    static let nudgeSurface = Color(red: 47/255, green: 47/255, blue: 45/255)      // #2F2F2D
    static let nudgeBorder = Color(white: 1, opacity: 0.08)
    static let nudgeSecondary = Color(white: 1, opacity: 0.6)
    static let nudgeTertiary = Color(white: 1, opacity: 0.35)
    static let nudgeAccent = Color(red: 232/255, green: 112/255, blue: 78/255)     // #E8704E
}

// MARK: - Typography

struct NudgeFont {
    static func largeTitle() -> Font { .system(size: 26, weight: .bold) }
    static func title() -> Font { .system(size: 20, weight: .semibold) }
    static func headline() -> Font { .system(size: 14, weight: .semibold) }
    static func body() -> Font { .system(size: 13) }
    static func callout() -> Font { .system(size: 12) }
    static func caption() -> Font { .system(size: 11) }
}

// MARK: - Button Styles

struct NudgePressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

// MARK: - View Modifiers

extension View {
    func nudgeCard() -> some View {
        self
            .background(Color.nudgeSurface)
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.nudgeBorder, lineWidth: 1)
            )
    }
}
