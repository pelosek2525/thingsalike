import SwiftUI
import AppKit
import ThingsCore

struct MainWindowView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(\.openWindow) private var openWindow

    @State private var windowState: WindowState
    @State private var hostWindow: NSWindow?
    @State private var keyMonitor: Any?
    @State private var isDraggingDivider = false
    @State private var dragStartWidth: CGFloat = 224

    init(initialSelection: NavigationSelection) {
        _windowState = State(initialValue: WindowState(initialSelection: initialSelection))
    }

    var body: some View {
        ZStack {
            HStack(spacing: 0) {
                // Sidebar (smoothly collapsible in Slim Mode)
                if !windowState.isSlimMode {
                    SidebarView()
                        .frame(width: windowState.sidebarWidth)
                        .transition(.move(edge: .leading).combined(with: .opacity))

                    // Seamless 1px hairline divider with draggable resize handle
                    ZStack {
                        Rectangle()
                            .fill(ThingsTheme.hairline)
                            .frame(width: 1)
                        Color.clear
                            .frame(width: 7)
                            .contentShape(Rectangle())
                            .onHover { hovering in
                                if hovering {
                                    NSCursor.resizeLeftRight.push()
                                } else {
                                    NSCursor.pop()
                                }
                            }
                            .gesture(
                                DragGesture(minimumDistance: 1)
                                    .onChanged { value in
                                        if !isDraggingDivider {
                                            isDraggingDivider = true
                                            dragStartWidth = windowState.sidebarWidth
                                        }
                                        let next = dragStartWidth + value.translation.width
                                        windowState.sidebarWidth = min(340, max(180, next))
                                    }
                                    .onEnded { _ in
                                        isDraggingDivider = false
                                    }
                            )
                    }
                    .frame(width: 1)
                }

                // Right Main Pane
                VStack(spacing: 0) {
                    // Minimal top window bar with overlapping-squares New Window button (1:1 screenshot)
                    HStack {
                        if windowState.isSlimMode {
                            Spacer().frame(width: 76)
                        }
                        Spacer()
                        Button {
                            openWindow(id: "main")
                        } label: {
                            Image(systemName: "square.on.square")
                                .font(.system(size: 12.5, weight: .regular))
                                .foregroundStyle(ThingsTheme.tertiaryText)
                                .frame(width: 26, height: 22)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("New Window (⌘⌥W)")
                        .padding(.trailing, 10)
                    }
                    .frame(height: 30)
                    .background(ThingsTheme.canvasBackground)

                    // Active Content View
                    activeContentView
                        .frame(maxWidth: .infinity, maxHeight: .infinity)

                    // Bottom Action Toolbar
                    BottomToolbarView()
                }
                .background(ThingsTheme.canvasBackground)
            }
            .animation(.spring(response: 0.25, dampingFraction: 0.88), value: windowState.isSlimMode)

            // Quick Find / Type Travel Overlay
            if windowState.showQuickFind {
                QuickFindOverlay(initialQuery: windowState.quickFindInitialQuery)
                    .transition(.opacity.animation(.easeOut(duration: 0.14)))
                    .zIndex(10)
            }
        }
        .background(
            WindowAccessor { window in
                self.hostWindow = window
                configureWindow(window)
            }
        )
        .environment(windowState)
        .focusedSceneValue(\.windowState, windowState)
        .preferredColorScheme(preferredScheme)
        .onAppear {
            installKeyMonitor()
        }
        .onDisappear {
            removeKeyMonitor()
        }
    }

    private var preferredScheme: ColorScheme? {
        switch store.settings.appearance {
        case .system: return nil
        case .light: return .light
        case .dark: return .dark
        }
    }

    @ViewBuilder
    private var activeContentView: some View {
        switch windowState.selection {
        case .smartList(.inbox):
            InboxContentView()
        case .smartList(.today):
            TodayContentView()
        case .smartList(.upcoming):
            UpcomingContentView()
        case .smartList(.anytime):
            AnytimeContentView()
        case .smartList(.someday):
            SomedayContentView()
        case .smartList(.logbook):
            LogbookContentView()
        case .smartList(.trash):
            TrashContentView()
        case .area(let areaId):
            if let area = store.area(by: areaId) {
                AreaContentView(area: area)
            } else {
                TodayContentView()
            }
        case .project(let projectId):
            if let project = store.project(by: projectId) {
                ProjectContentView(project: project)
            } else {
                TodayContentView()
            }
        case .tag(let tagId):
            if let tag = store.tag(by: tagId) {
                TagContentView(tag: tag)
            } else {
                TodayContentView()
            }
        }
    }

    private func configureWindow(_ window: NSWindow) {
        window.titleVisibility = .hidden
        window.titlebarAppearsTransparent = true
        window.styleMask.insert(.fullSizeContentView)
        window.isMovableByWindowBackground = true
        window.minSize = NSSize(width: 620, height: 460)
        window.backgroundColor = .windowBackgroundColor
    }

    private func installKeyMonitor() {
        removeKeyMonitor()
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            guard let hostWindow, event.window === hostWindow else { return event }

            // Do not intercept if a text field or text view has focus
            if let responder = hostWindow.firstResponder,
               responder is NSTextView || responder is NSTextField {
                return event
            }

            // Do not intercept if Quick Find or any modal sheet/popover is visible
            if windowState.showQuickFind || hostWindow.attachedSheet != nil {
                return event
            }

            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)

            // Esc closes expanded card or clears selection
            if event.keyCode == 53 {
                if windowState.expandedTodoId != nil {
                    windowState.expandedTodoId = nil
                    return nil
                }
                if !windowState.selectedTodoIds.isEmpty {
                    windowState.selectedTodoIds = []
                    return nil
                }
                return event
            }

            // Return unfolds selected to-do
            if event.keyCode == 36 && modifiers.isEmpty {
                if let firstId = windowState.selectedTodoIds.first {
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.85)) {
                        windowState.expandedTodoId = firstId
                    }
                    return nil
                }
            }

            // Backspace deletes selected to-do(s)
            if event.keyCode == 51 && modifiers.isEmpty && !windowState.selectedTodoIds.isEmpty {
                store.trashTodos(windowState.selectedTodoIds)
                windowState.selectedTodoIds = []
                return nil
            }

            // Type Travel: plain alphanumeric character opens Quick Find instantly!
            if modifiers.isDisjoint(with: [.command, .control, .option]),
               let chars = event.characters,
               chars.count == 1,
               let scalar = chars.unicodeScalars.first,
               CharacterSet.alphanumerics.contains(scalar) {
                windowState.openQuickFind(initialQuery: chars)
                return nil
            }

            return event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }
}

private struct WindowAccessor: NSViewRepresentable {
    let onResolve: (NSWindow) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        DispatchQueue.main.async {
            if let window = view.window {
                onResolve(window)
            }
        }
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct WindowStateKey: FocusedValueKey {
    typealias Value = WindowState
}

extension FocusedValues {
    var windowState: WindowState? {
        get { self[WindowStateKey.self] }
        set { self[WindowStateKey.self] = newValue }
    }
}
