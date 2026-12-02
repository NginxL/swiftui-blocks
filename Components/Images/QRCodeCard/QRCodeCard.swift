// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CoreImage.CIFilterBuiltins
import SwiftUI

/// A card that shows a text as a QR code, sharp at any size.
///
/// The code is made with Core Image only when the text, the badge or the quiet zone changes, not
/// on every redraw, and it is scaled without interpolation, so its modules keep hard edges. The
/// plate behind it stays white in Dark Mode too, because many scanners cannot read a light code
/// on a dark background. With a badge the code uses the high error correction level, which
/// restores the modules the badge covers but holds less text. An empty text, or one longer than
/// a QR code holds (2331 UTF-8 bytes, or 1273 with a badge), shows a placeholder instead.
struct QRCodeCard: View {
    /// The text the code holds, such as a link.
    let text: String
    /// What VoiceOver reads for the code, such as "QR code for my profile".
    let label: LocalizedStringResource
    /// The color of the modules and of the symbol in the badge.
    ///
    /// Keep it dark: a scanner needs strong contrast with the white plate.
    var color: Color = .black
    /// The name of an SF Symbol shown in a rounded badge at the center, or `nil` for none.
    var systemImage: String? = nil
    /// The empty margin around the code, in modules. The QR standard asks for 4.
    ///
    /// When it is too thin to clear the rounded corners, as 0 is, the code moves in just enough to
    /// keep its corners inside the plate.
    var quietZone: Int = 4
    /// The corner radius of the plate, in points.
    ///
    /// The code moves in when the corners would cut it, so a larger radius can add to the quiet zone.
    var cornerRadius: CGFloat = 24

    @State private var image: CGImage?
    @State private var isGenerated = false

    private let badgeFraction = 0.22

    private var input: QRCodeCardInput {
        QRCodeCardInput(text: text, hasBadge: systemImage != nil, quietZone: quietZone)
    }

    var body: some View {
        Color.white
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let image {
                    GeometryReader { proxy in
                        code(image)
                            .padding(
                                QRCodeCardLogic.codeInset(
                                    side: proxy.size.width,
                                    modules: image.width - 2 * max(quietZone, 0),
                                    quietZone: quietZone,
                                    cornerRadius: cornerRadius
                                )
                            )
                    }
                } else if isGenerated {
                    placeholder
                }
            }
            .clipShape(.rect(cornerRadius: cornerRadius))
            .environment(\.colorScheme, .light)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(label))
            .accessibilityValue(image == nil && isGenerated ? placeholderMessage : Text(verbatim: ""))
            .accessibilityAddTraits(.isImage)
            .onChange(of: input, initial: true) {
                image = QRCodeCardLogic.image(
                    for: input.text,
                    correctionLevel: QRCodeCardLogic.correctionLevel(hasBadge: input.hasBadge),
                    quietZone: input.quietZone
                )
                isGenerated = true
            }
    }

    private func code(_ image: CGImage) -> some View {
        let modules = Double(image.width - 2 * max(quietZone, 0))
        let badgeShare = badgeFraction * modules / Double(image.width)

        return Image(decorative: image, scale: 1)
            .renderingMode(.template)
            .interpolation(.none)
            .resizable()
            .foregroundStyle(color)
            .overlay {
                if let systemImage {
                    GeometryReader { proxy in
                        badge(systemImage, side: proxy.size.width * badgeShare)
                            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
                    }
                    .accessibilityHidden(true)
                }
            }
    }

    private func badge(_ systemImage: String, side: CGFloat) -> some View {
        Image(systemName: systemImage)
            .resizable()
            .scaledToFit()
            .fontWeight(.semibold)
            .foregroundStyle(color)
            .padding(side * 0.22)
            .frame(width: side, height: side)
            .background(.white, in: .rect(cornerRadius: side * 0.3))
            .overlay {
                RoundedRectangle(cornerRadius: side * 0.3)
                    .strokeBorder(color.opacity(0.25), lineWidth: max(side * 0.03, 1))
            }
    }

    private var placeholder: some View {
        VStack(spacing: 8) {
            Image(systemName: "qrcode")
                .font(.largeTitle)

            placeholderMessage
                .font(.footnote)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.5)
        }
        .foregroundStyle(.secondary)
        .padding()
    }

    private var placeholderMessage: Text {
        text.isEmpty ? Text("Add a text to make a code") : Text("Too long for a QR code")
    }
}

/// What a ``QRCodeCard`` makes its code from.
nonisolated struct QRCodeCardInput: Equatable {
    let text: String
    let hasBadge: Bool
    let quietZone: Int
}

