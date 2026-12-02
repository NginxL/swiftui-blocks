// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A poll with a question and its options as buttons, which shows the results once you vote.
///
/// Before a vote the options are plain buttons and the results stay hidden, so they do not
/// sway the choice. After it, each option shows its share of the votes as a bar that grows
/// behind its label and a percentage that rolls up, your option gets a checkmark and the
/// option with the most votes is set in bold. The total of votes shows below. Tapping another
/// option moves your vote there, and tapping yours takes it back.
///
/// VoiceOver reads each option with its percentage once the results show, and says which one
/// is yours. With Reduce Motion the results fade in instead of growing and rolling. Right to
/// left, the bars grow from the right.
struct PollVotingCard: View {
    /// The question the poll asks.
    let question: LocalizedStringResource
    /// The options, in the order they are shown.
    let options: [String]
    /// The votes each option has from everyone else, in the order of `options`.
    ///
    /// Your vote is added on top. A missing count reads as zero, a negative one as zero, and
    /// counts past the last option are ignored.
    let votes: [Int]
    /// The index in `options` of your vote, or `nil` before voting.
    ///
    /// The card sets it when an option is tapped, and clears it when the chosen option is
    /// tapped again. An index outside `options` counts as no vote.
    @Binding var choice: Int?
    /// The color of the bars and the checkmark. The bars are translucent, so the labels over
    /// them stay in the primary style.
    var tint: Color = .accentColor

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .body) private var rowHeight: CGFloat = 48

    private let cornerRadius: CGFloat = 12
    private let resultsAnimation = Animation.smooth(duration: 0.7)

    private var validChoice: Int? {
        choice.flatMap { options.indices.contains($0) ? $0 : nil }
    }

    var body: some View {
        let counts = PollVotingCardLogic.counts(votes, optionCount: options.count, choice: validChoice)
        let percentages = PollVotingCardLogic.percentages(counts)
        let leaders = PollVotingCardLogic.leaders(counts)
        let total = counts.reduce(0, +)

        VStack(alignment: .leading, spacing: 14) {
            Text(question)
                .font(.headline)

            VStack(spacing: 8) {
                ForEach(options.indices, id: \.self) { index in
                    row(
                        index,
                        percent: percentages[index],
                        isLeading: leaders.contains(index)
                    )
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack {
                    totalText(total)
                    Spacer(minLength: 12)
                    hintText
                }
                VStack(alignment: .leading, spacing: 4) {
                    totalText(total)
                    hintText
                }
            }
            .font(.footnote)
            .foregroundStyle(.secondary)
            .transaction { $0.animation = nil }
        }
        .animation(reduceMotion ? .easeInOut(duration: 0.25) : resultsAnimation, value: validChoice)
    }

    private func row(_ index: Int, percent: Int, isLeading: Bool) -> some View {
        let hasVoted = validChoice != nil
        let isChosen = validChoice == index
        let fraction = hasVoted ? Double(percent) / 100 : 0
        let shownPercent = hasVoted ? percent : 0

        return Button {
            choice = PollVotingCardLogic.choice(afterTapping: index, current: validChoice)
        } label: {
            HStack(spacing: 8) {
                Text(options[index])
                    .fontWeight(hasVoted && isLeading ? .semibold : .regular)
                    .multilineTextAlignment(.leading)
                    .layoutPriority(1)

                if isChosen {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(tint)
                        .transition(.scale.combined(with: .opacity))
                        .accessibilityHidden(true)
                }

                Spacer(minLength: 8)

                Text(shownPercent, format: .percent)
                    .monospacedDigit()
                    .fixedSize()
                    .fontWeight(hasVoted && isLeading ? .semibold : .regular)
                    .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(shownPercent)))
                    .opacity(hasVoted ? 1 : 0)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: rowHeight, alignment: .leading)
            .background(alignment: .leading) {
                GeometryReader { proxy in
                    Rectangle()
                        .fill(tint.opacity(isLeading ? 0.32 : 0.16))
                        .frame(width: proxy.size.width * fraction)
                        .animation(reduceMotion ? nil : resultsAnimation, value: fraction)
                        .opacity(hasVoted ? 1 : 0)
                }
            }
            .background(.fill.quaternary)
            .clipShape(.rect(cornerRadius: cornerRadius))
            .overlay {
                RoundedRectangle(cornerRadius: cornerRadius)
                    .strokeBorder(isChosen ? tint : Color.secondary.opacity(0.3), lineWidth: isChosen ? 1.5 : 1)
            }
            .contentShape(.rect(cornerRadius: cornerRadius))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(options[index]))
        .accessibilityValue(accessibilityValue(percent: percent, isChosen: isChosen, hasVoted: hasVoted))
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func totalText(_ total: Int) -> some View {
        Text("^[\(total) vote](inflect: true)")
            .monospacedDigit()
    }

    @ViewBuilder
    private var hintText: some View {
        if validChoice == nil {
            Text("Vote to see the results")
        } else {
            Text("Tap your vote again to take it back")
        }
    }

    private func accessibilityValue(percent: Int, isChosen: Bool, hasVoted: Bool) -> Text {
        if !hasVoted {
            Text(verbatim: "")
        } else if isChosen {
            Text("\(percent.formatted(.percent)), your vote")
        } else {
            Text(percent, format: .percent)
        }
    }
}

