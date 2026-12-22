import SwiftUI
import ThingsCore

struct SidebarView: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState
    @Environment(\.openSettings) private var openSettings

    @State private var showNewListPopover = false
    @State private var hoveredAreaId: UUID?
    @State private var dropTargetedSelection: NavigationSelection?

    var body: some View {
        VStack(spacing: 0) {
            // Clearance for macOS window traffic lights
            Spacer()
                .frame(height: 36)

            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    // Group 1: Inbox
                    smartListRow(.inbox, count: store.inboxCount, redCount: 0)

                    Spacer().frame(height: 14)

                    // Group 2: Today, Upcoming, Anytime, Someday
                    smartListRow(.today, count: store.todayCount, redCount: store.todayDeadlineCount)
                    smartListRow(.upcoming, count: 0, redCount: 0)
                    smartListRow(.anytime, count: 0, redCount: 0)
                    smartListRow(.someday, count: 0, redCount: 0)

                    Spacer().frame(height: 14)

                    // Group 3: Logbook (+ Trash when non-empty)
                    smartListRow(.logbook, count: 0, redCount: 0)
                    if store.trashCount > 0 {
                        smartListRow(.trash, count: store.trashCount, redCount: 0)
                    }

                    // Standalone projects (if any)
                    let standalone = store.standaloneProjects()
                    if !standalone.isEmpty {
                        Spacer().frame(height: 14)
                        ForEach(standalone) { project in
                            projectRow(project)
                        }
                    }

                    // Areas & nested Projects
                    ForEach(store.sortedAreas()) { area in
                        Spacer().frame(height: 18)
                        areaSection(area)
                    }

                    Spacer().frame(height: 20)
                }
                .padding(.horizontal, 10)
                .padding(.top, 2)
            }

            // Bottom hairline + "+ New List" / Settings sliders footer (1:1 screenshot)
            Rectangle()
                .fill(ThingsTheme.hairline)
                .frame(height: 1)

            HStack {
                Button {
                    showNewListPopover = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "plus")
                            .font(.system(size: 12, weight: .medium))
                        Text("New List")
                            .font(.system(size: 13, weight: .regular))
                    }
                    .foregroundStyle(ThingsTheme.secondaryText)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 6)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .popover(isPresented: $showNewListPopover, arrowEdge: .top) {
                    NewListPopover { showNewListPopover = false }
                }

                Spacer()

                Button {
                    openSettings()
                } label: {
                    Image(systemName: "slider.horizontal.3")
                        .font(.system(size: 13, weight: .regular))
                        .foregroundStyle(ThingsTheme.secondaryText)
                        .frame(width: 26, height: 26)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Settings (⌘,)")
            }
            .padding(.horizontal, 10)
            .frame(height: 36)
        }
        .background(ThingsTheme.sidebarBackground)
    }

    private func smartListRow(_ list: SmartList, count: Int, redCount: Int) -> some View {
        let selection = NavigationSelection.smartList(list)
        let isSelected = windowState.selection == selection
        let isDrop = dropTargetedSelection == selection

        return Button {
            windowState.navigate(to: selection)
        } label: {
            HStack(spacing: 9) {
                SmartListIcon(list, size: 15.5)
                    .frame(width: 18, height: 18)

                Text(list.title)
                    .font(ThingsTheme.sidebarItemFont())
                    .foregroundStyle(ThingsTheme.primaryText)
                    .lineLimit(1)

                Spacer(minLength: 4)

                if store.settings.showSidebarCounts {
                    HStack(spacing: 5) {
                        if redCount > 0 {
                            CountBadgePill(redCount, isRed: true)
                        }
                        if count > 0 {
                            CountBadgePill(count, isRed: false)
                        }
                    }
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? ThingsTheme.sidebarSelection : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(isDrop ? ThingsTheme.thingsBlue : Color.clear, lineWidth: 1.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dropDestination(for: String.self) { items, _ in
            guard let payload = items.first else { return false }
            if payload == "magic-plus" {
                let created = store.createTodoForSelection(selection)
                windowState.navigate(to: selection)
                windowState.expandedTodoId = created.id
                windowState.focusTitleOfTodoId = created.id
                return true
            }
            guard payload.hasPrefix("todo:"),
                  let todoId = UUID(uuidString: String(payload.dropFirst(5))) else { return false }
            store.dropTodo(todoId, onto: list)
            return true
        } isTargeted: { targeted in
            dropTargetedSelection = targeted ? selection : (dropTargetedSelection == selection ? nil : dropTargetedSelection)
        }
    }

    @ViewBuilder
    private func areaSection(_ area: Area) -> some View {
        let selection = NavigationSelection.area(area.id)
        let isSelected = windowState.selection == selection
        let isDrop = dropTargetedSelection == selection

        Button {
            windowState.navigate(to: selection)
        } label: {
            HStack(spacing: 8) {
                AreaCubeIcon(size: 14.5)
                    .frame(width: 18, height: 18)

                Text(area.title)
                    .font(ThingsTheme.sidebarAreaFont())
                    .foregroundStyle(ThingsTheme.primaryText)
                    .lineLimit(1)

                Spacer()

                if hoveredAreaId == area.id || area.isCollapsed {
                    Button {
                        withAnimation(.easeInOut(duration: 0.16)) {
                            store.updateArea(area.id) { $0.isCollapsed.toggle() }
                        }
                    } label: {
                        Image(systemName: area.isCollapsed ? "chevron.right" : "chevron.down")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(ThingsTheme.tertiaryText)
                            .frame(width: 16, height: 16)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4.5)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? ThingsTheme.sidebarSelection : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(isDrop ? ThingsTheme.thingsBlue : Color.clear, lineWidth: 1.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredAreaId = hovering ? area.id : (hoveredAreaId == area.id ? nil : hoveredAreaId)
        }
        .dropDestination(for: String.self) { items, _ in
            guard let payload = items.first,
                  payload.hasPrefix("todo:"),
                  let todoId = UUID(uuidString: String(payload.dropFirst(5))) else { return false }
            store.batchMove([todoId], to: .area(area.id))
            return true
        } isTargeted: { targeted in
            dropTargetedSelection = targeted ? selection : (dropTargetedSelection == selection ? nil : dropTargetedSelection)
        }
        .contextMenu {
            Button("New Project in \(area.title)") {
                let p = store.createProject(title: "New Project", areaId: area.id)
                windowState.navigate(to: .project(p.id))
            }
            Button(area.isCollapsed ? "Expand Area" : "Collapse Area") {
                store.updateArea(area.id) { $0.isCollapsed.toggle() }
            }
            Divider()
            Button("Delete Area", role: .destructive) {
                store.deleteArea(area.id)
                if windowState.selection == selection {
                    windowState.navigate(to: .smartList(.today))
                }
            }
        }

        if !area.isCollapsed {
            ForEach(store.projects(in: area.id)) { project in
                projectRow(project)
            }
        }
    }

    private func projectRow(_ project: Project) -> some View {
        let selection = NavigationSelection.project(project.id)
        let isSelected = windowState.selection == selection
        let isDrop = dropTargetedSelection == selection

        return Button {
            windowState.navigate(to: selection)
        } label: {
            HStack(spacing: 8) {
                ProgressPieView(
                    progress: store.projectProgress(projectId: project.id),
                    size: 13.5,
                    color: ThingsTheme.secondaryText,
                    ringWidth: 1.15
                )
                .frame(width: 18, height: 18)

                Text(project.title)
                    .font(ThingsTheme.sidebarItemFont())
                    .foregroundStyle(ThingsTheme.primaryText)
                    .lineLimit(1)

                Spacer()
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4.5)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(isSelected ? ThingsTheme.sidebarSelection : Color.clear)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(isDrop ? ThingsTheme.thingsBlue : Color.clear, lineWidth: 1.5)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .dropDestination(for: String.self) { items, _ in
            guard let payload = items.first,
                  payload.hasPrefix("todo:"),
                  let todoId = UUID(uuidString: String(payload.dropFirst(5))) else { return false }
            store.batchMove([todoId], to: .project(project.id))
            return true
        } isTargeted: { targeted in
            dropTargetedSelection = targeted ? selection : (dropTargetedSelection == selection ? nil : dropTargetedSelection)
        }
        .contextMenu {
            Button("Complete Project") {
                store.completeProject(project.id)
            }
            Button(project.schedule.isSomeday ? "Move to Anytime" : "Move to Someday") {
                store.updateProject(project.id) {
                    $0.schedule = $0.schedule.isSomeday ? .anytime : .someday
                }
            }
            Divider()
            Button("Delete Project", role: .destructive) {
                store.trashProject(project.id)
                if windowState.selection == selection {
                    windowState.navigate(to: .smartList(.today))
                }
            }
        }
    }
}
