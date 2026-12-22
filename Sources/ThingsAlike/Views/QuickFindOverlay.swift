import SwiftUI
import ThingsCore

struct QuickFindOverlay: View {
    @Environment(ThingsStore.self) private var store
    @Environment(WindowState.self) private var windowState

    @State private var query: String
    @State private var highlightedIndex: Int = 0
    @FocusState private var isSearchFocused: Bool

    init(initialQuery: String = "") {
        _query = State(initialValue: initialQuery)
    }

    private var results: [SearchResult] {
        store.search(query: query)
    }

    var body: some View {
        ZStack(alignment: .top) {
            Color.black.opacity(0.14)
                .ignoresSafeArea()
                .onTapGesture {
                    dismiss()
                }

            VStack(spacing: 0) {
                HStack(spacing: 10) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 16, weight: .medium))
                        .foregroundStyle(ThingsTheme.secondaryText)

                    TextField("Quick Find", text: $query)
                        .textFieldStyle(.plain)
                        .font(.system(size: 17, weight: .regular))
                        .foregroundStyle(ThingsTheme.primaryText)
                        .focused($isSearchFocused)
                        .onSubmit {
                            activateSelected()
                        }
                        .onKeyPress(.downArrow) {
                            if !results.isEmpty {
                                highlightedIndex = min(highlightedIndex + 1, results.count - 1)
                            }
                            return .handled
                        }
                        .onKeyPress(.upArrow) {
                            if !results.isEmpty {
                                highlightedIndex = max(highlightedIndex - 1, 0)
                            }
                            return .handled
                        }
                        .onKeyPress(.escape) {
                            dismiss()
                            return .handled
                        }

                    if !query.isEmpty {
                        Button {
                            query = ""
                            highlightedIndex = 0
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(ThingsTheme.tertiaryText)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 14)

                Divider()

                if results.isEmpty {
                    Text("No matching items")
                        .font(.system(size: 13.5))
                        .foregroundStyle(ThingsTheme.tertiaryText)
                        .padding(.vertical, 28)
                } else {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(spacing: 1) {
                                ForEach(Array(results.enumerated()), id: \.element.id) { index, result in
                                    resultRow(result, isHighlighted: index == highlightedIndex)
                                        .id(index)
                                        .onTapGesture {
                                            navigate(to: result)
                                        }
                                }
                            }
                            .padding(6)
                        }
                        .frame(maxHeight: 340)
                        .onChange(of: highlightedIndex) { _, newIdx in
                            proxy.scrollTo(newIdx, anchor: .center)
                        }
                    }
                }
            }
            .frame(width: 480)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(ThingsTheme.popoverBackground)
                    .shadow(color: Color.black.opacity(0.22), radius: 28, x: 0, y: 12)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(ThingsTheme.cardBorder, lineWidth: 0.75)
            )
            .padding(.top, 92)
        }
        .onChange(of: query) { _, _ in
            highlightedIndex = 0
        }
        .onAppear {
            isSearchFocused = true
        }
    }

    private func resultRow(_ result: SearchResult, isHighlighted: Bool) -> some View {
        HStack(spacing: 10) {
            resultIcon(result.kind)
                .frame(width: 18, height: 18)

            VStack(alignment: .leading, spacing: 1) {
                Text(result.title.isEmpty ? "Untitled" : result.title)
                    .font(.system(size: 13.5, weight: .regular))
                    .foregroundStyle(isHighlighted ? .white : ThingsTheme.primaryText)
                    .lineLimit(1)
                if !result.subtitle.isEmpty {
                    Text(result.subtitle)
                        .font(.system(size: 11))
                        .foregroundStyle(isHighlighted ? Color.white.opacity(0.8) : ThingsTheme.secondaryText)
                        .lineLimit(1)
                }
            }

            Spacer()

            if isHighlighted {
                Text("↩")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.85))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(isHighlighted ? ThingsTheme.thingsBlue : Color.clear)
        )
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private func resultIcon(_ kind: SearchResultKind) -> some View {
        switch kind {
        case .smartList(let list):
            SmartListIcon(list, size: 15)
        case .area:
            AreaCubeIcon(size: 14)
        case .project(let pid):
            ProgressPieView(progress: store.projectProgress(projectId: pid), size: 14)
        case .heading:
            Image(systemName: "text.alignleft")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(ThingsTheme.thingsBlue)
        case .tag:
            Image(systemName: "tag.fill")
                .font(.system(size: 12))
                .foregroundStyle(ThingsTheme.thingsBlue)
        case .todo(_, _, let isLogged):
            Image(systemName: isLogged ? "checkmark.square.fill" : "square")
                .font(.system(size: 13))
                .foregroundStyle(isLogged ? ThingsTheme.thingsBlue : ThingsTheme.checkboxBorder)
        }
    }

    private func activateSelected() {
        guard !results.isEmpty else { return }
        let safeIndex = min(highlightedIndex, results.count - 1)
        navigate(to: results[safeIndex])
    }

    private func navigate(to result: SearchResult) {
        switch result.kind {
        case .smartList(let list):
            windowState.navigate(to: .smartList(list))
        case .area(let areaId):
            windowState.navigate(to: .area(areaId))
        case .project(let projectId):
            windowState.navigate(to: .project(projectId))
        case .heading(let projectId, _):
            windowState.navigate(to: .project(projectId))
        case .tag(let tagId):
            windowState.navigate(to: .tag(tagId))
        case .todo(let todoId, let projectId, let isLogged):
            if isLogged {
                windowState.navigate(to: .smartList(.logbook))
            } else if let projectId {
                windowState.navigate(to: .project(projectId))
            } else if let todo = store.todo(by: todoId) {
                if todo.schedule.isInbox {
                    windowState.navigate(to: .smartList(.inbox))
                } else if todo.schedule.isDueTodayOrEarlier(referenceDate: store.now) || todo.schedule.isEvening {
                    windowState.navigate(to: .smartList(.today))
                } else if todo.schedule.isSomeday {
                    windowState.navigate(to: .smartList(.someday))
                } else {
                    windowState.navigate(to: .smartList(.anytime))
                }
            }
            windowState.selectedTodoIds = [todoId]
            windowState.expandedTodoId = todoId
        }
        dismiss()
    }

    private func dismiss() {
        windowState.showQuickFind = false
        windowState.quickFindInitialQuery = ""
    }
}
