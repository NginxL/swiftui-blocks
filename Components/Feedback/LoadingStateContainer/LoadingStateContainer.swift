// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A container that shows a placeholder, the loaded content, an empty state or a failure with
/// a Retry button, from one ``LoadingStateContainerPhase``.
///
/// Pass the phase yourself, or let the container run an async closure and turn what it returns
/// into a phase: a value is content, an empty collection is empty and a thrown error is a failure
/// that shows the error's `localizedDescription`. Retry starts a new run, and does nothing while
/// one is loading; changing `id` cancels the run in flight and starts a new one. A run that is
/// cancelled, or replaced, changes nothing.
///
/// The phases crossfade. While loading, the placeholder is redacted and a band of the system
/// background color sweeps across it, so give it a plain background, like a `List` with the
/// `.plain` style; with Reduce Motion on it stays still. It ignores touches and reads as
/// "Loading" to VoiceOver, which also announces a failure and an empty result. Inside a
/// `NavigationStack`, a large title fades with the list under it during the crossfade; a header
/// outside the container stays put.
struct LoadingStateContainer<Value, Content: View, Placeholder: View>: View {
    private let suppliedPhase: LoadingStateContainerPhase<Value>?
    private let retryAction: (() -> Void)?
    private let load: (@MainActor () async throws -> Value)?
    private let id: AnyHashable
    private let emptySymbol: String
    private let emptyTitle: LocalizedStringResource
    private let emptyMessage: LocalizedStringResource
    private let redactsPlaceholder: Bool
    private let content: (Value) -> Content
    private let placeholder: Placeholder

    @State private var run = LoadingStateContainerRun<Value>()

