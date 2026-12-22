import SwiftUI
import ThingsCore

// MARK: - Progress Pie Icon (Exact Things 3 Project Pie)

public struct ProgressPieView: View {
    public let progress: Double
    public var size: CGFloat = 14
    public var color: Color = ThingsTheme.thingsBlue
    public var ringWidth: CGFloat? = nil
    public var isCompleted: Bool = false

    public init(
        progress: Double,
        size: CGFloat = 14,
        color: Color = ThingsTheme.thingsBlue,
        ringWidth: CGFloat? = nil,
        isCompleted: Bool = false
    ) {
        self.progress = min(1, max(0, progress))
        self.size = size
        self.color = color
        self.ringWidth = ringWidth
        self.isCompleted = isCompleted
    }

    public var body: some View {
        let stroke = ringWidth ?? max(1.15, size * 0.088)
        let innerGap = max(1.1, size * 0.09)
        ZStack {
            if isCompleted || progress >= 0.999 {
                Circle()
                    .fill(color)
                    .frame(width: size, height: size)
                Image(systemName: "checkmark")
                    .font(.system(size: size * 0.56, weight: .bold))
                    .foregroundStyle(.white)
            } else {
                Circle()
                    .strokeBorder(color, lineWidth: stroke)
                    .frame(width: size, height: size)

                if progress > 0.001 {
                    PieSliceShape(progress: progress)
                        .fill(color)
                        .frame(width: max(0, size - (stroke + innerGap) * 2), height: max(0, size - (stroke + innerGap) * 2))
                }
            }
        }
        .frame(width: size, height: size)
    }
}

private struct PieSliceShape: Shape {
    var progress: Double

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2
        var path = Path()
        path.move(to: center)
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(-90),
            endAngle: .degrees(-90 + 360 * min(1, max(0, progress))),
            clockwise: false
        )
        path.closeSubpath()
        return path
    }
}

// MARK: - Things Checkbox (14x14 rounded square, dashed for Someday, blue check, X for canceled)

public struct ThingsCheckbox: View {
    public let status: ItemStatus
    public var isSomeday: Bool = false
    public var size: CGFloat = 14
    public var action: () -> Void

    @State private var isHovered = false

    public init(status: ItemStatus, isSomeday: Bool = false, size: CGFloat = 14, action: @escaping () -> Void) {
        self.status = status
        self.isSomeday = isSomeday
        self.size = size
        self.action = action
    }

    public var body: some View {
        Button(action: action) {
            ZStack {
                if status == .completed {
                    RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                        .fill(ThingsTheme.thingsBlue)
                    Image(systemName: "checkmark")
                        .font(.system(size: size * 0.64, weight: .bold))
                        .foregroundStyle(.white)
                } else if status == .canceled {
                    RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                        .fill(ThingsTheme.secondaryText.opacity(0.65))
                    Image(systemName: "xmark")
                        .font(.system(size: size * 0.56, weight: .bold))
                        .foregroundStyle(.white)
                } else {
                    RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                        .stroke(
                            isHovered ? ThingsTheme.thingsBlue : ThingsTheme.checkboxBorder,
                            style: StrokeStyle(
                                lineWidth: 1.25,
                                dash: isSomeday ? [2.4, 2.2] : []
                            )
                        )
                        .background(
                            RoundedRectangle(cornerRadius: size * 0.25, style: .continuous)
                                .fill(isHovered ? ThingsTheme.thingsBlue.opacity(0.06) : Color.clear)
                        )
                }
            }
            .frame(width: size, height: size)
            .contentShape(Rectangle().inset(by: -4))
            .animation(.spring(response: 0.2, dampingFraction: 0.72), value: status)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovered = hovering
        }
    }
}

// MARK: - Sidebar Smart List Icons (Matched to Screenshot)

public struct SmartListIcon: View {
    public let list: SmartList
    public var size: CGFloat = 16

    public init(_ list: SmartList, size: CGFloat = 16) {
        self.list = list
        self.size = size
    }

    public var body: some View {
        switch list {
        case .inbox:
            InboxTrayGlyph(size: size, color: ThingsTheme.inboxBlue)
        case .today:
            Image(systemName: "star.fill")
                .font(.system(size: size * 0.92, weight: .semibold))
                .foregroundStyle(ThingsTheme.todayYellow)
        case .upcoming:
            UpcomingCalendarGlyph(size: size, color: ThingsTheme.upcomingPink)
        case .anytime:
            Image(systemName: "square.stack.3d.up.fill")
                .font(.system(size: size * 0.88, weight: .medium))
                .foregroundStyle(ThingsTheme.anytimeTeal)
        case .someday:
            Image(systemName: "archivebox.fill")
                .font(.system(size: size * 0.88, weight: .medium))
                .foregroundStyle(ThingsTheme.somedayOlive)
        case .logbook:
            LogbookGlyph(size: size, color: ThingsTheme.logbookGreen)
        case .trash:
            Image(systemName: "trash.fill")
                .font(.system(size: size * 0.86, weight: .medium))
                .foregroundStyle(ThingsTheme.trashGray)
        }
    }
}

