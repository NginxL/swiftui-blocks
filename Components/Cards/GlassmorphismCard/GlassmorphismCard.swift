// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A frosted glass card that blurs whatever sits behind it.
///
/// The card draws a material, an optional tint, a soft inner highlight, a thin border that is
/// brightest at the top leading corner, and a shadow. It adds no padding: pad the content.
/// In a right-to-left layout the bright corner moves to the top right with the leading edge.
/// With Reduce Transparency on, the material gives way to an opaque fill, still tinted.
struct GlassmorphismCard<Content: View>: View {
    /// The radius of the card's corners, in points.
    var cornerRadius: CGFloat = 28
    /// The blur behind the card. Thinner materials let more of the background through.
    var material: Material = .ultraThinMaterial
    /// A color washed faintly over the glass, or nil to leave it clear.
    ///
    /// It stays light enough for primary text to read over it in light and dark mode.
    var tint: Color?
    /// What the card holds. Its size, with the padding it brings, is the card's size.
    @ViewBuilder var content: () -> Content

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    var body: some View {
        content()
            .background {
                surface
                    .shadow(color: .black.opacity(colorScheme == .dark ? 0.45 : 0.16), radius: 24, y: 14)
                    .accessibilityHidden(true)
            }
            .overlay {
                shape
                    .strokeBorder(border, lineWidth: 1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }

    @ViewBuilder
    private var surface: some View {
        if reduceTransparency {
            shape
                .fill(Color(uiColor: .secondarySystemGroupedBackground))
                .overlay { shape.fill(tint?.opacity(0.22) ?? .clear) }
        } else {
            shape
                .fill(material)
                .overlay { shape.fill(tint?.opacity(0.18) ?? .clear) }
                .overlay { highlight }
        }
    }

    private var highlight: some View {
        shape
            .stroke(
                LinearGradient(
                    colors: [.white.opacity(colorScheme == .dark ? 0.35 : 0.6), .white.opacity(0)],
                    startPoint: .topLeading,
                    endPoint: .center
                ),
                lineWidth: 10
            )
            .blur(radius: 8)
            .clipShape(shape)
    }

    private var border: LinearGradient {
        LinearGradient(
            colors: [
                .white.opacity(colorScheme == .dark ? 0.55 : 0.9),
                .white.opacity(colorScheme == .dark ? 0.08 : 0.2),
                .white.opacity(colorScheme == .dark ? 0.2 : 0.45),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }
}

// MARK: - Demo

struct GlassmorphismCardDemo: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .largeTitle) private var temperatureSize: CGFloat = 64
    @ScaledMetric(relativeTo: .title3) private var hourSymbolHeight: CGFloat = 28

    private let hours: [(time: LocalizedStringResource, symbol: String, degrees: Int)] = [
        ("Now", "sun.max.fill", 21),
        ("3 PM", "cloud.sun.fill", 22),
        ("4 PM", "cloud.sun.fill", 20),
        ("5 PM", "cloud.fill", 18),
        ("6 PM", "cloud.drizzle.fill", 16),
    ]

    var body: some View {
        ZStack {
            orbs

            ScrollView {
                VStack(spacing: 20) {
                    GlassmorphismCard {
                        weather
                            .padding(24)
                    }

                    GlassmorphismCard(cornerRadius: 22, tint: .mint) {
                        airQuality
                            .padding(20)
                    }
                }
                .padding(24)
            }
            .scrollBounceBehavior(.basedOnSize)
            .defaultScrollAnchor(.center, for: .alignment)
        }
    }

    private var orbs: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            let time = reduceMotion ? 0 : timeline.date.timeIntervalSinceReferenceDate
            let anchors: [(color: Color, x: Double, y: Double)] = [
                (.pink, 0.22, 0.34), (.cyan, 0.8, 0.26), (.purple, 0.74, 0.6), (.orange, 0.2, 0.7), (.yellow, 0.5, 0.48),
            ]
            let isDark = colorScheme == .dark

            Canvas { context, size in
                context.addFilter(.blur(radius: 30))
                for (index, orb) in anchors.enumerated() {
                    let phase = Double(index) * 1.7
                    let color = orb.color
                    let center = CGPoint(
                        x: size.width * orb.x + 80 * sin(time * 0.7 + phase),
                        y: size.height * orb.y + 100 * cos(time * 0.55 + phase)
                    )
                    let radius = size.width * (0.22 + 0.04 * Double(index % 3))
                    let circle = Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
                    context.fill(circle, with: .color(color.opacity(isDark ? 0.75 : 0.85)))
                }
            }
            .background(isDark ? Color(red: 0.06, green: 0.05, blue: 0.14) : Color(red: 0.96, green: 0.95, blue: 1))
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }

    private var weather: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Label("Harbor Town", systemImage: "location.fill")
                        .font(.headline)
                    Text("21°")
                        .font(.system(size: temperatureSize, weight: .thin, design: .rounded))
                }
                Spacer(minLength: 12)
                Image(systemName: "cloud.sun.fill")
                    .symbolRenderingMode(.hierarchical)
                    .font(.largeTitle)
                    .accessibilityHidden(true)
            }

            Text("Partly cloudy · H 23° L 14°")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Divider()

            ViewThatFits(in: .horizontal) {
                HStack {
                    ForEach(hours.indices, id: \.self) { index in
                        hourView(index)
                            .frame(maxWidth: .infinity)
                    }
                }
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(hours.indices.prefix(3), id: \.self) { index in
                        hourRow(index)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func hourView(_ index: Int) -> some View {
        VStack(spacing: 8) {
            Text(hours[index].time)
                .font(.caption)
                .foregroundStyle(.secondary)
            Image(systemName: hours[index].symbol)
                .symbolRenderingMode(.hierarchical)
                .font(.title3)
                .frame(height: hourSymbolHeight)
                .accessibilityHidden(true)
            Text("\(hours[index].degrees)°")
                .font(.callout.weight(.semibold))
        }
        .fixedSize()
    }

    private func hourRow(_ index: Int) -> some View {
        HStack {
            Text(hours[index].time)
            Spacer()
            Text("\(hours[index].degrees)°")
                .fontWeight(.semibold)
        }
        .font(.callout)
    }

    private var airQuality: some View {
        HStack(spacing: 14) {
            Image(systemName: "leaf.fill")
                .font(.title2)
                .foregroundStyle(.green)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text("Air quality")
                    .font(.headline)
                Text("Good, 24 AQI")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
    }
}

#Preview {
    GlassmorphismCardDemo()
}
