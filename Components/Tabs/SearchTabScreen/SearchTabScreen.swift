// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

@available(iOS 26, *)
nonisolated struct SearchTabScreenTab<Value: Hashable>: Identifiable {
    let title: LocalizedStringResource
    let systemImage: String
    let value: Value

    var id: Value { value }
}

@available(iOS 26, *)
nonisolated enum SearchTabScreenLogic {
    private static let options: String.CompareOptions = [.caseInsensitive, .diacriticInsensitive]

    static func filter<Item>(_ items: [Item], query: String, text: (Item) -> String) -> [Item] {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }
        return items.filter { item in
            let haystack = text(item)
            return words.allSatisfy { haystack.range(of: $0, options: options) != nil }
        }
    }

    static func recording(_ search: String, in recents: [String], limit: Int) -> [String] {
        let search = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !search.isEmpty else { return recents }
        let others = recents.filter { $0.compare(search, options: options) != .orderedSame }
        return Array(([search] + others).prefix(max(limit, 0)))
    }
}

/// A tab view with a search tab that filters a list and remembers recent searches.
///
/// The search tab uses the system's search role, so on iOS 26 it sits apart from the other
/// tabs and turns the tab bar into a search field when selected, with the keyboard up. Before
/// anything is typed it lists the recent searches; a tap on one searches it again, and a swipe
/// deletes it. A search is remembered when it is submitted or when one of its results is
/// opened. Matching ignores case and diacritics, and every word of the query has to appear.
@available(iOS 26, *)
struct SearchTabScreen<Value: Hashable, Item: Identifiable & Hashable, Content: View, Row: View, Detail: View>: View {
    /// The ordinary tabs, in order.
    let tabs: [SearchTabScreenTab<Value>]
    /// The value of the search tab, which the system draws apart from the others.
    let searchValue: Value
    /// The value of the tab on screen. The tab bar writes it when a tab is chosen.
    @Binding var selection: Value
    /// Everything the search tab can find.
    let items: [Item]
    /// The text of an item that a search looks in, such as its title and its author.
    let searchableText: (Item) -> String
    /// The recent searches, newest first. The screen writes it, so keep it wherever it should last.
    @Binding var recentSearches: [String]
    /// The most recent searches kept. Older ones are dropped.
    var recentLimit = 6
    /// The title of the search tab and of its screen.
    var searchTitle: LocalizedStringResource = "Search"
    /// The text shown in the empty search field.
    var prompt: LocalizedStringResource = "Search"
    /// The screen of each ordinary tab, for its value.
    @ViewBuilder let content: (Value) -> Content
    /// The row of a result in the list.
    @ViewBuilder let row: (Item) -> Row
    /// The screen pushed when a result is opened.
    @ViewBuilder let detail: (Item) -> Detail

    @State private var query = ""
    @State private var path: [Item] = []

    private var results: [Item] {
        SearchTabScreenLogic.filter(items, query: query, text: searchableText)
    }

    var body: some View {
        TabView(selection: $selection) {
            ForEach(tabs) { tab in
                Tab(tab.title, systemImage: tab.systemImage, value: tab.value) {
                    content(tab.value)
                }
            }

            Tab(searchTitle, systemImage: "magnifyingglass", value: searchValue, role: .search) {
                NavigationStack(path: $path) {
                    searchList
                        .navigationTitle(Text(searchTitle))
                        .navigationDestination(for: Item.self) { item in
                            detail(item)
                        }
                }
                .searchable(text: $query, prompt: Text(prompt))
                .onSubmit(of: .search) {
                    remember(query)
                }
                .onChange(of: path) { old, new in
                    if new.count > old.count {
                        remember(query)
                    }
                }
            }
        }
        .tabViewSearchActivation(.searchTabSelection)
    }

    @ViewBuilder
    private var searchList: some View {
        if query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            if recentSearches.isEmpty {
                ContentUnavailableView(
                    "No Recent Searches",
                    systemImage: "clock.arrow.circlepath",
                    description: Text("What you search for shows up here.")
                )
            } else {
                recentList
            }
        } else if results.isEmpty {
            ContentUnavailableView.search(text: query)
        } else {
            List(results) { item in
                NavigationLink(value: item) {
                    row(item)
                }
            }
        }
    }

    private var recentList: some View {
        List {
            Section {
                ForEach(recentSearches, id: \.self) { recent in
                    Button {
                        query = recent
                    } label: {
                        Label {
                            Text(recent)
                                .foregroundStyle(Color.primary)
                        } icon: {
                            Image(systemName: "clock.arrow.circlepath")
                                .foregroundStyle(Color.secondary)
                        }
                    }
                    .accessibilityHint("Searches again")
                }
                .onDelete { offsets in
                    recentSearches.remove(atOffsets: offsets)
                }
            } header: {
                HStack {
                    Text("Recent")

                    Spacer()

                    Button {
                        recentSearches.removeAll()
                    } label: {
                        Text("Clear")
                            .padding(13)
                            .contentShape(.rect)
                            .padding(-13)
                    }
                    .font(.subheadline)
                    .accessibilityLabel("Clear Recent Searches")
                }
            }
        }
    }

    private func remember(_ search: String) {
        recentSearches = SearchTabScreenLogic.recording(search, in: recentSearches, limit: recentLimit)
    }
}

