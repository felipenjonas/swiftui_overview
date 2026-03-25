import SwiftUI
import AppKit

struct ContentView: View {
    @StateObject private var manager = ClipboardManager()
    @State private var selectedFilter: ItemType? = nil
    @State private var selectedItemID: ClipboardItem.ID?
    @State private var searchText = ""
    @State private var showClearConfirmation = false

    private static let rowDateFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.timeStyle = .short
        formatter.dateStyle = .short
        return formatter
    }()

    private var filteredItems: [ClipboardItem] {
        manager.items.filter { item in
            let matchesFilter = selectedFilter == nil || item.type == selectedFilter
            let normalizedQuery = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
            let matchesSearch: Bool

            if normalizedQuery.isEmpty {
                matchesSearch = true
            } else {
                switch item.type {
                case .text:
                    matchesSearch = item.textContent?.localizedCaseInsensitiveContains(normalizedQuery) == true
                case .image:
                    matchesSearch = "image".localizedCaseInsensitiveContains(normalizedQuery)
                }
            }

            return matchesFilter && matchesSearch
        }
    }

    private var selectedItem: ClipboardItem? {
        guard let selectedItemID else { return nil }
        return manager.items.first { $0.id == selectedItemID }
    }

    var body: some View {
        NavigationSplitView {
            List(selection: $selectedItemID) {
                ForEach(filteredItems) { item in
                    row(for: item)
                        .tag(item.id)
                        .contextMenu {
                            Button("Copy") {
                                manager.copyItemBack(item)
                            }

                            Button(item.isPinned ? "Unpin" : "Pin") {
                                manager.togglePin(item)
                            }

                            Divider()

                            Button("Delete", role: .destructive) {
                                manager.deleteItem(item)
                            }
                        }
                }
            }
            .listStyle(.sidebar)
            .searchable(text: $searchText, prompt: "Search clipboard")
            .toolbar {
                ToolbarItemGroup(placement: .primaryAction) {
                    Picker("Filter", selection: $selectedFilter) {
                        Text("All").tag(nil as ItemType?)
                        Text("Text").tag(ItemType.text)
                        Text("Images").tag(ItemType.image)
                    }
                    .pickerStyle(.segmented)
                    .frame(width: 220)

                    Stepper("Max \(manager.maxItems)", value: $manager.maxItems, in: 10...500, step: 10)
                        .frame(width: 150)

                    Button(role: .destructive) {
                        showClearConfirmation = true
                    } label: {
                        Label("Clear", systemImage: "trash")
                    }
                    .help("Clear non-pinned clipboard history")
                }
            }
            .confirmationDialog("Clear history?", isPresented: $showClearConfirmation, titleVisibility: .visible) {
                Button("Clear Non-Pinned", role: .destructive) {
                    manager.clearHistory(keepingPinned: true)
                    if selectedItem == nil {
                        selectedItemID = nil
                    }
                }

                Button("Clear Everything", role: .destructive) {
                    manager.clearHistory(keepingPinned: false)
                    selectedItemID = nil
                }

                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Choose whether pinned items should be kept.")
            }
        } detail: {
            detailView
        }
        .frame(minWidth: 860, minHeight: 520)
        .onChange(of: manager.items.map { $0.id }) { _ in
            if let selectedItemID,
               !manager.items.contains(where: { $0.id == selectedItemID }) {
                self.selectedItemID = nil
            }
        }
    }

    @ViewBuilder
    private func row(for item: ClipboardItem) -> some View {
        HStack(spacing: 10) {
            Image(systemName: item.type == .text ? "text.alignleft" : "photo")
                .foregroundStyle(item.type == .text ? .blue : .green)

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.type == .text ? "Text" : "Image")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    if item.isPinned {
                        Image(systemName: "pin.fill")
                            .font(.caption2)
                            .foregroundStyle(.orange)
                    }
                }

                if item.type == .text {
                    Text(item.previewText)
                        .lineLimit(2)
                } else if let image = item.image {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fill)
                        .frame(width: 44, height: 44)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 6))
                }
            }

            Spacer(minLength: 8)

            Text(Self.rowDateFormatter.string(from: item.date))
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .contentShape(Rectangle())
        .onTapGesture {
            selectedItemID = item.id
            manager.copyItemBack(item)
        }
        .padding(.vertical, 3)
    }

    @ViewBuilder
    private var detailView: some View {
        if let item = selectedItem {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(item.type == .text ? "Text item" : "Image item")
                        .font(.headline)

                    if item.isPinned {
                        Label("Pinned", systemImage: "pin.fill")
                            .font(.caption)
                            .foregroundStyle(.orange)
                    }

                    Spacer()

                    Text(Self.rowDateFormatter.string(from: item.date))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if item.type == .text {
                    ScrollView {
                        Text(item.textContent ?? "")
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                } else if let image = item.image {
                    GeometryReader { geometry in
                        Image(nsImage: image)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: geometry.size.width, maxHeight: geometry.size.height)
                    }
                }

                Divider()

                HStack {
                    Button("Copy Again") {
                        manager.copyItemBack(item)
                    }

                    Button(item.isPinned ? "Unpin" : "Pin") {
                        manager.togglePin(item)
                    }

                    Button("Delete", role: .destructive) {
                        manager.deleteItem(item)
                    }

                    Spacer()
                }
            }
            .padding()
        } else {
            ContentUnavailableView(
                "No Selection",
                systemImage: "clipboard",
                description: Text("Select an item to preview and copy it back to your clipboard.")
            )
        }
    }
}

#Preview {
    ContentView()
}
