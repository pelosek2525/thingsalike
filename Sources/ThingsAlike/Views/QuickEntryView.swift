import SwiftUI
import ThingsCore

struct QuickEntryView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(\.dismiss) private var dismiss

    @State private var title = ""
    @State private var notes = ""
    @State private var schedule: ScheduleKind = .inbox
    @State private var reminderTime: Date?
    @State private var deadline: Date?
    @State private var tagIds: Set<UUID> = []
    @State private var destination: MoveDestination = .inbox

    @State private var showWhenPopover = false
    @State private var showTagsPopover = false
    @State private var showDeadlinePopover = false
    @State private var showMovePopover = false

    @FocusState private var titleFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 9) {
                RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                    .strokeBorder(ThingsTheme.checkboxBorder, lineWidth: 1.25)
                    .frame(width: 14.5, height: 14.5)
                    .padding(.top, 3)

                TextField("New To-Do", text: $title)
                    .textFieldStyle(.plain)
                    .font(.system(size: 15, weight: .regular))
                    .foregroundStyle(ThingsTheme.primaryText)
                    .focused($titleFocused)
                    .onSubmit { save() }
            }

            TextEditor(text: $notes)
                .font(.system(size: 13.5))
                .foregroundStyle(ThingsTheme.primaryText)
                .scrollContentBackground(.hidden)
                .frame(minHeight: 74, maxHeight: 140)
                .padding(.leading, 21)
                .overlay(alignment: .topLeading) {
                    if notes.isEmpty {
                        Text("Notes")
                            .font(.system(size: 13.5))
                            .foregroundStyle(ThingsTheme.tertiaryText)
                            .padding(.leading, 26)
                            .padding(.top, 1)
                            .allowsHitTesting(false)
                    }
                }

            // Metadata controls
            HStack(spacing: 8) {
                Button {
                    showWhenPopover = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                        Text(scheduleLabel)
                    }
                    .font(.system(size: 11.5))
                    .foregroundStyle(ThingsTheme.secondaryText)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(RoundedRectangle(cornerRadius: 5).fill(ThingsTheme.calendarBoxBackground))
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showWhenPopover) {
                    JumpStartPopover(
                        currentSchedule: schedule,
                        currentReminder: reminderTime,
                        onApply: { s, r, _ in
                            schedule = s
                            reminderTime = r
                        },
                        onDismiss: { showWhenPopover = false }
                    )
                }

                Button {
                    showTagsPopover = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "tag")
                        Text(tagIds.isEmpty ? "Tags" : "\(tagIds.count)")
                    }
                    .font(.system(size: 11.5))
                    .foregroundStyle(ThingsTheme.secondaryText)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(RoundedRectangle(cornerRadius: 5).fill(ThingsTheme.calendarBoxBackground))
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showTagsPopover) {
                    TagPickerPopover(selectedTagIds: tagIds) { tagId in
                        if tagIds.contains(tagId) { tagIds.remove(tagId) } else { tagIds.insert(tagId) }
                    }
                }

                Button {
                    showDeadlinePopover = true
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "flag")
                        Text(deadline.map { ThingsTheme.shortMonthDayFormatter.string(from: $0) } ?? "Deadline")
                    }
                    .font(.system(size: 11.5))
                    .foregroundStyle(ThingsTheme.secondaryText)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3.5)
                    .background(RoundedRectangle(cornerRadius: 5).fill(ThingsTheme.calendarBoxBackground))
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showDeadlinePopover) {
                    DeadlinePopover(currentDeadline: deadline, onSelect: { deadline = $0 }, onDismiss: { showDeadlinePopover = false })
                }

                Spacer()
            }
            .padding(.leading, 22)

            Divider()

            HStack {
                Button {
                    showMovePopover = true
                } label: {
                    HStack(spacing: 6) {
                        SmartListIcon(.inbox, size: 13)
                        Text(destinationLabel)
                            .font(.system(size: 12.5))
                            .foregroundStyle(ThingsTheme.primaryText)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 9))
                            .foregroundStyle(ThingsTheme.tertiaryText)
                    }
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showMovePopover) {
                    MovePopover(onSelect: { dest in
                        destination = dest
                        if case .inbox = dest { schedule = .inbox } else if schedule.isInbox { schedule = .anytime }
                    }, onDismiss: { showMovePopover = false })
                }

                Spacer()

                Button("Cancel") {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Button("Save") {
                    save()
                }
                .buttonStyle(.borderedProminent)
                .keyboardShortcut(.return, modifiers: .command)
                .disabled(title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(18)
        .frame(width: 480)
        .background(ThingsTheme.cardBackground)
        .onAppear {
            titleFocused = true
        }
    }

    private var scheduleLabel: String {
        switch schedule {
        case .inbox, .anytime: return "When"
        default: return NaturalDateParser.formatLabel(schedule: schedule, reminder: reminderTime, referenceDate: store.now)
        }
    }

    private var destinationLabel: String {
        switch destination {
        case .inbox: return "Inbox"
        case .area(let aid): return store.area(by: aid)?.title ?? "Area"
        case .project(let pid): return store.project(by: pid)?.title ?? "Project"
        case .heading(let pid, let hid):
            return store.heading(by: hid)?.title ?? store.project(by: pid)?.title ?? "Heading"
        }
    }

    private func save() {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var projectId: UUID?
        var areaId: UUID?
        var headingId: UUID?
        switch destination {
        case .inbox: break
        case .area(let aid): areaId = aid
        case .project(let pid): projectId = pid
        case .heading(let pid, let hid):
            projectId = pid
            headingId = hid
        }
        _ = store.createTodo(
            title: trimmed,
            notes: notes,
            schedule: schedule,
            projectId: projectId,
            areaId: areaId,
            headingId: headingId,
            deadline: deadline,
            tagIds: Array(tagIds),
            reminderTime: reminderTime
        )
        title = ""
        notes = ""
        deadline = nil
        tagIds = []
        reminderTime = nil
        dismiss()
    }
}
