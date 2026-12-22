import SwiftUI
import ThingsCore

struct SettingsView: View {
    @Environment(ThingsStore.self) private var store

    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem {
                    Label("General", systemImage: "gearshape")
                }

            CalendarSettingsTab()
                .tabItem {
                    Label("Calendar Events", systemImage: "calendar")
                }

            ShortcutsSettingsTab()
                .tabItem {
                    Label("Shortcuts", systemImage: "keyboard")
                }
        }
        .frame(width: 480, height: 320)
    }
}

private struct GeneralSettingsTab: View {
    @Environment(ThingsStore.self) private var store

    var body: some View {
        @Bindable var s = store

        Form {
            Picker("Appearance", selection: $s.settings.appearance) {
                ForEach(AppearanceMode.allCases) { mode in
                    Text(mode.displayName).tag(mode)
                }
            }

            Picker("Move completed items to Logbook", selection: $s.settings.logCompletedTiming) {
                ForEach(LogCompletedTiming.allCases) { timing in
                    Text(timing.displayName).tag(timing)
                }
            }

            Toggle("Show counts in sidebar", isOn: $s.settings.showSidebarCounts)

            Divider()

            HStack {
                Button("Restore Sample Workspace") {
                    store.restoreSampleData()
                }
                Spacer()
                Button("Clear All Data", role: .destructive) {
                    store.clearAllData()
                }
            }
        }
        .padding(20)
        .onChange(of: store.settings) { _, _ in
            store.scheduleSave()
        }
    }
}

private struct CalendarSettingsTab: View {
    @Environment(ThingsStore.self) private var store
    @State private var calendars: [CalendarSourceInfo] = []

    var body: some View {
        @Bindable var s = store

        Form {
            Toggle("Show calendar events in Today & Upcoming", isOn: $s.settings.showCalendarEvents)

            Toggle("Use sample calendar events when Calendar access is off", isOn: $s.settings.useSampleCalendarEvents)

            HStack {
                Text(store.calendarService.hasAccess ? "Calendar access granted." : "Connect Apple Calendar to show your live events.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                Spacer()
                Button(store.calendarService.hasAccess ? "Refresh" : "Allow Access") {
                    Task {
                        _ = await store.calendarService.requestAccess()
                        calendars = store.calendarService.availableCalendars()
                        store.refreshCalendarEvents()
                    }
                }
            }

            if !calendars.isEmpty {
                List(calendars) { cal in
                    let isEnabled = store.settings.enabledCalendarIdentifiers.isEmpty || store.settings.enabledCalendarIdentifiers.contains(cal.id)
                    Toggle(isOn: Binding(
                        get: { isEnabled },
                        set: { enabled in
                            if enabled {
                                if !store.settings.enabledCalendarIdentifiers.contains(cal.id) {
                                    store.settings.enabledCalendarIdentifiers.append(cal.id)
                                }
                            } else {
                                if store.settings.enabledCalendarIdentifiers.isEmpty {
                                    store.settings.enabledCalendarIdentifiers = calendars.map(\.id).filter { $0 != cal.id }
                                } else {
                                    store.settings.enabledCalendarIdentifiers.removeAll { $0 == cal.id }
                                }
                            }
                            store.refreshCalendarEvents()
                        }
                    )) {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(ThingsTheme.color(fromHex: cal.colorHex))
                                .frame(width: 9, height: 9)
                            Text(cal.title)
                        }
                    }
                }
                .frame(height: 110)
            }
        }
        .padding(20)
        .onAppear {
            calendars = store.calendarService.availableCalendars()
        }
        .onChange(of: store.settings.showCalendarEvents) { _, _ in
            store.refreshCalendarEvents()
            store.scheduleSave()
        }
        .onChange(of: store.settings.useSampleCalendarEvents) { _, _ in
            store.refreshCalendarEvents()
            store.scheduleSave()
        }
    }
}

private struct ShortcutsSettingsTab: View {
    private let shortcuts: [(String, String)] = [
        ("New To-Do", "⌘ N"),
        ("New Heading", "⌘ ⇧ N"),
        ("New Project", "⌘ ⌥ N"),
        ("Quick Entry", "⌘ ⇧ E"),
        ("New Window", "⌘ ⌥ W"),
        ("Quick Find / Type Travel", "⌘ F  or just type"),
        ("Complete / Reopen", "⌘ ."),
        ("When (Jump Start)", "⌘ S"),
        ("Today", "⌘ T"),
        ("This Evening", "⌘ E"),
        ("Anytime", "⌘ R"),
        ("Someday", "⌘ O"),
        ("Deadline", "⌘ ⇧ D"),
        ("Tags", "⌘ ⇧ T"),
        ("Move", "⌘ ⇧ M"),
        ("Inbox … Logbook", "⌘ 1 – ⌘ 6"),
        ("Toggle Slim Mode", "⌘ /")
    ]

    var body: some View {
        ScrollView {
            VStack(spacing: 6) {
                ForEach(shortcuts, id: \.0) { label, keys in
                    HStack {
                        Text(label)
                            .font(.system(size: 12.5))
                        Spacer()
                        Text(keys)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(RoundedRectangle(cornerRadius: 4).fill(Color.secondary.opacity(0.12)))
                    }
                }
            }
            .padding(20)
        }
    }
}
