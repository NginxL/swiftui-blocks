// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A button of the card that ``floatingCardSheet(isPresented:systemImage:title:message:primaryAction:secondaryAction:)`` builds.
struct FloatingCardSheetAction {
    /// The text of the button.
    let title: LocalizedStringResource
    /// `.destructive` to draw the button in red, or `nil`.
    var role: ButtonRole?
    /// Runs when the button is tapped, once the card has started to close.
    var action: () -> Void

    /// Creates a button for a floating card sheet.
    ///
    /// - Parameters:
    ///   - title: The text of the button.
    ///   - role: `.destructive` to draw the button in red, or `nil`.
    ///   - action: Runs when the button is tapped, once the card has started to close.
    init(_ title: LocalizedStringResource, role: ButtonRole? = nil, action: @escaping () -> Void = {}) {
        self.title = title
        self.role = role
        self.action = action
    }
}

nonisolated enum FloatingCardSheetLogic {
    /// Whether a drag that ended `translation` points down, and would have come to rest at
    /// `predictedEnd`, closes a card `cardHeight` points tall.
    ///
    /// The card closes when it would rest at least `share` of its height down, and never less
    /// than `minimum` points: a long drag does, a short flick down does, and a drag flicked back
    /// up or one that ends above where it started does not.
    static func shouldDismiss(translation: CGFloat, predictedEnd: CGFloat, cardHeight: CGFloat, share: CGFloat = 0.35, minimum: CGFloat = 80) -> Bool {
        guard translation > 0 else { return false }
        return predictedEnd >= max(cardHeight * share, minimum)
    }

    /// How far the card moves for a drag of `translation` points: down with the finger, and up
    /// with a resistance that never takes it past `limit` points.
    static func offset(for translation: CGFloat, limit: CGFloat = 30) -> CGFloat {
        guard translation < 0, limit > 0 else { return max(translation, 0) }
        return -limit * -translation / (limit - translation)
    }
}

extension View {
    /// Presents a card that floats up from the bottom of the screen over a dimmed backdrop, with
    /// margins around it and a close button at its top trailing corner.
    ///
    /// Apply it to the root of the screen, so the backdrop covers all of it. The card springs
    /// up, follows a drag down and closes when it goes far or fast enough. The close button, a
    /// tap on the backdrop and the escape gesture of VoiceOver close it too. With Reduce Motion
    /// on, it fades in and out instead. It stays inside the safe area, is never wider than 440
    /// points, and VoiceOver stays inside it while it shows. When the content is taller than the
    /// screen, as with accessibility text sizes, it scrolls, and only the row of the close
    /// button follows a drag, so the drag does not take the scrolling.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the card shows. The close button, the backdrop, the drag and
    ///     the escape gesture set it back to `false`.
    ///   - content: What the card holds, under the row of the close button. Give it its own
    ///     padding at the sides and at the bottom.
    func floatingCardSheet<Card: View>(isPresented: Binding<Bool>, @ViewBuilder content: @escaping () -> Card) -> some View {
        modifier(FloatingCardSheetModifier(isPresented: isPresented, card: content))
    }

    /// Presents a floating card with the usual layout: a large symbol, a title, a message and
    /// one or two buttons.
    ///
    /// It behaves as ``floatingCardSheet(isPresented:content:)``. Tapping a button closes the
    /// card, then runs its action.
    ///
    /// - Parameters:
    ///   - isPresented: Whether the card shows. Its buttons, the close button, the backdrop, the
    ///     drag and the escape gesture set it back to `false`.
    ///   - systemImage: The name of the SF Symbol at the top of the card, drawn in the tint.
    ///   - title: The headline of the card, where VoiceOver reads a heading.
    ///   - message: A line or two under the title, or `nil` for none.
    ///   - primaryAction: The prominent button, filled with the tint.
    ///   - secondaryAction: A plain button under it, like Not Now, or `nil` for none.
    func floatingCardSheet(
        isPresented: Binding<Bool>,
        systemImage: String,
        title: LocalizedStringResource,
        message: LocalizedStringResource? = nil,
        primaryAction: FloatingCardSheetAction,
        secondaryAction: FloatingCardSheetAction? = nil
    ) -> some View {
        floatingCardSheet(isPresented: isPresented) {
            FloatingCardSheetStandardContent(
                isPresented: isPresented,
                systemImage: systemImage,
                title: title,
                message: message,
                primaryAction: primaryAction,
                secondaryAction: secondaryAction
            )
        }
    }
}

private struct FloatingCardSheetModifier<Card: View>: ViewModifier {
    @Binding var isPresented: Bool
    @ViewBuilder var card: () -> Card

    private let margin: CGFloat = 12
    private let cornerRadius: CGFloat = 38
    private let maximumWidth: CGFloat = 440
    @ScaledMetric(relativeTo: .body) private var closeSize = 30.0

