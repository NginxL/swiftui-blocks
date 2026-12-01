// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A to-do checklist with a field to add tasks, a progress bar and a collapsible Completed section.
///
/// Tapping a row checks it: a line runs through its title from the leading edge, the title
/// fades and, a moment later, the row moves to Completed at the bottom. Rows checked one after
/// another wait and move together. Unchecking a row brings it back to its place in the array.
/// A swipe deletes a row. The same happens when ``items`` changes from outside. With Reduce
/// Motion the line fades in and rows change place without moving across the list. In a
/// right-to-left layout the line starts from the right. The checkbox and the bar take the tint.
struct TodoChecklist: View {
    /// The tasks, in order. The checklist writes it when a task is added, checked or deleted.
    @Binding var items: [TodoChecklistItem]
    /// The text shown in the empty field at the top.
    var prompt: LocalizedStringResource

    @State private var settled: Set<TodoChecklistItem.ID>
    @State private var draft = ""
    @State private var showsCompleted = true
    @FocusState private var isFieldFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let settleDelay = Duration.seconds(0.8)
    private let touchSlop: CGFloat = 13

    /// Creates a checklist over an array of tasks.
    ///
    /// - Parameters:
    ///   - items: The tasks, in order. Tasks already done start in the Completed section.
    ///   - prompt: The text shown in the empty field at the top.
    init(items: Binding<[TodoChecklistItem]>, prompt: LocalizedStringResource = "Add a task") {
        _items = items
        self.prompt = prompt
        _settled = State(initialValue: TodoChecklistLogic.doneIDs(in: items.wrappedValue))
    }

    private var doneIDs: Set<TodoChecklistItem.ID> { TodoChecklistLogic.doneIDs(in: items) }
    private var pendingIDs: Set<TodoChecklistItem.ID> { doneIDs.subtracting(settled) }

    var body: some View {
        let sections = TodoChecklistLogic.sections(of: items, settled: settled)
        let motion: Animation? = reduceMotion ? nil : .snappy

        List {
            Section {
                field
                ForEach(sections.open) { row($0) }
            } header: {
                if !items.isEmpty { progress }
            }

            if !sections.completed.isEmpty {
                Section {
                    if showsCompleted {
                        ForEach(sections.completed) { row($0) }
                    }
                } header: {
                    completedHeader(count: sections.completed.count)
                }
            }
        }
        .animation(motion, value: sections.open)
        .animation(motion, value: sections.completed)
        .animation(motion, value: showsCompleted)
        .onChange(of: doneIDs) { _, ids in
            settled.formIntersection(ids)
        }
        .task(id: pendingIDs) {
            guard !pendingIDs.isEmpty else { return }
            try? await Task.sleep(for: settleDelay)
            guard !Task.isCancelled else { return }
            settled.formUnion(doneIDs)
        }
    }