/// The rules of a ``QRCodeCard`` that do not need a view.
nonisolated enum QRCodeCardLogic {
    private static let context = CIContext()
    /// How deep a continuous corner cuts on its diagonal, per point of radius (a circle's is 0.293).
    private static let cornerDepth = 0.3

    /// The Core Image correction level: high with a badge, which hides some modules, medium without.
    static func correctionLevel(hasBadge: Bool) -> String {
        hasBadge ? "H" : "M"
    }

    /// The padding that keeps the corners of the code inside the rounded plate, or 0 when the quiet
    /// zone already clears them.
    ///
    /// - Parameters:
    ///   - side: The side of the plate, in points.
    ///   - modules: The modules on each side of the code, without the quiet zone.
    ///   - quietZone: The quiet zone on each side, in modules.
    ///   - cornerRadius: The corner radius of the plate, in points.
    static func codeInset(side: CGFloat, modules: Int, quietZone: Int, cornerRadius: CGFloat) -> CGFloat {
        guard modules > 0 else { return 0 }
        let radius = min(max(cornerRadius, 0), side / 2)
        let depth = radius * cornerDepth
        let margin = CGFloat(max(quietZone, 0))
        let width = CGFloat(modules) + 2 * margin
        return max(0, (depth * width - margin * side) / CGFloat(modules))
    }

    /// The code as a mask, one pixel per module, opaque where a module is dark, or `nil` when the
    /// text is empty or does not fit.
    ///
    /// - Parameters:
    ///   - text: The text to encode, as UTF-8.
    ///   - correctionLevel: `L`, `M`, `Q` or `H`.
    ///   - quietZone: The clear margin added on each side, in modules.
    static func image(for text: String, correctionLevel: String, quietZone: Int) -> CGImage? {
        guard !text.isEmpty else { return nil }
        let generator = CIFilter.qrCodeGenerator()
        generator.message = Data(text.utf8)
        generator.correctionLevel = correctionLevel
        guard let code = generator.outputImage else { return nil }

        let modules = code.extent.insetBy(dx: 1, dy: 1)
        let margin = CGFloat(max(quietZone, 0))
        let mask = code
            .cropped(to: modules)
            .applyingFilter("CIColorInvert")
            .applyingFilter("CIMaskToAlpha")
        return context.createCGImage(mask, from: modules.insetBy(dx: -margin, dy: -margin))
    }
}

// MARK: - Demo

struct QRCodeCardDemo: View {
    private static let examples = [
        "https://example.com/alex.rivera",
        "https://example.com/alex.rivera/portfolio",
        "mailto:alex.rivera@example.com",
    ]
    private static let swatches: [(name: LocalizedStringResource, color: Color)] = [
        ("Ink", .black),
        ("Indigo", Color(red: 0.24, green: 0.22, blue: 0.62)),
        ("Ocean", Color(red: 0, green: 0.32, blue: 0.58)),
        ("Forest", Color(red: 0.05, green: 0.38, blue: 0.24)),
        ("Berry", Color(red: 0.58, green: 0.1, blue: 0.32)),
    ]

    @State private var text = QRCodeCardDemo.examples[0]
    @State private var swatch = 0
    @State private var showsBadge = true
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @ScaledMetric(relativeTo: .title2) private var avatarSize = 52.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                profile
                controls
            }
            .padding(16)
            .padding(.top, 64)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .background(Color(.systemGroupedBackground))
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.3), value: swatch)
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                step += 1
                text = Self.examples[step % Self.examples.count]
                swatch = step % Self.swatches.count
                showsBadge = step.isMultiple(of: 2)
                if reduceMotion, step >= Self.examples.count { return }
            }
        }
    }

    private var profile: some View {
        VStack(spacing: 20) {
            HStack(spacing: 12) {
                Text("AR")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: avatarSize, height: avatarSize)
                    .background(.indigo.gradient, in: .circle)
                    .accessibilityHidden(true)

                VStack(alignment: .leading) {
                    Text(verbatim: "Alex Rivera")
                        .font(.title3.bold())
                    Text("Product designer")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }

            QRCodeCard(
                text: text,
                label: "QR code for the profile of Alex Rivera",
                color: Self.swatches[swatch].color,
                systemImage: showsBadge ? "person.fill" : nil
            )
            .frame(maxWidth: 250)
            .shadow(color: .black.opacity(0.08), radius: 12, y: 6)

            Text("Scan to open my profile")
                .font(.footnote)
                .multilineTextAlignment(.center)
                .foregroundStyle(.secondary)
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 28))
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 14) {
            TextField(text: $text, prompt: Text("Link or text")) {
                Text("Content")
            }
            .keyboardType(.URL)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .textFieldStyle(.roundedBorder)
            .accessibilityLabel("Content")

            HStack(spacing: 4) {
                ForEach(Self.swatches.indices, id: \.self) { index in
                    swatchButton(index)
                }
            }

            Toggle(isOn: $showsBadge) {
                Text("Badge in the center")
            }
        }
        .padding(20)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 28))
    }

    private func swatchButton(_ index: Int) -> some View {
        let isSelected = index == swatch

        return Button {
            swatch = index
        } label: {
            Circle()
                .fill(Self.swatches[index].color)
                .frame(width: 30, height: 30)
                .overlay {
                    Circle()
                        .strokeBorder(Color.primary.opacity(0.2))
                }
                .overlay {
                    Circle()
                        .strokeBorder(Color.primary, lineWidth: isSelected ? 2 : 0)
                        .padding(-5)
                }
                .frame(width: 44, height: 44)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(Self.swatches[index].name))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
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
    QRCodeCardDemo()
}