    @State private var dragOffset: CGFloat = 0
    @State private var cardHeight: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        content
            .accessibilityHidden(isPresented)
            .overlay {
                ZStack(alignment: .bottom) {
                    if isPresented {
                        Color.black.opacity(0.4 * max(0.3, 1 - dragOffset / max(cardHeight, 1)))
                            .ignoresSafeArea()
                            .onTapGesture(perform: close)
                            .accessibilityHidden(true)
                            .transition(.opacity)

                        // The card moves in on a column as tall as the screen, so it starts fully below it.
                        VStack(spacing: 0) {
                            Spacer(minLength: margin * 2)
                            panel
                        }
                        .zIndex(1)
                        .transition(reduceMotion ? .opacity : .move(edge: .bottom))
                    }
                }
                .animation(animation, value: isPresented)
            }
            .onChange(of: isPresented) { _, isShowing in
                if isShowing { dragOffset = 0 }
            }
    }

    private var panel: some View {
        VStack(spacing: 0) {
            Color.clear
                .frame(height: closeSize + 20)
                .contentShape(.rect)
                .gesture(drag)
                .accessibilityHidden(true)

            ViewThatFits(in: .vertical) {
                card()
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                    .gesture(drag)
                ScrollView {
                    card()
                        .frame(maxWidth: .infinity)
                }
                .scrollBounceBehavior(.basedOnSize)
            }
            // Without it, the content ViewThatFits picks appears in place while the card rises around it.
            .geometryGroup()
        }
        .overlay(alignment: .topTrailing) {
            closeButton
                .padding(6)
        }
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: cornerRadius, style: .continuous))
        .clipShape(.rect(cornerRadius: cornerRadius, style: .continuous))
        .shadow(color: .black.opacity(0.2), radius: 24, y: 10)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { cardHeight = $0 }
        .frame(maxWidth: maximumWidth)
        .padding(.horizontal, margin)
        .padding(.bottom, margin)
        .offset(y: dragOffset)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape, close)
        .onAppear { AccessibilityNotification.ScreenChanged().post() }
    }

    private var closeButton: some View {
        Button(action: close) {
            Image(systemName: "xmark")
                .font(.subheadline.weight(.bold))
                .foregroundStyle(.secondary)
                .frame(width: closeSize, height: closeSize)
                .background(.fill.tertiary, in: .circle)
                .padding(7)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Close")
    }

    private var animation: Animation {
        if reduceMotion { return .easeInOut(duration: 0.25) }
        return isPresented ? .spring(duration: 0.5, bounce: 0.25) : .smooth(duration: 0.3)
    }

    private var drag: some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .global)
            .onChanged { value in
                dragOffset = FloatingCardSheetLogic.offset(for: value.translation.height)
            }
            .onEnded { value in
                if FloatingCardSheetLogic.shouldDismiss(translation: value.translation.height, predictedEnd: value.predictedEndTranslation.height, cardHeight: cardHeight) {
                    close()
                } else {
                    withAnimation(reduceMotion ? nil : .spring(duration: 0.35, bounce: 0.3)) {
                        dragOffset = 0
                    }
                }
            }
    }

    private func close() {
        guard isPresented else { return }
        isPresented = false
    }
}

private struct FloatingCardSheetStandardContent: View {
    @Binding var isPresented: Bool
    let systemImage: String
    let title: LocalizedStringResource
    let message: LocalizedStringResource?
    let primaryAction: FloatingCardSheetAction
    let secondaryAction: FloatingCardSheetAction?

    @ScaledMetric(relativeTo: .largeTitle) private var symbolSize = 60.0