    private var field: some View {
        HStack(spacing: 12) {
            TextField(text: $draft, prompt: Text(prompt)) {
                Text(prompt)
            }
            .submitLabel(.done)
            .focused($isFieldFocused)
            .onSubmit(add)

            Button(action: add) {
                Image(systemName: "plus.circle.fill")
                    .font(.title2)
                    .padding(touchSlop)
                    .contentShape(.rect)
                    .padding(-touchSlop)
            }
            .buttonStyle(.borderless)
            .disabled(draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityLabel("Add task")
        }
    }

    private var progress: some View {
        let done = doneIDs.count

        return HStack(spacing: 12) {
            ProgressView(value: TodoChecklistLogic.progress(of: items))
                .animation(reduceMotion ? nil : .snappy, value: done)
                .accessibilityHidden(true)

            Text("\(done) of \(items.count)")
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .contentTransition(.numericText(value: Double(done)))
                .animation(reduceMotion ? nil : .snappy, value: done)
                .accessibilityLabel("Progress")
                .accessibilityValue(Text("\(done) of \(items.count) done"))
        }
        .textCase(nil)
        .padding(.bottom, 6)
    }

    private func completedHeader(count: Int) -> some View {
        Button {
            showsCompleted.toggle()
        } label: {
            HStack {
                Text("Completed")
                Text(count, format: .number)
                    .foregroundStyle(.secondary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.forward")
                    .rotationEffect(.degrees(showsCompleted ? 90 : 0))
                    .accessibilityHidden(true)
            }
            .font(.subheadline.weight(.semibold))
            .padding(.vertical, touchSlop)
            .contentShape(.rect)
            .padding(.vertical, -touchSlop)
        }
        .buttonStyle(.plain)
        .textCase(nil)
        .accessibilityLabel(Text("Completed, \(count)"))
        .accessibilityValue(showsCompleted ? Text("Expanded") : Text("Collapsed"))
    }

    private func row(_ item: TodoChecklistItem) -> some View {
        Button {
            TodoChecklistLogic.toggle(item.id, in: &items)
        } label: {
            HStack(spacing: 12) {
                Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(item.isDone ? AnyShapeStyle(.tint) : AnyShapeStyle(.tertiary))
                    .contentTransition(.symbolEffect(.replace))
                    .accessibilityHidden(true)

                Text(item.title)
                    .foregroundStyle(item.isDone ? .secondary : .primary)
                    .overlay(alignment: .leading) { strike(item) }
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .animation(reduceMotion ? .easeInOut(duration: 0.25) : .easeOut(duration: 0.35), value: item.isDone)
        .swipeActions {
            Button("Delete", systemImage: "trash", role: .destructive) {
                TodoChecklistLogic.delete(item.id, from: &items)
            }
            .tint(.red)
        }
        .accessibilityLabel(Text(item.title))
        .accessibilityValue(item.isDone ? Text("Done") : Text("Not done"))
    }

    private func strike(_ item: TodoChecklistItem) -> some View {
        Text(item.title)
            .foregroundStyle(.clear)
            .strikethrough(color: .secondary)
            .mask(alignment: .leading) {
                Rectangle()
                    .scaleEffect(x: item.isDone || reduceMotion ? 1 : 0, anchor: .leading)
            }
            .opacity(item.isDone ? 1 : 0)
            .accessibilityHidden(true)
    }

    private func add() {
        guard TodoChecklistLogic.add(draft, to: &items) else { return }
        draft = ""
        isFieldFocused = true
    }
}

/// A task of a ``TodoChecklist``.
nonisolated struct TodoChecklistItem: Identifiable, Hashable, Sendable {
    /// What tells this task apart from the others, even with the same title.
    var id = UUID()
    /// The text of the task.
    var title: String
    /// Whether the task is done.
    var isDone = false
}

/// The rules of a ``TodoChecklist`` that do not need a view.
nonisolated enum TodoChecklistLogic {
    /// Checks a task that is not done, or unchecks one that is.
    static func toggle(_ id: TodoChecklistItem.ID, in items: inout [TodoChecklistItem]) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].isDone.toggle()
    }

    /// Adds a task at the top, without the spaces around its title.
    ///
    /// - Returns: `false`, leaving the tasks as they were, when the title is blank.
    static func add(_ title: String, to items: inout [TodoChecklistItem]) -> Bool {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        items.insert(TodoChecklistItem(title: trimmed), at: 0)
        return true
    }

    /// Removes a task.
    static func delete(_ id: TodoChecklistItem.ID, from items: inout [TodoChecklistItem]) {
        items.removeAll { $0.id == id }
    }

    /// The share of tasks done, from 0 to 1, and 0 when there are none.
    static func progress(of items: [TodoChecklistItem]) -> Double {
        guard !items.isEmpty else { return 0 }
        return Double(items.count(where: \.isDone)) / Double(items.count)
    }

    /// The IDs of the tasks done.
    static func doneIDs(in items: [TodoChecklistItem]) -> Set<TodoChecklistItem.ID> {
        Set(items.filter(\.isDone).map(\.id))
    }

    /// The tasks of each section, in the order of the array.
    ///
    /// A task done stays open until its ID is in `settled`, so its line can be seen first.
    static func sections(
        of items: [TodoChecklistItem],
        settled: Set<TodoChecklistItem.ID>
    ) -> (open: [TodoChecklistItem], completed: [TodoChecklistItem]) {
        let isCompleted = { (item: TodoChecklistItem) in item.isDone && settled.contains(item.id) }
        return (items.filter { !isCompleted($0) }, items.filter(isCompleted))
    }
}

// MARK: - Demo

struct TodoChecklistDemo: View {
    private static let packing = [
        TodoChecklistItem(title: "Passport"),
        TodoChecklistItem(title: "Phone charger", isDone: true),
        TodoChecklistItem(title: "Sunglasses"),
        TodoChecklistItem(title: "Swimsuit"),
        TodoChecklistItem(title: "Toothbrush and paste"),
        TodoChecklistItem(title: "A book for the train", isDone: true),
        TodoChecklistItem(title: "Rain jacket"),
    ]

    @State private var items = TodoChecklistDemo.packing

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        NavigationStack {
            TodoChecklist(items: $items, prompt: "Add something to pack")
                .navigationTitle("Weekend trip")
        }
        .tint(.teal)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            try? await Task.sleep(for: .seconds(0.6))
            while isAutoPlaying {
                guard let next = items.first(where: { !$0.isDone }) else {
                    try? await Task.sleep(for: .seconds(1.6))
                    guard !Task.isCancelled, isAutoPlaying, !reduceMotion else { return }
                    items = Self.packing
                    try? await Task.sleep(for: .seconds(1.3))
                    guard !Task.isCancelled, isAutoPlaying else { return }
                    continue
                }
                TodoChecklistLogic.toggle(next.id, in: &items)
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
            }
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
    TodoChecklistDemo()
}
