import SwiftUI
import AppKit
import UniformTypeIdentifiers
import ThingsCore

@main
struct ThingsAlikeApp: App {
    @State private var store = ThingsStore()

    var body: some Scene {
        WindowGroup(id: "main") {
            MainWindowView(initialSelection: store.initialDefaultSelection)
                .environment(store)
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: 980, height: 680)
        .commands {
            ThingsCommands(store: store)
        }

        Window("Quick Entry", id: "quick-entry") {
            QuickEntryView()
                .environment(store)
        }
        .windowStyle(.hiddenTitleBar)
        .windowResizability(.contentSize)

        Settings {
            SettingsView()
                .environment(store)
        }
    }
}

private struct ThingsCommands: Commands {
    let store: ThingsStore
    @FocusedValue(\.windowState) private var windowState
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .newItem) {
            Button("New To-Do") {
                guard let ws = windowState else { return }
                let item = store.createTodoForSelection(ws.selection)
                ws.selectedTodoIds = [item.id]
                ws.expandedTodoId = item.id
                ws.focusTitleOfTodoId = item.id
            }
            .keyboardShortcut("n", modifiers: .command)

            Button("New Heading") {
                guard let ws = windowState, case .project(let pid) = ws.selection else { return }
                let heading = store.createHeading(in: pid, title: "New Heading")
                ws.focusTitleOfHeadingId = heading.id
            }
            .keyboardShortcut("n", modifiers: [.command, .shift])

            Button("New Project") {
                guard let ws = windowState else { return }
                let areaId: UUID? = {
                    if case .area(let aid) = ws.selection { return aid }
                    return nil
                }()
                let proj = store.createProject(title: "New Project", areaId: areaId)
                ws.navigate(to: .project(proj.id))
            }
            .keyboardShortcut("n", modifiers: [.command, .option])

            Button("New Area") {
                guard let ws = windowState else { return }
                let area = store.createArea(title: "New Area")
                ws.navigate(to: .area(area.id))
            }

            Divider()

            Button("Quick Entry…") {
                openWindow(id: "quick-entry")
            }
            .keyboardShortcut("e", modifiers: [.command, .shift])

            Button("New Window") {
                openWindow(id: "main")
            }
            .keyboardShortcut("w", modifiers: [.command, .option])

            Divider()

            Button("Export JSON…") { exportJSON() }
            Button("Import JSON…") { importJSON() }

            Divider()

            Button("Restore Sample Workspace") {
                store.restoreSampleData()
                windowState?.navigate(to: store.initialDefaultSelection)
            }
            Button("Clear Sample Data") {
                store.clearAllData()
                windowState?.navigate(to: .smartList(.today))
            }
        }

        CommandGroup(replacing: .undoRedo) {
            Button("Undo") { store.undo() }
                .keyboardShortcut("z", modifiers: .command)
                .disabled(!store.canUndo)
            Button("Redo") { store.redo() }
                .keyboardShortcut("z", modifiers: [.command, .shift])
                .disabled(!store.canRedo)
        }

        CommandGroup(after: .pasteboard) {
            Button("Duplicate") {
                guard let ws = windowState, !ws.selectedTodoIds.isEmpty else { return }
                let newIds = store.duplicateTodos(ws.selectedTodoIds)
                ws.selectedTodoIds = Set(newIds)
            }
            .keyboardShortcut("d", modifiers: .command)

            Button("Quick Find…") {
                windowState?.openQuickFind()
            }
            .keyboardShortcut("f", modifiers: .command)
        }

        CommandMenu("Item") {
            Button("Mark as Completed") {
                guard let ws = windowState, !ws.selectedTodoIds.isEmpty else { return }
                store.batchComplete(ws.selectedTodoIds)
            }
            .keyboardShortcut(".", modifiers: .command)

            Button("Mark as Canceled") {
                guard let ws = windowState, !ws.selectedTodoIds.isEmpty else { return }
                store.batchCancel(ws.selectedTodoIds)
            }
            .keyboardShortcut(".", modifiers: [.command, .option])

            Divider()

            Button("When…") {
                windowState?.showWhenPopoverForSelection = true
            }
            .keyboardShortcut("s", modifiers: .command)

            Button("Today") {
                guard let ws = windowState, !ws.selectedTodoIds.isEmpty else { return }
                store.batchSchedule(ws.selectedTodoIds, schedule: .today)
            }
            .keyboardShortcut("t", modifiers: .command)

            Button("This Evening") {
                guard let ws = windowState, !ws.selectedTodoIds.isEmpty else { return }
                store.batchSchedule(ws.selectedTodoIds, schedule: .evening)
            }
            .keyboardShortcut("e", modifiers: .command)

            Button("Anytime") {
                guard let ws = windowState, !ws.selectedTodoIds.isEmpty else { return }
                store.batchSchedule(ws.selectedTodoIds, schedule: .anytime)
            }
            .keyboardShortcut("r", modifiers: .command)

            Button("Someday") {
                guard let ws = windowState, !ws.selectedTodoIds.isEmpty else { return }
                store.batchSchedule(ws.selectedTodoIds, schedule: .someday)
            }
            .keyboardShortcut("o", modifiers: .command)

            Divider()

            Button("Deadline…") {
                windowState?.showDeadlinePopoverForSelection = true
            }
            .keyboardShortcut("d", modifiers: [.command, .shift])

            Button("Tags…") {
                windowState?.showTagsPopoverForSelection = true
            }
            .keyboardShortcut("t", modifiers: [.command, .shift])

            Button("Move…") {
                windowState?.showMovePopoverForSelection = true
            }
            .keyboardShortcut("m", modifiers: [.command, .shift])

            Divider()

            Button("Log Completed") {
                store.logCompletedItems()
            }
            .keyboardShortcut("l", modifiers: .command)
        }

        CommandMenu("Go") {
            ForEach(SmartList.allCases.filter { $0.shortcutDigit != nil }) { list in
                Button(list.title) {
                    windowState?.navigate(to: .smartList(list))
                }
                .keyboardShortcut(KeyEquivalent(Character(list.shortcutDigit!)), modifiers: .command)
            }

            Divider()

            Button("Toggle Sidebar (Slim Mode)") {
                withAnimation(.spring(response: 0.25, dampingFraction: 0.88)) {
                    windowState?.isSlimMode.toggle()
                }
            }
            .keyboardShortcut("/", modifiers: .command)
        }
    }

    private func exportJSON() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "ThingsAlike-Backup.json"
        if panel.runModal() == .OK, let url = panel.url, let data = try? store.exportJSON() {
            try? data.write(to: url)
        }
    }

    private func importJSON() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.json]
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url, let data = try? Data(contentsOf: url) {
            try? store.importJSON(data)
        }
    }
}
