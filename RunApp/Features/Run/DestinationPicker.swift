import SwiftUI

/// Toolbar run-destination picker with type-to-search, like Xcode's run-destination menu.
/// A SwiftUI `Picker` is an `NSMenu` and cannot host a search field, so this is a button plus a popover.
struct DestinationPicker: View {
    let destinations: [Destination]
    @Binding var selection: Destination.ID?

    @State private var isPresented = false

    private var selected: Destination? {
        destinations.first { $0.id == selection }
    }

    var body: some View {
        Button {
            isPresented.toggle()
        } label: {
            HStack(spacing: 5) {
                if let selected {
                    Image(systemName: selected.symbolName)
                    Text(selected.displayName)
                } else {
                    Text("No Destination")
                        .foregroundStyle(.secondary)
                }
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
        }
        .accessibilityLabel("Destination")
        .accessibilityValue(selected?.displayName ?? "None")
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            DestinationSearchList(destinations: destinations, selection: $selection) {
                isPresented = false
            }
        }
    }
}

/// Popover content: a filter field, then the grouped destinations. ↑/↓ move the highlight,
/// Return picks it, Escape closes.
struct DestinationSearchList: View {
    let destinations: [Destination]
    @Binding var selection: Destination.ID?
    let dismiss: () -> Void

    @State private var query = ""
    @State private var highlightID: Destination.ID?
    @FocusState private var fieldFocused: Bool

    private var groups: [DestinationGroup] {
        DestinationGroup.groups(for: destinations, matching: query)
    }

    private var visibleIDs: [Destination.ID] {
        groups.flatMap { $0.destinations.map(\.id) }
    }

    /// Returns `highlight` when it is still in `visible`, else the first visible ID.
    /// Keeps a stale highlight (a device that disappeared, or a `selection` that is not listed)
    /// from being chosen by Return. `nil` when nothing is visible.
    static func resolvedHighlight(_ highlight: Destination.ID?, visible: [Destination.ID]) -> Destination.ID? {
        if let highlight, visible.contains(highlight) {
            return highlight
        }
        return visible.first
    }

    var body: some View {
        VStack(spacing: 0) {
            searchField
                .padding(8)
            Divider()
            if groups.isEmpty {
                ContentUnavailableView.search(text: query)
                    .frame(maxWidth: .infinity, minHeight: 120)
            } else {
                list
            }
        }
        .frame(width: 340)
        .frame(maxHeight: 460)
        .onAppear {
            query = ""
            highlightID = Self.resolvedHighlight(selection, visible: visibleIDs)
            fieldFocused = true
        }
        .onChange(of: query) {
            highlightID = visibleIDs.first
        }
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField("Filter destinations", text: $query)
                .textFieldStyle(.plain)
                .focused($fieldFocused)
                .accessibilityLabel("Filter destinations")
                .onKeyPress(.downArrow) {
                    moveHighlight(by: 1)
                    return .handled
                }
                .onKeyPress(.upArrow) {
                    moveHighlight(by: -1)
                    return .handled
                }
                .onKeyPress(.return) {
                    if let id = Self.resolvedHighlight(highlightID, visible: visibleIDs) {
                        choose(id)
                    }
                    return .handled
                }
                .onKeyPress(.escape) {
                    dismiss()
                    return .handled
                }
            if !query.isEmpty {
                Button("Clear", systemImage: "xmark.circle.fill") { query = "" }
                    .labelStyle(.iconOnly)
                    .buttonStyle(.plain)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(.quaternary.opacity(0.6), in: RoundedRectangle(cornerRadius: 6))
    }

    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(groups) { group in
                        Text(group.title)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .padding(.horizontal, 10)
                            .padding(.top, 8)
                            .padding(.bottom, 2)
                            .accessibilityAddTraits(.isHeader)
                        ForEach(group.destinations) { destination in
                            row(destination, title: group.itemTitle(destination))
                                .id(destination.id)
                        }
                    }
                }
                .padding(.horizontal, 5)
                .padding(.bottom, 6)
            }
            .onChange(of: highlightID) { _, id in
                if let id {
                    proxy.scrollTo(id)
                }
            }
            .onAppear {
                if let highlightID {
                    proxy.scrollTo(highlightID, anchor: .center)
                }
            }
        }
    }

    private func row(_ destination: Destination, title: String) -> some View {
        let isHighlighted = destination.id == highlightID
        let isSelected = destination.id == selection
        return Button {
            choose(destination.id)
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.semibold))
                    .opacity(isSelected ? 1 : 0)
                    .frame(width: 12)
                    .accessibilityHidden(true)
                Image(systemName: destination.symbolName)
                    .frame(width: 18)
                    .accessibilityHidden(true)
                Text(title)
                    .lineLimit(1)
                    .truncationMode(.middle)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .foregroundStyle(isHighlighted ? Color.white : Color.primary)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(isHighlighted ? Color.accentColor : .clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            if hovering {
                highlightID = destination.id
            }
        }
        .accessibilityLabel(title)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func moveHighlight(by offset: Int) {
        let ids = visibleIDs
        guard !ids.isEmpty else { return }
        guard let current = highlightID, let index = ids.firstIndex(of: current) else {
            highlightID = offset > 0 ? ids.first : ids.last
            return
        }
        highlightID = ids[min(max(index + offset, 0), ids.count - 1)]
    }

    private func choose(_ id: Destination.ID) {
        selection = id
        dismiss()
    }
}
