import SwiftUI

/// Renders inline Markdown notes (bold, italic, inline code, links) with crisp Things 3 styling.
public struct MarkdownTextView: View {
    public let text: String
    public var font: Font = ThingsTheme.projectNotesFont()
    public var color: Color = ThingsTheme.primaryText

    public init(_ text: String, font: Font = ThingsTheme.projectNotesFont(), color: Color = ThingsTheme.primaryText) {
        self.text = text
        self.font = font
        self.color = color
    }

    public var body: some View {
        let lines = text.components(separatedBy: "\n")
        VStack(alignment: .leading, spacing: 3) {
            ForEach(Array(lines.enumerated()), id: \.offset) { _, line in
                if line.hasPrefix("- ") || line.hasPrefix("* ") {
                    HStack(alignment: .top, spacing: 6) {
                        Text("•")
                            .foregroundStyle(ThingsTheme.secondaryText)
                        inlineMarkdownText(String(line.dropFirst(2)))
                    }
                } else {
                    inlineMarkdownText(line)
                }
            }
        }
        .font(font)
        .foregroundStyle(color)
        .lineSpacing(3)
    }

    private func inlineMarkdownText(_ content: String) -> Text {
        if let attributed = try? AttributedString(
            markdown: content,
            options: .init(interpretedSyntax: .inlineOnlyPreservingWhitespace)
        ) {
            return Text(attributed)
        }
        return Text(content)
    }
}

/// Tag pill used inline on to-do rows and in project filter bars.
public struct TagOutlinePill: View {
    public let name: String
    public var isSelected: Bool = false
    public var isFilterPill: Bool = false
    public var onRemove: (() -> Void)? = nil

    public init(name: String, isSelected: Bool = false, isFilterPill: Bool = false, onRemove: (() -> Void)? = nil) {
        self.name = name
        self.isSelected = isSelected
        self.isFilterPill = isFilterPill
        self.onRemove = onRemove
    }

    public var body: some View {
        HStack(spacing: 3) {
            Text(name)
                .font(.system(size: isFilterPill ? 12 : 11, weight: isSelected ? .medium : .regular))
                .foregroundStyle(isSelected ? Color.white : ThingsTheme.secondaryText)
                .lineLimit(1)

            if let onRemove {
                Button(action: onRemove) {
                    Image(systemName: "xmark")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(isSelected ? Color.white.opacity(0.85) : ThingsTheme.tertiaryText)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, isFilterPill ? 9 : 7)
        .padding(.vertical, isFilterPill ? 2.5 : 1)
        .background(
            Capsule()
                .fill(isSelected ? ThingsTheme.filterPillActive : (isFilterPill ? Color.clear : ThingsTheme.tagPillBackground))
        )
        .overlay(
            Capsule()
                .strokeBorder(
                    isSelected ? Color.clear : (isFilterPill ? Color.clear : ThingsTheme.tagPillBorder),
                    lineWidth: 0.85
                )
        )
    }
}

/// Lightweight inline date badge matching Things 3 ("Nov 13")
public struct ScheduleDateBadge: View {
    public let date: Date

    public init(_ date: Date) {
        self.date = date
    }

    public var body: some View {
        Text(ThingsTheme.shortMonthDayFormatter.string(from: date))
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(ThingsTheme.dateBadgeText)
            .padding(.horizontal, 5.5)
            .padding(.vertical, 1.5)
            .background(
                RoundedRectangle(cornerRadius: 4, style: .continuous)
                    .fill(ThingsTheme.dateBadgeBackground)
            )
    }
}
