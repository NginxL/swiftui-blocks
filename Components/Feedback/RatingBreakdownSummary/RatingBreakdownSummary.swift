// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// How much of one star the average fills.
nonisolated enum RatingBreakdownSummaryStarFill: Sendable {
    case full, half, empty

    /// The SF Symbol that draws this fill.
    var systemImage: String {
        switch self {
        case .full: "star.fill"
        case .half: "star.leadinghalf.filled"
        case .empty: "star"
        }
    }
}

nonisolated enum RatingBreakdownSummaryLogic {
    /// The highest rating, and the number of bars.
    static let maximum = 5

    /// The ratings from the highest to the lowest, the order of the bars.
    static let stars = Array((1...maximum).reversed())

    /// The count of one rating, with a missing or negative count read as none.
    static func count(of star: Int, in counts: [Int: Int]) -> Int {
        max(counts[star] ?? 0, 0)
    }

    /// The number of ratings, leaving out keys outside 1 to 5.
    static func total(_ counts: [Int: Int]) -> Int {
        stars.reduce(0) { $0 + count(of: $1, in: counts) }
    }

    /// The mean rating, or `nil` when there are no ratings.
    static func average(_ counts: [Int: Int]) -> Double? {
        let total = total(counts)
        guard total > 0 else { return nil }
        let sum = stars.reduce(0) { $0 + $1 * count(of: $1, in: counts) }
        return Double(sum) / Double(total)
    }

    /// The share of all ratings that gave `star`, from 0 to 1.
    static func fraction(of star: Int, in counts: [Int: Int]) -> Double {
        let total = total(counts)
        return total > 0 ? Double(count(of: star, in: counts)) / Double(total) : 0
    }

    /// The rating rounded to the nearest half star, between 0 and 5.
    static func roundedToHalf(_ rating: Double) -> Double {
        min(max((rating * 2).rounded() / 2, 0), Double(maximum))
    }

    /// How much of the star at `position`, from 1, a `rating` fills once rounded to a half.
    static func fill(ofStar position: Int, rating: Double) -> RatingBreakdownSummaryStarFill {
        let rounded = roundedToHalf(rating)
        if rounded >= Double(position) { return .full }
        if rounded >= Double(position) - 0.5 { return .half }
        return .empty
    }

    /// The filter after a tap on the bar of `star`: that star, or none when it was already chosen.
    static func toggling(_ star: Int, selection: Int?) -> Int? {
        selection == star ? nil : star
    }
}

/// A review summary with the average rating, its stars and the number of ratings beside five
/// bars, one for each rating from five stars to one, that fill in proportion to their counts.
///
/// A tap on a bar sets `selection` to its rating, highlights it and dims the rest; a tap on the
/// chosen bar clears it. The bars fill one after another when the summary appears, or at once
/// with Reduce Motion. The stars of the average show halves. At accessibility text sizes the
/// average stacks above the bars. Right to left, the bars fill from the leading edge.
///
/// VoiceOver reads the average as one element, and each bar as a button with its stars, its
/// count and its percent of all ratings.
struct RatingBreakdownSummary: View {
    /// The number of ratings for each star, keyed by the star from 1 to 5, like
    /// `[5: 812, 4: 210, 3: 64, 2: 21, 1: 35]`. A missing star counts as none, and other keys
    /// and negative counts are left out.
    let counts: [Int: Int]
    /// The rating chosen as a filter, from 1 to 5, or `nil` for all. A tap on a bar writes it.
    @Binding var selection: Int?
    /// The color of the stars and of the bars.
    var tint: Color = .orange

