// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// One action a ``SplitActionButton`` can run, as its main half or from its menu.
nonisolated struct SplitActionButtonOption {
    /// The title shown on the button or in the menu, and read by VoiceOver.
    let title: LocalizedStringResource
    /// The SF Symbol drawn before the title, or `nil` for the title alone.
    var systemImage: String?
    /// Runs when the option is tapped as the main action or chosen from the menu.
    let action: () -> Void

    /// Creates an option.
    ///
    /// - Parameters:
    ///   - title: The title shown and read aloud.
    ///   - systemImage: The SF Symbol drawn before the title, or `nil` for none.
    ///   - action: What the option does.
    init(_ title: LocalizedStringResource, systemImage: String? = nil, action: @escaping () -> Void) {
        self.title = title
        self.systemImage = systemImage
        self.action = action
    }
}

/// How a ``SplitActionButton`` treats an option chosen from its menu.
nonisolated enum SplitActionButtonMenuBehavior {
    /// The option runs, and the main action stays the same.
    case run
    /// The option becomes the main action without running, so the next tap on the main half runs it.
    case makeMain
}

/// How strongly a ``SplitActionButton`` draws its tint.
nonisolated enum SplitActionButtonProminence {
    /// A solid fill, with white or black content taken from the tint.
    case filled
    /// A soft wash of the tint, with content in the tint.
    case tinted
    /// A border in the tint around a clear background.
    case bordered
}

nonisolated enum SplitActionButtonLogic {
    static func clamped(_ index: Int, count: Int) -> Int {
        guard count > 0 else { return 0 }
        return min(max(index, 0), count - 1)
    }

    static func alternatives(count: Int, main: Int) -> [Int] {
        let main = clamped(main, count: count)
        return (0..<count).filter { $0 != main }
    }

    static func mainIndex(afterChoosing chosen: Int, current: Int, behavior: SplitActionButtonMenuBehavior) -> Int {
        behavior == .makeMain ? chosen : current
    }
}

/// A button split in two: a main action, and after a thin divider a chevron that opens a menu
/// of alternative actions.
///
/// Both halves share one shape and tint and press on their own. The menu is a system `Menu`,
/// so VoiceOver and Dynamic Type come with it, and it lists every option except
/// the main one, in their order. With one option, the chevron is left out. In a right-to-left
/// layout the chevron sits on the left. With Reduce Motion on, a new main action appears
/// without animating.
struct SplitActionButton: View {
    /// The actions, the first one being the main action at the start. Must not be empty.
    let options: [SplitActionButtonOption]
    /// How strongly the tint is drawn.
    var prominence: SplitActionButtonProminence = .filled
    /// The color of the fill, the wash or the border. On `filled`, the content takes white or black from it.
    var tint: Color = .accentColor
    /// Whether a choice from the menu runs, or becomes the main action.
    var menuBehavior: SplitActionButtonMenuBehavior = .run
    /// The name VoiceOver reads for the chevron.
    var menuLabel: LocalizedStringResource = "More Options"

    @State private var mainIndex = 0
    @ScaledMetric(relativeTo: .body) private var cornerRadius = 14.0
    @ScaledMetric(relativeTo: .body) private var chevronWidth = 44.0
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private let minimumTarget = 44.0

    private var foreground: AnyShapeStyle {
        prominence == .filled ? AnyShapeStyle(SplitActionButtonContrastingForeground(background: tint)) : AnyShapeStyle(tint)
    }