/// The arithmetic of a ``PollVotingCard`` that does not need a view.
nonisolated enum PollVotingCardLogic {
    /// The votes of each option once your vote is added: one count per option, never negative.
    static func counts(_ votes: [Int], optionCount: Int, choice: Int?) -> [Int] {
        (0..<max(optionCount, 0)).map { index in
            let others = index < votes.count ? max(votes[index], 0) : 0
            return others + (choice == index ? 1 : 0)
        }
    }

    /// Whole percentages of `counts` that add up to 100, or all zero when there are no votes.
    ///
    /// Each share is rounded down, and the points still missing go to the largest remainders,
    /// the earlier option first on a tie.
    static func percentages(_ counts: [Int]) -> [Int] {
        let total = counts.reduce(0, +)
        guard total > 0 else { return counts.map { _ in 0 } }
        var percentages = counts.map { $0 * 100 / total }
        let missing = 100 - percentages.reduce(0, +)
        let byRemainder = counts.indices.sorted { first, second in
            let a = counts[first] * 100 % total
            let b = counts[second] * 100 % total
            return a == b ? first < second : a > b
        }
        for index in byRemainder.prefix(missing) {
            percentages[index] += 1
        }
        return percentages
    }

    /// The indices of the options with the most votes, all of them on a tie, or none without votes.
    static func leaders(_ counts: [Int]) -> Set<Int> {
        guard let most = counts.max(), most > 0 else { return [] }
        return Set(counts.indices.filter { counts[$0] == most })
    }

    /// Your vote after a tap on `index`: that option, or none when it was already yours.
    static func choice(afterTapping index: Int, current: Int?) -> Int? {
        index == current ? nil : index
    }
}

// MARK: - Demo

struct PollVotingCardDemo: View {
    @State private var choice: Int?
    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var userChoice: Binding<Int?> {
        Binding(
            get: { choice },
            set: { newValue in
                isAutoPlaying = false
                choice = newValue
            }
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 12) {
                    Text(verbatim: "MR")
                        .font(.subheadline.bold())
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                        .background(LinearGradient(colors: [.teal, .indigo], startPoint: .topLeading, endPoint: .bottomTrailing), in: .circle)
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(verbatim: "Maya Rivera")
                            .font(.subheadline.bold())
                        Text("Team lead · 2h")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    Image(systemName: "ellipsis")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }

                Text("Planning the spring offsite. Pick your favorite and I'll book it on Friday.")
                    .font(.subheadline)

                PollVotingCard(
                    question: "Where should we go?",
                    options: ["Mountain cabin", "Beach house", "City hotel", "Stay remote"],
                    votes: [6, 6, 3, 2],
                    choice: userChoice,
                    tint: .indigo
                )

                HStack(spacing: 24) {
                    Label("12", systemImage: "heart")
                    Label("5", systemImage: "bubble.left")
                    Spacer()
                    Image(systemName: "square.and.arrow.up")
                        .accessibilityHidden(true)
                }
                .font(.subheadline)
                .foregroundStyle(.secondary)
            }
            .padding(18)
            .background(Color(.secondarySystemGroupedBackground), in: .rect(cornerRadius: 22))
            .padding(.horizontal, 16)
            .padding(.vertical, 24)
            .frame(maxWidth: .infinity, minHeight: 760)
        }
        .background(Color(.systemGroupedBackground))
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task(id: reduceMotion) {
            guard !reduceMotion else { return }
            let steps: [Int?] = [1, 0, nil]
            var step = 0
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(2.5))
                guard !Task.isCancelled, isAutoPlaying else { return }
                choice = steps[step % steps.count]
                step += 1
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
    PollVotingCardDemo()
}
