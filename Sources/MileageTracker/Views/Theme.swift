import SwiftUI

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

/// Colors from the "2b Ledger" design.
enum Theme {
    static let ink = Color(hex: 0x15171A)
    static let paper = Color(hex: 0xFBFAF7)
    static let muted = Color(hex: 0x6B6F76)
    static let green = Color(hex: 0x1F7A4D)
    static let alert = Color(hex: 0xB23A0B)
    static let chip = Color(hex: 0xEDEAE3)
    static let hairline = Color.black.opacity(0.08)
}

extension View {
    /// White rounded card with a hairline border.
    func card(padding: CGFloat = 14) -> some View {
        self
            .padding(padding)
            .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Theme.hairline, lineWidth: 1)
            )
    }
}

/// Identifiable wrapper so a Drive can drive `.sheet(item:)`.
struct DriveRef: Identifiable {
    let drive: Drive
    var id: UUID { drive.id }
}