    /// Creates a container that shows the phase you give it.
    ///
    /// - Parameters:
    ///   - phase: The phase to show. Change it to move to another one.
    ///   - emptySymbol: The SF Symbol of the empty state.
    ///   - emptyTitle: The headline of the empty state, like "No articles".
    ///   - emptyMessage: The line under the empty title that says why or what to do.
    ///   - redactsPlaceholder: Whether the placeholder is redacted and shimmers. Turn it off for
    ///     a placeholder that is already drawn as a skeleton or a spinner.
    ///   - retry: Runs when Retry is tapped. Without it, a failure shows no button.
    ///   - content: The view of the loaded value.
    ///   - placeholder: The view shown while loading, usually the content with made-up values.
    init(
        phase: LoadingStateContainerPhase<Value>,
        emptySymbol: String = "tray",
        emptyTitle: LocalizedStringResource = "Nothing here yet",
        emptyMessage: LocalizedStringResource = "When there is something to show, it appears here.",
        redactsPlaceholder: Bool = true,
        retry: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Value) -> Content,
        @ViewBuilder placeholder: () -> Placeholder
    ) {
        self.suppliedPhase = phase
        self.retryAction = retry
        self.load = nil
        self.id = 0
        self.emptySymbol = emptySymbol
        self.emptyTitle = emptyTitle
        self.emptyMessage = emptyMessage
        self.redactsPlaceholder = redactsPlaceholder
        self.content = content
        self.placeholder = placeholder()
    }

    /// Creates a container that loads its value by running `load` when it appears.
    ///
    /// - Parameters:
    ///   - id: A value that runs `load` again when it changes, cancelling the run in flight,
    ///     like the one of `task(id:)`.
    ///   - emptySymbol: The SF Symbol of the empty state.
    ///   - emptyTitle: The headline of the empty state, like "No articles".
    ///   - emptyMessage: The line under the empty title that says why or what to do.
    ///   - redactsPlaceholder: Whether the placeholder is redacted and shimmers. Turn it off for
    ///     a placeholder that is already drawn as a skeleton or a spinner.
    ///   - load: Returns the value, or throws to show a failure with the error's
    ///     `localizedDescription`. An empty collection shows the empty state. Leaving the screen
    ///     cancels it, and a cancelled run changes nothing.
    ///   - content: The view of the loaded value.
    ///   - placeholder: The view shown while loading, usually the content with made-up values.
    init(
        id: AnyHashable = 0,
        emptySymbol: String = "tray",
        emptyTitle: LocalizedStringResource = "Nothing here yet",
        emptyMessage: LocalizedStringResource = "When there is something to show, it appears here.",
        redactsPlaceholder: Bool = true,
        load: @escaping @MainActor () async throws -> Value,
        @ViewBuilder content: @escaping (Value) -> Content,
        @ViewBuilder placeholder: () -> Placeholder
    ) {
        self.suppliedPhase = nil
        self.retryAction = nil
        self.load = load
        self.id = id
        self.emptySymbol = emptySymbol
        self.emptyTitle = emptyTitle
        self.emptyMessage = emptyMessage
        self.redactsPlaceholder = redactsPlaceholder
        self.content = content
        self.placeholder = placeholder()
    }

    private var phase: LoadingStateContainerPhase<Value> {
        suppliedPhase ?? run.phase
    }

    private var canRetry: Bool {
        load != nil || retryAction != nil
    }

    var body: some View {
        ZStack {
            switch phase {
            case .loading:
                placeholder
                    .modifier(LoadingStateContainerShimmer(isActive: redactsPlaceholder))
                    .allowsHitTesting(false)
                    .accessibilityRepresentation {
                        Text("Loading")
                    }
                    .transition(.opacity)
            case .content(let value):
                content(value)
                    .transition(.opacity)
            case .empty:
                scrollingIfNeeded(ContentUnavailableView {
                    Label {
                        Text(emptyTitle)
                    } icon: {
                        Image(systemName: emptySymbol)
                    }
                } description: {
                    Text(emptyMessage)
                })
                .transition(.opacity)
            case .failure(let message):
                scrollingIfNeeded(ContentUnavailableView {
                    Label("Something went wrong", systemImage: "exclamationmark.triangle")
                } description: {
                    Text(message)
                } actions: {
                    if canRetry {
                        Button(action: retry) {
                            Text("Retry")
                                .padding(13)
                                .contentShape(.rect)
                                .padding(-13)
                        }
                        .buttonStyle(.bordered)
                    }
                })
                .transition(.opacity)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .animation(.easeInOut(duration: 0.3), value: phase.kind)
        .onChange(of: phase.kind) {
            announce(phase)
        }
        .onChange(of: id) {
            run.reload()
        }
        .task(id: run.attempt) {
            guard let load, run.phase.kind == .loading else { return }
            let attempt = run.attempt
            let result: Result<Value, any Error>
            do {
                result = .success(try await load())
            } catch {
                result = .failure(error)
            }
            guard !Task.isCancelled else { return }
            run.finish(result, of: attempt)
        }
    }

    private func scrollingIfNeeded(_ view: some View) -> some View {
        ViewThatFits(in: .vertical) {
            view
            ScrollView {
                view
            }
        }
    }

    private func retry() {
        if let retryAction {
            retryAction()
        } else {
            _ = run.retry()
        }
    }

    private func announce(_ phase: LoadingStateContainerPhase<Value>) {
        switch phase {
        case .empty:
            AccessibilityNotification.Announcement(String(localized: emptyTitle)).post()
        case .failure(let message):
            AccessibilityNotification.Announcement(String(localized: message)).post()
        case .loading, .content:
            break
        }
    }
}

/// What a ``LoadingStateContainer`` shows.
nonisolated enum LoadingStateContainerPhase<Value> {
    /// The value is on its way: the placeholder shows.
    case loading
    /// The value arrived and has something to show.
    case content(Value)
    /// The value arrived with nothing to show.
    case empty
    /// The value could not be loaded, for the reason given.
    case failure(LocalizedStringResource)

    /// The four phases without their values.
    enum Kind {
        case loading, content, empty, failure
    }

    /// Which phase this is, without its value.
    var kind: Kind {
        switch self {
        case .loading: .loading
        case .content: .content
        case .empty: .empty
        case .failure: .failure
        }
    }
}

nonisolated extension LoadingStateContainerPhase: Equatable where Value: Equatable {}

/// The rules of a ``LoadingStateContainer`` that turn what a load returns into a phase.
nonisolated enum LoadingStateContainerLogic {
    /// The phase of a loaded value: empty for an empty collection, content for anything else.
    static func phase<Value>(for value: Value) -> LoadingStateContainerPhase<Value> {
        if let collection = value as? any Collection, collection.isEmpty {
            return .empty
        }
        return .content(value)
    }

    /// The phase of a thrown error: a failure with its description.
    ///
    /// A `CancellationError` is a failure too, because a run that was really cancelled never
    /// reaches here, and one thrown by a task someone else cancelled must not leave the
    /// placeholder up for good.
    static func phase<Value>(for error: any Error) -> LoadingStateContainerPhase<Value> {
        .failure("\(error.localizedDescription)")
    }
}

/// The run a ``LoadingStateContainer`` owns when it loads its own value.
nonisolated struct LoadingStateContainerRun<Value> {
    /// The phase to show.
    private(set) var phase = LoadingStateContainerPhase<Value>.loading
    /// Counts the runs, so a result of a replaced run can be told apart and dropped.
    private(set) var attempt = 0

    /// Starts a new run unless one is loading. Returns whether it did.
    mutating func retry() -> Bool {
        guard phase.kind != .loading else { return false }
        reload()
        return true
    }

    /// Starts a new run, replacing the one in flight.
    mutating func reload() {
        phase = .loading
        attempt += 1
    }

    /// Shows what a run returned, unless a newer run replaced it.
    mutating func finish(_ result: Result<Value, any Error>, of attempt: Int) {
        guard attempt == self.attempt else { return }
        switch result {
        case .success(let value):
            phase = LoadingStateContainerLogic.phase(for: value)
        case .failure(let error):
            phase = LoadingStateContainerLogic.phase(for: error)
        }
    }
}

private struct LoadingStateContainerShimmer: ViewModifier {
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let period: TimeInterval = 1.5

    func body(content: Content) -> some View {
        if isActive {
            let period = period
            content
                .redacted(reason: .placeholder)
                .overlay {
                    if !reduceMotion {
                        TimelineView(.animation) { context in
                            let progress = context.date.timeIntervalSinceReferenceDate
                                .truncatingRemainder(dividingBy: period) / period
                            let center = progress * 2.2 - 0.6
                            LinearGradient(
                                colors: [.clear, Color(.systemBackground).opacity(0.7), .clear],
                                startPoint: UnitPoint(x: center - 0.4, y: 0.5),
                                endPoint: UnitPoint(x: center + 0.4, y: 0.5)
                            )
                        }
                        .allowsHitTesting(false)
                    }
                }
        } else {
            content
        }
    }
}

// MARK: - Demo

private struct LoadingStateContainerDemoArticle: Identifiable {
    let id: Int
    let title: String
    let source: String
    let minutes: Int
    let symbol: String
    let color: Color

    static let samples = [
        Self(id: 1, title: "Why slow mornings make better days", source: "Field Notes", minutes: 6, symbol: "sun.horizon.fill", color: .orange),
        Self(id: 2, title: "A beginner's map of the night sky", source: "Open Orbit", minutes: 9, symbol: "moon.stars.fill", color: .indigo),
        Self(id: 3, title: "Growing herbs on a small balcony", source: "Green Corner", minutes: 4, symbol: "leaf.fill", color: .green),
        Self(id: 4, title: "The quiet comeback of the paper notebook", source: "Desk Weekly", minutes: 7, symbol: "book.closed.fill", color: .brown),
        Self(id: 5, title: "How tides keep time on the coast", source: "Shoreline", minutes: 5, symbol: "water.waves", color: .teal),
        Self(id: 6, title: "Cooking one pot meals for a busy week", source: "Kitchen Table", minutes: 8, symbol: "frying.pan.fill", color: .red),
    ]

    static let placeholders = (1...6).map {
        Self(id: $0, title: "A placeholder article title", source: "Source", minutes: 5, symbol: "circle.fill", color: Color(.systemGray4))
    }
}

private enum LoadingStateContainerDemoOutcome: CaseIterable {
    case articles, nothing, failure

    var title: LocalizedStringResource {
        switch self {
        case .articles: "Articles"
        case .nothing: "Nothing"
        case .failure: "An error"
        }
    }

    var next: Self {
        switch self {
        case .articles: .nothing
        case .nothing: .failure
        case .failure: .articles
        }
    }
}

private struct LoadingStateContainerDemoError: LocalizedError {
    var errorDescription: String? {
        String(localized: "The server took too long to answer. Check your connection and try again.")
    }
}

struct LoadingStateContainerDemo: View {
    @State private var outcome = LoadingStateContainerDemoOutcome.articles
    @State private var reloads = 0
    @ScaledMetric(relativeTo: .headline) private var iconSize = 44
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Reading List")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 20)
                .padding(.top, 8)

            LoadingStateContainer(
                id: reloads,
                emptySymbol: "newspaper",
                emptyTitle: "No saved articles",
                emptyMessage: "Articles you save to read later show up here."
            ) {
                try await articles(for: outcome)
            } content: { articles in
                list(of: articles)
            } placeholder: {
                list(of: LoadingStateContainerDemoArticle.placeholders)
            }
            .safeAreaInset(edge: .bottom) {
                controls
            }
        }
        .contentShape(.rect)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.8))
                guard !Task.isCancelled, isAutoPlaying else { return }
                outcome = outcome.next
                reloads += 1
            }
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("The next load returns")
                .font(.footnote)
                .foregroundStyle(.secondary)

            if dynamicTypeSize.isAccessibilitySize {
                picker.pickerStyle(.menu)
            } else {
                picker.pickerStyle(.segmented)
            }

            Button {
                reloads += 1
            } label: {
                Label("Reload", systemImage: "arrow.clockwise")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(16)
        .background(.regularMaterial, in: .rect(cornerRadius: 24))
        .padding(.horizontal, 16)
        .padding(.bottom, 8)
    }

    private var picker: some View {
        Picker(selection: $outcome) {
            ForEach(LoadingStateContainerDemoOutcome.allCases, id: \.self) { outcome in
                Text(outcome.title)
            }
        } label: {
            Text("The next load returns")
        }
    }

    private func list(of articles: [LoadingStateContainerDemoArticle]) -> some View {
        List(articles) { article in
            HStack(spacing: 14) {
                Image(systemName: article.symbol)
                    .font(.title3)
                    .foregroundStyle(.white)
                    .frame(width: iconSize, height: iconSize)
                    .background(article.color.gradient, in: .rect(cornerRadius: 12))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(article.title)
                        .font(.headline)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 2)

                    Text("\(article.source) · \(article.minutes) min read")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.vertical, 4)
            .accessibilityElement(children: .combine)
        }
        .listStyle(.plain)
    }

    private func articles(for outcome: LoadingStateContainerDemoOutcome) async throws -> [LoadingStateContainerDemoArticle] {
        try await Task.sleep(for: .seconds(0.7))
        switch outcome {
        case .articles:
            return LoadingStateContainerDemoArticle.samples
        case .nothing:
            return []
        case .failure:
            throw LoadingStateContainerDemoError()
        }
    }
}

/// Only for this demo: it sees every touch begin and lets it through to what was touched.
private struct DemoTouchObserver: UIGestureRecognizerRepresentable {
    let onTouch: () -> Void

    func makeUIGestureRecognizer(context: Context) -> Recognizer {
        let recognizer = Recognizer()
        recognizer.onTouch = onTouch
        return recognizer
    }

    final class Recognizer: UIGestureRecognizer {
        var onTouch: () -> Void = {}

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
            super.touchesBegan(touches, with: event)
            onTouch()
            state = .failed
        }
    }
}

#Preview {
    LoadingStateContainerDemo()
}