    var body: some View {
        VStack(spacing: 22) {
            Image(systemName: systemImage)
                .font(.system(size: symbolSize))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(.tint)
                .accessibilityHidden(true)

            VStack(spacing: 8) {
                Text(title)
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                if let message {
                    Text(message)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
            .multilineTextAlignment(.center)

            VStack(spacing: 6) {
                button(primaryAction, minHeight: nil)
                    .buttonStyle(.borderedProminent)
                if let secondaryAction {
                    button(secondaryAction, minHeight: 44)
                        .buttonStyle(.borderless)
                }
            }
            .controlSize(.large)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
    }

    private func button(_ item: FloatingCardSheetAction, minHeight: CGFloat?) -> some View {
        Button(role: item.role) {
            isPresented = false
            item.action()
        } label: {
            Text(item.title)
                .font(.headline)
                .frame(maxWidth: .infinity, minHeight: minHeight)
                .contentShape(.rect)
        }
    }
}

// MARK: - Demo

struct FloatingCardSheetDemo: View {
    private enum Pairing {
        case ready, connecting, connected
    }

    @State private var isPairing = false
    @State private var isAskingToDisconnect = false
    @State private var pairing = Pairing.ready
    @State private var isConnected = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        ZStack {
            Rectangle()
                .fill(Color(.systemGroupedBackground))
                .ignoresSafeArea()

            VStack(spacing: 22) {
                FloatingCardSheetDemoCase(light: isConnected ? .green : Color(white: 0.75), isBlinking: false)
                    .scaleEffect(0.8)

                VStack(spacing: 6) {
                    Text("Nimbus Buds")
                        .font(.title2.bold())
                    HStack(spacing: 6) {
                        Image(systemName: isConnected ? "checkmark.circle.fill" : "circle.dashed")
                            .accessibilityHidden(true)
                        Text(isConnected ? "Connected · 82%" : "Not connected")
                    }
                    .font(.subheadline.weight(.medium))
                        .foregroundStyle(isConnected ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
                }

                if isConnected {
                    Button("Disconnect") {
                        isAskingToDisconnect = true
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.large)
                } else {
                    Button("Connect") {
                        pairing = .ready
                        isPairing = true
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                }
            }
            .padding(24)
        }
        .floatingCardSheet(isPresented: $isPairing) {
            pairingCard
        }
        .floatingCardSheet(
            isPresented: $isAskingToDisconnect,
            systemImage: "headphones",
            title: "Disconnect Nimbus Buds?",
            message: "You can connect them again at any time from this screen.",
            primaryAction: FloatingCardSheetAction("Disconnect", role: .destructive) {
                isConnected = false
            },
            secondaryAction: FloatingCardSheetAction("Cancel")
        )
    }

    private var pairingCard: some View {
        VStack(spacing: 22) {
            FloatingCardSheetDemoCase(light: light, isBlinking: pairing == .connecting && !reduceMotion)

            VStack(spacing: 8) {
                Text("Nimbus Buds")
                    .font(.title2.bold())
                    .accessibilityAddTraits(.isHeader)
                Text(pairing == .connected ? "Ready to use with this phone." : "Keep the case open near your phone.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)

            VStack(spacing: 6) {
                Button {
                    guard pairing == .ready else { return }
                    withAnimation(reduceMotion ? nil : .snappy) { pairing = .connecting }
                } label: {
                    HStack(spacing: 8) {
                        switch pairing {
                        case .ready:
                            Text("Connect")
                        case .connecting:
                            if !dynamicTypeSize.isAccessibilitySize {
                                ProgressView()
                                    .controlSize(.regular)
                                    .tint(.white)
                            }
                            Text("Connecting…")
                        case .connected:
                            Image(systemName: "checkmark")
                                .transition(reduceMotion ? .opacity : .scale.combined(with: .opacity))
                            Text("Connected")
                        }
                    }
                    .font(.headline)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)

                Button {
                    isPairing = false
                } label: {
                    Text("Not Now")
                        .font(.headline)
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .contentShape(.rect)
                }
                .buttonStyle(.borderless)
                .opacity(pairing == .ready ? 1 : 0)
                .disabled(pairing != .ready)
                .accessibilityHidden(pairing != .ready)
            }
            .controlSize(.large)
        }
        .padding(.horizontal, 24)
        .padding(.bottom, 24)
        .task(id: pairing) {
            switch pairing {
            case .ready:
                return
            case .connecting:
                try? await Task.sleep(for: .seconds(1.0))
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : .spring(duration: 0.4, bounce: 0.3)) { pairing = .connected }
            case .connected:
                isConnected = true
                AccessibilityNotification.Announcement(String(localized: "Connected")).post()
                try? await Task.sleep(for: .seconds(1.0))
                guard !Task.isCancelled else { return }
                isPairing = false
            }
        }
    }

    private var light: Color {
        switch pairing {
        case .ready: Color(white: 0.75)
        case .connecting: .white
        case .connected: .green
        }
    }
}

private struct FloatingCardSheetDemoCase: View {
    let light: Color
    let isBlinking: Bool

    @State private var isDim = false

    var body: some View {
        Capsule()
            .fill(LinearGradient(colors: [Color(red: 0.55, green: 0.64, blue: 0.78), Color(red: 0.32, green: 0.39, blue: 0.52)], startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .top) {
                Rectangle()
                    .fill(.black.opacity(0.22))
                    .frame(height: 1.5)
                    .padding(.top, 34)
            }
            .overlay {
                Circle()
                    .fill(light)
                    .frame(width: 8, height: 8)
                    .shadow(color: light == .green || isBlinking ? light : .clear, radius: 5)
                    .opacity(isBlinking && isDim ? 0.25 : 1)
                    .offset(y: 16)
            }
            .clipShape(.capsule)
            .frame(width: 164, height: 100)
            .shadow(color: .black.opacity(0.22), radius: 14, y: 8)
            .padding(.vertical, 8)
            .accessibilityHidden(true)
            .task(id: isBlinking) {
                isDim = false
                while isBlinking {
                    try? await Task.sleep(for: .seconds(0.35))
                    guard !Task.isCancelled else { return }
                    withAnimation(.easeInOut(duration: 0.3)) { isDim.toggle() }
                }
            }
    }
}

#Preview {
    FloatingCardSheetDemo()
}