    @State private var isRevealed = false
    @ScaledMetric(relativeTo: .largeTitle) private var averageSize: CGFloat = 56
    @ScaledMetric(relativeTo: .caption) private var barHeight: CGFloat = 8
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let rowHeight: CGFloat = 44

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 16))
            : AnyLayout(HStackLayout(spacing: 20))

        layout {
            overview
            VStack(spacing: 0) {
                ForEach(Array(RatingBreakdownSummaryLogic.stars.enumerated()), id: \.element) { index, star in
                    barRow(star, index: index)
                }
            }
        }
        .onAppear { isRevealed = true }
    }

    private var overview: some View {
        let average = RatingBreakdownSummaryLogic.average(counts)
        let total = RatingBreakdownSummaryLogic.total(counts)
        let averageText = average.map { $0.formatted(.number.precision(.fractionLength(1))) }
        let countText = total > 0 ? Text("^[\(total) rating](inflect: true)") : Text("No ratings yet")

        return VStack(spacing: 4) {
            Text(verbatim: averageText ?? "–")
                .font(.system(size: averageSize, weight: .bold, design: .rounded))
                .monospacedDigit()

            HStack(spacing: 2) {
                ForEach(1...RatingBreakdownSummaryLogic.maximum, id: \.self) { position in
                    Image(systemName: RatingBreakdownSummaryLogic.fill(ofStar: position, rating: average ?? 0).systemImage)
                }
            }
            .font(.subheadline)
            .foregroundStyle(tint)

            countText
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Average rating"))
        .accessibilityValue(
            averageText.map { Text("\($0) out of \(RatingBreakdownSummaryLogic.maximum) stars, \(countText)") } ?? countText
        )
    }

    private func barRow(_ star: Int, index: Int) -> some View {
        let fraction = RatingBreakdownSummaryLogic.fraction(of: star, in: counts)
        let count = RatingBreakdownSummaryLogic.count(of: star, in: counts)
        let isSelected = selection == star
        let isDimmed = selection != nil && !isSelected
        let percent = Text(fraction, format: .percent.precision(.fractionLength(0)))

        return Button {
            selection = RatingBreakdownSummaryLogic.toggling(star, selection: selection)
        } label: {
            HStack(spacing: 8) {
                HStack(spacing: 2) {
                    Text(star, format: .number)
                    Image(systemName: "star.fill")
                        .imageScale(.small)
                }
                .font(.caption.weight(.semibold))
                .monospacedDigit()
                .foregroundStyle(isDimmed ? .secondary : .primary)

                GeometryReader { proxy in
                    Capsule()
                        .fill(.quaternary)
                        .overlay(alignment: .leading) {
                            Capsule()
                                .fill(tint.opacity(isDimmed ? 0.3 : 1))
                                .frame(width: proxy.size.width * (isRevealed ? fraction : 0))
                                .animation(
                                    reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.2).delay(Double(index) * 0.08),
                                    value: isRevealed
                                )
                        }
                }
                .frame(height: barHeight)

                ZStack(alignment: .trailing) {
                    Text(1.0, format: .percent.precision(.fractionLength(0))).hidden()
                    percent
                }
                .font(.caption)
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .fixedSize()
            }
            .padding(.horizontal, 10)
            .frame(minHeight: rowHeight)
            .background(tint.opacity(isSelected ? 0.15 : 0), in: .capsule)
            .contentShape(.rect)
            .animation(.easeOut(duration: 0.2), value: selection)
            .animation(reduceMotion ? nil : .default, value: fraction)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(star == 1 ? Text("1 star") : Text("\(star) stars"))
        .accessibilityValue(Text("\(Text("^[\(count) rating](inflect: true)")), \(percent)"))
        .accessibilityHint(isSelected ? Text("Shows all reviews") : Text("Shows only these reviews"))
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

// MARK: - Demo

private struct RatingBreakdownSummaryDemoReview: Identifiable {
    let id: Int
    let rating: Int
    let title: String
    let text: String
    let author: String
}

struct RatingBreakdownSummaryDemo: View {
    @State private var selection: Int?
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @State private var fillRun = 0

    private let counts = [5: 1284, 4: 342, 3: 97, 2: 38, 1: 61]

    private let reviews = [
        RatingBreakdownSummaryDemoReview(id: 1, rating: 5, title: "Carried it for a week", text: "Light, roomy and the straps never dug in, even on the long climbs.", author: "Maya R."),
        RatingBreakdownSummaryDemoReview(id: 2, rating: 4, title: "Great, one small thing", text: "Wish the side pocket fit a bigger bottle. Everything else is spot on.", author: "Jonas K."),
        RatingBreakdownSummaryDemoReview(id: 3, rating: 2, title: "Zipper gave up", text: "The main zipper split after two trips. Support sent a new one quickly.", author: "Priya S."),
        RatingBreakdownSummaryDemoReview(id: 4, rating: 5, title: "Best pack I've owned", text: "Survived a storm without a drop inside. Worth every penny.", author: "Leo M."),
        RatingBreakdownSummaryDemoReview(id: 5, rating: 3, title: "Fine for day hikes", text: "Comfortable, but too small for anything longer than a day out.", author: "Ana T."),
        RatingBreakdownSummaryDemoReview(id: 6, rating: 1, title: "Not for me", text: "The hip belt sits too high on a short frame and rubs.", author: "Sam W."),
        RatingBreakdownSummaryDemoReview(id: 7, rating: 4, title: "Solid and simple", text: "No gimmicks, just a pack that works. Colors are lovely too.", author: "Iris B."),
    ]

    private var visibleReviews: [RatingBreakdownSummaryDemoReview] {
        reviews.filter { selection == nil || $0.rating == selection }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Ratings & Reviews")
                        .font(.largeTitle.bold())
                    Text("Ridgeline 28 L Day Pack")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                RatingBreakdownSummary(counts: counts, selection: $selection)
                    .id(fillRun)
                    .padding(16)
                    .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 24))

                HStack {
                    Group {
                        if let selection {
                            Text("\(selection)-star reviews")
                        } else {
                            Text("All reviews")
                        }
                    }
                    .font(.headline)

                    Spacer()

                    if selection != nil {
                        Button("Clear") {
                            selection = nil
                        }
                    }
                }
                .frame(minHeight: 44)

                ForEach(visibleReviews) { review in
                    reviewCard(review)
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            let script: [Int?] = [5, nil, 2, 4, nil]
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.8))
                guard !Task.isCancelled, isAutoPlaying else { return }
                let next = script[step % script.count]
                if next == nil { fillRun += 1 }
                selection = next
                step += 1
            }
        }
    }

    private func reviewCard(_ review: RatingBreakdownSummaryDemoReview) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 2) {
                ForEach(1...5, id: \.self) { position in
                    Image(systemName: position <= review.rating ? "star.fill" : "star")
                }
            }
            .font(.caption)
            .foregroundStyle(.orange)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(review.rating == 1 ? Text("1 star") : Text("\(review.rating) stars"))

            Text(review.title)
                .font(.subheadline.weight(.semibold))
            Text(review.text)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(review.author)
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 18))
        .accessibilityElement(children: .combine)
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
    RatingBreakdownSummaryDemo()
}