private struct InboxTrayGlyph: View {
    let size: CGFloat
    let color: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.2, style: .continuous)
                .fill(color)
                .frame(width: size * 0.95, height: size * 0.9)
            Path { p in
                let w = size * 0.95
                let h = size * 0.9
                p.move(to: CGPoint(x: w * 0.14, y: h * 0.56))
                p.addLine(to: CGPoint(x: w * 0.34, y: h * 0.56))
                p.addArc(center: CGPoint(x: w * 0.5, y: h * 0.56), radius: w * 0.16, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
                p.addLine(to: CGPoint(x: w * 0.86, y: h * 0.56))
                p.addLine(to: CGPoint(x: w * 0.86, y: h * 0.84))
                p.addLine(to: CGPoint(x: w * 0.14, y: h * 0.84))
                p.closeSubpath()
            }
            .fill(Color.white.opacity(0.92))
            .frame(width: size * 0.95, height: size * 0.9)
        }
        .frame(width: size, height: size)
    }
}

private struct UpcomingCalendarGlyph: View {
    let size: CGFloat
    let color: Color

    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                .fill(color.opacity(0.16))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                        .strokeBorder(color, lineWidth: max(1.0, size * 0.08))
                )
                .frame(width: size * 0.92, height: size * 0.86)
                .offset(y: size * 0.07)

            RoundedRectangle(cornerRadius: size * 0.12, style: .continuous)
                .fill(color)
                .frame(width: size * 0.92, height: size * 0.28)
                .offset(y: size * 0.07)

            VStack(spacing: size * 0.1) {
                HStack(spacing: size * 0.12) {
                    Circle().fill(color).frame(width: size * 0.12, height: size * 0.12)
                    Circle().fill(color).frame(width: size * 0.12, height: size * 0.12)
                    Circle().fill(color).frame(width: size * 0.12, height: size * 0.12)
                }
                HStack(spacing: size * 0.12) {
                    Circle().fill(color).frame(width: size * 0.12, height: size * 0.12)
                    Circle().fill(color).frame(width: size * 0.12, height: size * 0.12)
                    Circle().fill(color.opacity(0.35)).frame(width: size * 0.12, height: size * 0.12)
                }
            }
            .offset(y: size * 0.44)
        }
        .frame(width: size, height: size)
    }
}

private struct LogbookGlyph: View {
    let size: CGFloat
    let color: Color

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.18, style: .continuous)
                .fill(color)
                .frame(width: size * 0.84, height: size * 0.94)
            Image(systemName: "checkmark")
                .font(.system(size: size * 0.5, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
    }
}

// MARK: - Area Wireframe Cube Icon (Exact Things 3 Area Box)

public struct AreaCubeIcon: View {
    public var size: CGFloat = 15
    public var color: Color = ThingsTheme.areaIconGray

    public init(size: CGFloat = 15, color: Color = ThingsTheme.areaIconGray) {
        self.size = size
        self.color = color
    }

    public var body: some View {
        Image(systemName: "cube")
            .font(.system(size: size * 0.92, weight: .regular))
            .foregroundStyle(color)
            .frame(width: size, height: size)
    }
}

// MARK: - Inline Row Glyphs

public struct EveningMoonIcon: View {
    public var size: CGFloat = 13

    public init(size: CGFloat = 13) {
        self.size = size
    }

    public var body: some View {
        Image(systemName: "moon.fill")
            .font(.system(size: size * 0.88, weight: .semibold))
            .foregroundStyle(ThingsTheme.eveningMoon)
    }
}

public struct NotePageIndicator: View {
    public var size: CGFloat = 11

    public init(size: CGFloat = 11) {
        self.size = size
    }

    public var body: some View {
        Image(systemName: "doc.text")
            .font(.system(size: size, weight: .regular))
            .foregroundStyle(ThingsTheme.tertiaryText)
    }
}

public struct ChecklistIndicator: View {
    public var size: CGFloat = 11

    public init(size: CGFloat = 11) {
        self.size = size
    }

    public var body: some View {
        Image(systemName: "list.bullet")
            .font(.system(size: size, weight: .regular))
            .foregroundStyle(ThingsTheme.tertiaryText)
    }
}

public struct HeadingToolbarGlyph: View {
    public var size: CGFloat = 16
    public var color: Color = ThingsTheme.toolbarIcon

    public init(size: CGFloat = 16, color: Color = ThingsTheme.toolbarIcon) {
        self.size = size
        self.color = color
    }

    public var body: some View {
        ZStack {
            Path { p in
                let w = size
                let h = size * 0.72
                p.move(to: CGPoint(x: 1, y: h * 0.12))
                p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.12))
                p.addLine(to: CGPoint(x: w - 1, y: h * 0.5))
                p.addLine(to: CGPoint(x: w * 0.72, y: h * 0.88))
                p.addLine(to: CGPoint(x: 1, y: h * 0.88))
                p.closeSubpath()
            }
            .stroke(color, style: StrokeStyle(lineWidth: 1.25, lineJoin: .round))
            .frame(width: size, height: size * 0.72)

            Image(systemName: "plus")
                .font(.system(size: size * 0.42, weight: .medium))
                .foregroundStyle(color)
                .offset(x: -size * 0.1)
        }
        .frame(width: size, height: size)
    }
}

public struct CountBadgePill: View {
    public let count: Int
    public var isRed: Bool = false

    public init(_ count: Int, isRed: Bool = false) {
        self.count = count
        self.isRed = isRed
    }

    public var body: some View {
        if isRed {
            Text("\(count)")
                .font(.system(size: 11, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 5.5)
                .padding(.vertical, 1)
                .background(Capsule().fill(ThingsTheme.upcomingPink))
        } else {
            Text("\(count)")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(ThingsTheme.secondaryText)
                .monospacedDigit()
        }
    }
}