// MARK: - Demo

@available(iOS 26, *)
struct SearchTabScreenDemo: View {
    private enum Screen: Hashable {
        case home, library, profile, search
    }

    private struct Book: Identifiable, Hashable {
        let title: String
        let author: String
        let symbol: String
        let color: Color
        var progress = 0.0

        var id: String { title }
    }

    private let books = [
        Book(title: "The Quiet Harbor", author: "Lena Morrow", symbol: "sailboat.fill", color: .teal, progress: 0.8),
        Book(title: "Café at Midnight", author: "Inés Valcárcel", symbol: "cup.and.saucer.fill", color: .brown, progress: 0.45),
        Book(title: "A Garden in Málaga", author: "Tomás Rubio", symbol: "leaf.fill", color: .green, progress: 0.1),
        Book(title: "Harbor Lights", author: "Owen Pell", symbol: "water.waves", color: .blue),
        Book(title: "The Paper Orchard", author: "Mira Achebe", symbol: "tree.fill", color: .orange),
        Book(title: "Northern Stars", author: "Ansel Frey", symbol: "sparkles", color: .indigo),
        Book(title: "Salt and Cedar", author: "Noor Haddad", symbol: "mountain.2.fill", color: .mint),
        Book(title: "The Clockmaker's Daughter", author: "Elsa Brandt", symbol: "clock.fill", color: .purple),
        Book(title: "Rain on Tin Roofs", author: "Kofi Mensah", symbol: "cloud.rain.fill", color: .cyan),
        Book(title: "Letters to the Lighthouse", author: "Ada Lindqvist", symbol: "envelope.fill", color: .pink),
    ]

    @State private var selection = Screen.home
    @State private var recentSearches = ["orchard", "Lena Morrow", "stars"]
    @ScaledMetric(relativeTo: .caption) private var columnWidth = 100.0

    var body: some View {
        SearchTabScreen(
            tabs: [
                SearchTabScreenTab(title: "Home", systemImage: "house.fill", value: .home),
                SearchTabScreenTab(title: "Library", systemImage: "books.vertical.fill", value: .library),
                SearchTabScreenTab(title: "Profile", systemImage: "person.crop.circle.fill", value: .profile),
            ],
            searchValue: .search,
            selection: $selection,
            items: books,
            searchableText: { "\($0.title) \($0.author)" },
            recentSearches: $recentSearches,
            prompt: "Titles, authors"
        ) { screen in
            switch screen {
            case .home: home
            case .library: library
            default: profile
            }
        } row: { book in
            HStack(spacing: 14) {
                cover(book, size: 44)

                VStack(alignment: .leading, spacing: 2) {
                    Text(book.title)
                        .font(.headline)

                    Text(book.author)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        } detail: { book in
            VStack(spacing: 18) {
                cover(book, size: 140)

                Text(book.title)
                    .font(.title.bold())
                    .multilineTextAlignment(.center)

                Text(book.author)
                    .font(.title3)
                    .foregroundStyle(.secondary)
            }
            .padding(24)
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    private var home: some View {
        NavigationStack {
            List {
                Section("Continue Reading") {
                    ForEach(books.prefix(3)) { book in
                        HStack(spacing: 14) {
                            cover(book, size: 52)

                            VStack(alignment: .leading, spacing: 6) {
                                Text(book.title)
                                    .font(.headline)

                                ProgressView(value: book.progress)
                                    .tint(book.color)
                            }
                        }
                    }
                }

                Section("New This Week") {
                    ForEach(books.suffix(4)) { book in
                        Label {
                            Text(book.title)
                        } icon: {
                            Image(systemName: book.symbol)
                                .foregroundStyle(book.color)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
            .navigationTitle("Home")
        }
    }

    private var library: some View {
        NavigationStack {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: columnWidth), spacing: 16, alignment: .top)], spacing: 20) {
                    ForEach(books) { book in
                        VStack(spacing: 8) {
                            cover(book, size: 100)

                            Text(book.title)
                                .font(.caption.weight(.semibold))
                                .multilineTextAlignment(.center)
                        }
                    }
                }
                .padding(20)
            }
            .navigationTitle("Library")
        }
    }

    private var profile: some View {
        NavigationStack {
            List {
                Section {
                    Label("Reading goal: 24 books", systemImage: "target")
                    Label("Finished this year: 17", systemImage: "checkmark.circle")
                    Label("Longest streak: 12 days", systemImage: "flame")
                }
            }
            .navigationTitle("Profile")
        }
    }

    private func cover(_ book: Book, size: CGFloat) -> some View {
        RoundedRectangle(cornerRadius: size / 6)
            .fill(book.color.gradient)
            .frame(width: size * 0.75, height: size)
            .overlay {
                Image(systemName: book.symbol)
                    .font(.system(size: size / 3))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)
    }
}

@available(iOS 26, *)
#Preview {
    SearchTabScreenDemo()
}