    var body: some View {
        if !options.isEmpty {
            let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            let main = SplitActionButtonLogic.clamped(mainIndex, count: options.count)
            let alternatives = SplitActionButtonLogic.alternatives(count: options.count, main: main)
            let half = SplitActionButtonHalfStyle(highlight: foreground)

            HStack(spacing: 0) {
                Button(action: options[main].action) {
                    label(for: options[main])
                        .padding(.horizontal, 16)
                        .padding(.vertical, 12)
                        .frame(minHeight: minimumTarget)
                        .contentTransition(.opacity)
                }
                .buttonStyle(half)

                if !alternatives.isEmpty {
                    Rectangle()
                        .fill(foreground.opacity(0.35))
                        .frame(width: 1)
                        .padding(.vertical, 10)
                        .accessibilityHidden(true)

                    Menu {
                        ForEach(alternatives, id: \.self) { index in
                            Button {
                                choose(index)
                            } label: {
                                label(for: options[index])
                            }
                        }
                    } label: {
                        Image(systemName: "chevron.down")
                            .fontWeight(.semibold)
                            .foregroundStyle(foreground)
                            .frame(width: max(chevronWidth, minimumTarget))
                            .frame(maxHeight: .infinity)
                            .accessibilityLabel(Text(menuLabel))
                    }
                    .menuStyle(.button)
                    .buttonStyle(half)
                    .menuOrder(.fixed)
                }
            }
            .font(.body.weight(.semibold))
            .foregroundStyle(foreground)
            .fixedSize(horizontal: false, vertical: true)
            .background {
                switch prominence {
                case .filled: shape.fill(tint)
                case .tinted: shape.fill(tint.opacity(0.15))
                case .bordered: shape.fill(.clear)
                }
            }
            .clipShape(shape)
            .overlay {
                if prominence == .bordered {
                    shape.strokeBorder(tint, lineWidth: 1.5)
                }
            }
            .opacity(isEnabled ? 1 : 0.4)
            .animation(reduceMotion ? nil : .snappy, value: mainIndex)
        }
    }

    @ViewBuilder
    private func label(for option: SplitActionButtonOption) -> some View {
        if let systemImage = option.systemImage {
            Label {
                Text(option.title)
            } icon: {
                Image(systemName: systemImage)
            }
        } else {
            Text(option.title)
        }
    }

    private func choose(_ index: Int) {
        if menuBehavior == .run {
            options[index].action()
        }
        mainIndex = SplitActionButtonLogic.mainIndex(afterChoosing: index, current: mainIndex, behavior: menuBehavior)
    }
}

private struct SplitActionButtonHalfStyle: ButtonStyle {
    let highlight: AnyShapeStyle

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .background(highlight.opacity(configuration.isPressed ? 0.18 : 0))
            .contentShape(.rect)
    }
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct SplitActionButtonContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct SplitActionButtonDemo: View {
    @State private var status: LocalizedStringResource = "Draft ready to send"
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var barLayout: AnyLayout {
        dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12)) : AnyLayout(HStackLayout(spacing: 12))
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                VStack(alignment: .leading, spacing: 14) {
                    Text("New Message")
                        .font(.title2.bold())

                    VStack(alignment: .leading, spacing: 10) {
                        field("To", value: "Design Team")
                        Divider()
                        field("Subject", value: "Notes from the review")
                        Divider()
                        Text("Hi all, here are the notes from today. The new layout tested well, and we agreed to try the lighter palette next week.")
                            .foregroundStyle(.secondary)
                    }

                    barLayout {
                        SplitActionButton(
                            options: [
                                SplitActionButtonOption("Photo", systemImage: "photo") { status = "Photo attached" },
                                SplitActionButtonOption("File", systemImage: "doc") { status = "File attached" },
                                SplitActionButtonOption("Link", systemImage: "link") { status = "Link attached" },
                            ],
                            prominence: .tinted,
                            menuBehavior: .makeMain,
                            menuLabel: "More Attachment Types"
                        )

                        if !dynamicTypeSize.isAccessibilitySize {
                            Spacer(minLength: 0)
                        }

                        SplitActionButton(
                            options: [
                                SplitActionButtonOption("Send", systemImage: "paperplane.fill") { status = "Message sent" },
                                SplitActionButtonOption("Schedule Send", systemImage: "clock") { status = "Scheduled for tomorrow morning" },
                                SplitActionButtonOption("Save Draft", systemImage: "tray.and.arrow.down") { status = "Draft saved" },
                            ],
                            menuLabel: "More Send Options"
                        )
                    }
                    .padding(.top, 6)
                }
                .padding(18)
                .background(Color(uiColor: .secondarySystemGroupedBackground), in: .rect(cornerRadius: 24, style: .continuous))

                Label {
                    Text(status)
                } icon: {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
                .animation(.default, value: status)
            }
            .padding(16)
            .frame(maxWidth: .infinity, minHeight: 640)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }

    private func field(_ title: LocalizedStringResource, value: String) -> some View {
        HStack(spacing: 8) {
            Text(title)
                .foregroundStyle(.secondary)
            Text(value)
        }
    }
}

#Preview {
    SplitActionButtonDemo()
}
