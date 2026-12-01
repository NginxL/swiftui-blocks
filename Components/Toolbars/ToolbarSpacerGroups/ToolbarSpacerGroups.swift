// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

@available(iOS 26, *)
struct ToolbarSpacerGroupsAction: Identifiable {
    /// The identity of the action, unique across both bars.
    let id: String
    /// The name VoiceOver reads, and the text shown where the bar has room for it.
    let title: LocalizedStringResource
    /// The SF Symbol shown in the bar.
    let systemImage: String
    /// The role of the button. In a bar, `.confirm` draws it tinted, on its own glass.
    var role: ButtonRole?
    /// What a tap does.
    let perform: () -> Void
}

@available(iOS 26, *)
nonisolated enum ToolbarSpacerGroupsSlot: Hashable {
    case action(String)
    case fixedSpacer(after: String)
    case flexibleSpacer
}

@available(iOS 26, *)
nonisolated enum ToolbarSpacerGroupsLogic {
    /// The items and spacers of one bar, from leading to trailing.
    ///
    /// Empty groups are skipped, so a spacer never sits at an edge or next to another one.
    /// - Parameters:
    ///   - groups: The ids of the actions, group by group.
    ///   - primary: The id of the action pushed to the trailing end by a flexible spacer, or nil.
    ///   - isGrouped: Whether a fixed spacer splits one group from the next.
    static func slots(groups: [[String]], primary: String?, isGrouped: Bool) -> [ToolbarSpacerGroupsSlot] {
        var slots: [ToolbarSpacerGroupsSlot] = []

        for group in groups where !group.isEmpty {
            if isGrouped, case .action(let previous) = slots.last {
                slots.append(.fixedSpacer(after: previous))
            }
            slots += group.map(ToolbarSpacerGroupsSlot.action)
        }

        if let primary {
            slots += [.flexibleSpacer, .action(primary)]
        }
        return slots
    }
}

/// A screen whose toolbar actions are data in groups, split on Liquid Glass by toolbar spacers.
///
/// On iOS 26, items that sit together in a bar share one piece of glass. A fixed
/// `ToolbarSpacer` between two groups gives each its own, and a flexible one pushes the
/// primary action to the trailing end of the bottom bar. Turning `isGrouped` off removes the
/// fixed spacers, so each bar fuses its groups into one, while the primary action stays at the end.
@available(iOS 26, *)
struct ToolbarSpacerGroups<Content: View>: View {
    /// The inline navigation title.
    let title: LocalizedStringResource
    /// The groups at the trailing end of the navigation bar, from leading to trailing.
    var navigationGroups: [[ToolbarSpacerGroupsAction]] = []
    /// The groups of the bottom bar, from leading to trailing.
    var bottomGroups: [[ToolbarSpacerGroupsAction]] = []
    /// The action at the trailing end of the bottom bar, pushed there by a flexible spacer.
    var primaryAction: ToolbarSpacerGroupsAction?
    /// Whether fixed spacers split the groups. When false, the groups of each bar share one piece of glass.
    var isGrouped = true
    /// The screen under the bars.
    @ViewBuilder let content: () -> Content

    var body: some View {
        NavigationStack {
            content()
                .navigationTitle(Text(title))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    bar(navigationGroups, primary: nil, placement: .topBarTrailing)
                    bar(bottomGroups, primary: primaryAction, placement: .bottomBar)
                }
        }
    }

    private func bar(
        _ groups: [[ToolbarSpacerGroupsAction]],
        primary: ToolbarSpacerGroupsAction?,
        placement: ToolbarItemPlacement
    ) -> some ToolbarContent {
        let actions = Dictionary(
            (groups.joined() + [primary].compactMap(\.self)).map { ($0.id, $0) },
            uniquingKeysWith: { first, _ in first }
        )
        let slots = ToolbarSpacerGroupsLogic.slots(
            groups: groups.map { $0.map(\.id) },
            primary: primary?.id,
            isGrouped: isGrouped
        )

        return ToolbarSpacerGroupsSlotList(slots: slots[...], actions: actions, placement: placement)
    }
}

@available(iOS 26, *)
private struct ToolbarSpacerGroupsSlotList: ToolbarContent {
    let slots: ArraySlice<ToolbarSpacerGroupsSlot>
    let actions: [String: ToolbarSpacerGroupsAction]
    let placement: ToolbarItemPlacement

