import SwiftUI
import AppKit

public enum ThingsTheme {
    private static func dynamic(light: String, dark: String) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let isDark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            return NSColor(hex: isDark ? dark : light)
        })
    }

    // Surfaces
    public static let sidebarBackground = dynamic(light: "#F4F5F7", dark: "#1E2024")
    public static let canvasBackground = dynamic(light: "#FFFFFF", dark: "#191B1F")
    public static let cardBackground = dynamic(light: "#FFFFFF", dark: "#24272D")
    public static let cardBorder = dynamic(light: "#E5E7EB", dark: "#32363F")
    public static let calendarBoxBackground = dynamic(light: "#F5F6F8", dark: "#23262C")
    public static let sidebarSelection = dynamic(light: "#E3E6EC", dark: "#2E323A")
    public static let sidebarHover = dynamic(light: "#ECEEF2", dark: "#272A31")
    public static let todoSelection = dynamic(light: "#CCE2FA", dark: "#264266")
    public static let todoHover = dynamic(light: "#F6F8FA", dark: "#202329")
    public static let hairline = dynamic(light: "#E5E8EE", dark: "#2D3139")
    public static let tagPillBackground = dynamic(light: "#FFFFFF", dark: "#24272D")
    public static let tagPillBorder = dynamic(light: "#C9CFD8", dark: "#4A515E")
    public static let filterPillActive = dynamic(light: "#8E96A3", dark: "#5F6673")
    public static let filterPillHover = dynamic(light: "#ECEFF3", dark: "#2A2E36")
    public static let dateBadgeBackground = dynamic(light: "#EAECEF", dark: "#2C3038")
    public static let dateBadgeText = dynamic(light: "#69717D", dark: "#AEB5C0")
    public static let popoverBackground = dynamic(light: "#FFFFFF", dark: "#23262C")

    // Brand & Semantic Colors (1:1 Things 3 palette)
    public static let thingsBlue = dynamic(light: "#1D70C6", dark: "#4A9EFF")
    public static let inboxBlue = dynamic(light: "#1D8BF8", dark: "#4BA3FF")
    public static let todayYellow = dynamic(light: "#F8C323", dark: "#FFD036")
    public static let upcomingPink = dynamic(light: "#E8436A", dark: "#FF5C82")
    public static let anytimeTeal = dynamic(light: "#2BA59D", dark: "#3EC2B9")
    public static let somedayOlive = dynamic(light: "#B4A478", dark: "#C4B488")
    public static let logbookGreen = dynamic(light: "#48B86A", dark: "#58CC7B")
    public static let eveningMoon = dynamic(light: "#6B85AC", dark: "#86A2CA")
    public static let trashGray = dynamic(light: "#8C939E", dark: "#8A929E")

    // Typography Colors
    public static let primaryText = dynamic(light: "#1E232A", dark: "#ECEDF0")
    public static let secondaryText = dynamic(light: "#7D8590", dark: "#929AA6")
    public static let tertiaryText = dynamic(light: "#A3AAB5", dark: "#6B7380")
    public static let checkboxBorder = dynamic(light: "#B4BCC7", dark: "#5E6570")
    public static let areaIconGray = dynamic(light: "#9DA5B0", dark: "#7D8592")
    public static let toolbarIcon = dynamic(light: "#6F7782", dark: "#9AA2AE")
    public static let toolbarIconHover = dynamic(light: "#2D343E", dark: "#E6E8EC")

    // Typography Fonts
    public static func viewTitleFont() -> Font { .system(size: 22, weight: .bold) }
    public static func headingFont() -> Font { .system(size: 14.5, weight: .bold) }
    public static func todoTitleFont() -> Font { .system(size: 14, weight: .regular) }
    public static func projectNotesFont() -> Font { .system(size: 13.5, weight: .regular) }
    public static func sidebarItemFont() -> Font { .system(size: 13.5, weight: .regular) }
    public static func sidebarAreaFont() -> Font { .system(size: 13.5, weight: .semibold) }
    public static func subtitleFont() -> Font { .system(size: 11.5, weight: .regular) }
    public static func badgeFont() -> Font { .system(size: 11, weight: .medium) }
    public static func calendarEventFont() -> Font { .system(size: 12.5, weight: .regular) }

    public static func color(fromHex hex: String) -> Color {
        Color(nsColor: NSColor(hex: hex))
    }

    public static let shortMonthDayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "MMM d"
        return df
    }()

    public static let timeFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "h:mm a"
        return df
    }()

    public static let weekdayFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "EEEE"
        return df
    }()

    public static let monthYearFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "MMMM yyyy"
        return df
    }()

    public static let dayNumberFormatter: DateFormatter = {
        let df = DateFormatter()
        df.dateFormat = "d"
        return df
    }()
}

extension NSColor {
    convenience init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b, a: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b, a) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF, 255)
        case 8:
            (r, g, b, a) = ((int >> 24) & 0xFF, (int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b, a) = (29, 112, 198, 255)
        }
        self.init(
            srgbRed: CGFloat(r) / 255.0,
            green: CGFloat(g) / 255.0,
            blue: CGFloat(b) / 255.0,
            alpha: CGFloat(a) / 255.0
        )
    }
}