    // The iOS 26 SDK has no ForEach of toolbar content, so the list draws its first slot and then the rest.
    var body: some ToolbarContent {
        if let slot = slots.first {
            ToolbarSpacerGroupsSlotContent(slot: slot, actions: actions, placement: placement)
            ToolbarSpacerGroupsSlotList(slots: slots.dropFirst(), actions: actions, placement: placement)
        }
    }
}

@available(iOS 26, *)
private struct ToolbarSpacerGroupsSlotContent: ToolbarContent {
    let slot: ToolbarSpacerGroupsSlot
    let actions: [String: ToolbarSpacerGroupsAction]
    let placement: ToolbarItemPlacement

    var body: some ToolbarContent {
        switch slot {
        case .action(let id):
            if let action = actions[id] {
                ToolbarItem(placement: placement) {
                    Button(action.title, systemImage: action.systemImage, role: action.role, action: action.perform)
                }
            }
        case .fixedSpacer:
            ToolbarSpacer(.fixed, placement: placement)
        case .flexibleSpacer:
            ToolbarSpacer(.flexible, placement: placement)
        }
    }
}

// MARK: - Demo

@available(iOS 26, *)
struct ToolbarSpacerGroupsDemo: View {
    @State private var isGrouped = true
    @State private var lastAction: LocalizedStringResource = "Tap an action"
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private func action(
        _ id: String,
        _ title: LocalizedStringResource,
        _ systemImage: String,
        role: ButtonRole? = nil
    ) -> ToolbarSpacerGroupsAction {
        ToolbarSpacerGroupsAction(id: id, title: title, systemImage: systemImage, role: role) {
            isAutoPlaying = false
            lastAction = title
        }
    }

    var body: some View {
        ToolbarSpacerGroups(
            title: "Weekend Trip",
            navigationGroups: [
                [action("undo", "Undo", "arrow.uturn.backward"), action("redo", "Redo", "arrow.uturn.forward")],
                [action("share", "Share", "square.and.arrow.up")],
                [action("done", "Done", "checkmark", role: .confirm)],
            ],
            bottomGroups: [
                [action("bold", "Bold", "bold"), action("italic", "Italic", "italic"), action("underline", "Underline", "underline")],
                [action("checklist", "Checklist", "checklist"), action("table", "Table", "tablecells")],
            ],
            primaryAction: action("compose", "New Note", "square.and.pencil"),
            isGrouped: isGrouped
        ) {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    note

                    controls
                }
                .padding(20)
            }
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            guard !reduceMotion else { return }
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.8))
                guard !Task.isCancelled, isAutoPlaying else { return }
                withAnimation(.smooth) { isGrouped.toggle() }
            }
        }
    }

    private var note: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Saturday, by the lake")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text("Leave early to beat the traffic, stop for breakfast on the way and pick up the keys before noon.")

            VStack(alignment: .leading, spacing: 8) {
                checklistItem("Pack the tent", isDone: true)
                checklistItem("Charge the lanterns", isDone: true)
                checklistItem("Buy firewood", isDone: false)
                checklistItem("Check the weather", isDone: false)
            }
            .foregroundStyle(.primary)
            .symbolRenderingMode(.hierarchical)
        }
    }

    private func checklistItem(_ title: LocalizedStringResource, isDone: Bool) -> some View {
        Label(title, systemImage: isDone ? "checkmark.circle.fill" : "circle")
            .accessibilityValue(isDone ? Text("Done") : Text("Not done"))
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 12) {
            Toggle("Spacers between groups", isOn: Binding {
                isGrouped
            } set: { newValue in
                isAutoPlaying = false
                withAnimation(reduceMotion ? nil : .smooth) { isGrouped = newValue }
            })
                .font(.headline)

            Text("Fixed spacers give each group of actions its own glass. Without them, the groups of a bar fuse.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Text(lastAction)
                .font(.subheadline.weight(.semibold))
                .contentTransition(.opacity)
                .animation(reduceMotion ? nil : .easeInOut, value: lastAction)
        }
        .padding(16)
        .background(.fill.quaternary, in: .rect(cornerRadius: 20))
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

@available(iOS 26, *)
#Preview {
    ToolbarSpacerGroupsDemo()
}
