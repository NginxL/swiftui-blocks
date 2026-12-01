// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// A player on a ``PodiumLeaderboard``.
struct PodiumLeaderboardPlayer: Identifiable, Equatable {
    /// What tells the player apart, kept when the name or the score changes.
    let id: String
    /// The name shown on the podium or in the row.
    var name: String
    /// The score that sets the rank. Higher is better.
    var score: Int
    /// The color behind the initials, which turn white or black to stay readable on it.
    var color: Color
}

/// The place of a player in a ranking.
nonisolated struct PodiumLeaderboardStanding: Equatable, Sendable {
    /// The player.
    let id: String
    /// The rank, from 1. Equal scores share it.
    let rank: Int
    /// Whether another player has the same score.
    let isTied: Bool
}

/// The rules of a ``PodiumLeaderboard`` that do not need a view.
nonisolated enum PodiumLeaderboardLogic {
    /// How many players stand on the podium.
    static let podiumSize = 3

    /// The players ordered by score, highest first, with competition ranking: 1, 2, 2, 4.
    ///
    /// Equal scores share a rank and keep the order they are given in, so pass the players in
    /// the order that breaks a tie, like who got there first.
    static func standings(_ scores: [(id: String, score: Int)]) -> [PodiumLeaderboardStanding] {
        let ordered = scores.enumerated().sorted { a, b in
            a.element.score == b.element.score ? a.offset < b.offset : a.element.score > b.element.score
        }
        .map(\.element)

        return ordered.enumerated().map { index, entry in
            let rank = (ordered.firstIndex { $0.score == entry.score } ?? index) + 1
            let tied = ordered.indices.contains { $0 != index && ordered[$0].score == entry.score }
            return PodiumLeaderboardStanding(id: entry.id, rank: rank, isTied: tied)
        }
    }

    /// The positions on the podium from leading to trailing: second, first and third.
    static func podiumPlaces(count: Int) -> [Int] {
        [1, 0, 2].filter { $0 < min(count, podiumSize) }
    }

    /// How many places each player went up, or down when negative, between two orders.
    ///
    /// Players who kept their place, or who were not in the old order, are left out.
    static func movements(from old: [String], to new: [String]) -> [String: Int] {
        var moves: [String: Int] = [:]
        for (index, id) in new.enumerated() {
            guard let before = old.firstIndex(of: id), before != index else { continue }
            moves[id] = before - index
        }
        return moves
    }

    /// The first letter of each of the first two words of a name, in capitals.
    static func initials(of name: String) -> String {
        name.split(separator: " ").prefix(2).compactMap(\.first).map { String($0).uppercased() }.joined()
    }
}

/// A leaderboard whose top three stand on a podium and the rest follow as a ranked list.
///
/// The first stands in the middle with a crown, the second and the third at its sides. On
/// appear the blocks rise and the avatars drop onto them. When scores change, rows and podium
/// places move to their new order with a spring, an avatar flies between the list and the
/// podium, the scores roll and a small arrow shows who went up or down. The row of the current
/// player takes the tint. Equal scores share a rank.
///
/// With Reduce Motion nothing rises, drops or slides: changes crossfade. VoiceOver reads the
/// podium in rank order, first to third, and each player as rank, name and score. Right-to-left
/// mirrors the podium, which keeps the first in the middle. At accessibility text sizes the
/// rows stack their content.
struct PodiumLeaderboard: View {
    /// The players, in any order. Equal scores keep this order, so it breaks ties.
    let players: [PodiumLeaderboardPlayer]
    /// The player whose row and avatar are highlighted, or `nil` for none.
    var currentPlayerID: String? = nil

    @Namespace private var namespace
    @State private var hasRisen = false
    @State private var movements: [String: Int] = [:]
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .title) private var podiumAvatar: CGFloat = 60
    @ScaledMetric(relativeTo: .body) private var rowAvatar: CGFloat = 40
    @ScaledMetric(relativeTo: .title) private var firstBlockHeight: CGFloat = 120
    @ScaledMetric(relativeTo: .body) private var rankWidth: CGFloat = 28

    private let blockShares: [CGFloat] = [1, 0.72, 0.52]
    private let cornerRadius: CGFloat = 14
    private let spacing: CGFloat = 8
    private let podiumGap: CGFloat = 10
    private let medals: [[Color]] = [
        [Color(red: 0.98, green: 0.76, blue: 0.24), Color(red: 0.86, green: 0.55, blue: 0.08)],
        [Color(red: 0.74, green: 0.78, blue: 0.84), Color(red: 0.52, green: 0.57, blue: 0.65)],
        [Color(red: 0.88, green: 0.58, blue: 0.38), Color(red: 0.64, green: 0.37, blue: 0.21)],
    ]

    private var standings: [PodiumLeaderboardStanding] {
        PodiumLeaderboardLogic.standings(players.map { (id: $0.id, score: $0.score) })
    }

    private var motion: Animation {
        reduceMotion ? .easeInOut(duration: 0.35) : .spring(duration: 0.6, bounce: 0.25)
    }

    var body: some View {
        let standings = standings
        let byID = Dictionary(players.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let places = PodiumLeaderboardLogic.podiumPlaces(count: standings.count)

        ScrollView {
            VStack(spacing: 20) {
                podium(standings, places: places, byID: byID)

                VStack(spacing: spacing) {
                    ForEach(Array(standings.enumerated().dropFirst(places.count)), id: \.element.id) { position, standing in
                        if let player = byID[standing.id] {
                            row(player, standing: standing, position: position)
                                .id(key(player.id, position))
                                .transition(.opacity)
                        }
                    }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 24)
        }
        .animation(motion, value: players)
        .onChange(of: standings.map(\.id)) { old, new in
            movements = PodiumLeaderboardLogic.movements(from: old, to: new)
        }
        .onAppear {
            hasRisen = true
        }
    }

    // MARK: - Podium

    private func podium(_ standings: [PodiumLeaderboardStanding], places: [Int], byID: [String: PodiumLeaderboardPlayer]) -> some View {
        ZStack(alignment: .bottom) {
            HStack(alignment: .bottom, spacing: podiumGap) {
                ForEach(places, id: \.self) { position in
                    block(standings[position], position: position)
                }
            }
            .accessibilityHidden(true)

            HStack(alignment: .bottom, spacing: podiumGap) {
                ForEach(places.map { (position: $0, id: standings[$0].id) }, id: \.id) { position, id in
                    if let player = byID[id] {
                        podiumPlayer(player, standing: standings[position], position: position)
                            .id(key(player.id, position))
                            .transition(.opacity)
                    }
                }
            }
            .accessibilityElement(children: .contain)
        }
        .frame(maxWidth: 420)
        .padding(.top, podiumAvatar * 0.4)
    }

    private func block(_ standing: PodiumLeaderboardStanding, position: Int) -> some View {
        UnevenRoundedRectangle(topLeadingRadius: cornerRadius, topTrailingRadius: cornerRadius)
            .fill(LinearGradient(colors: medals[position], startPoint: .top, endPoint: .bottom))
            .overlay(alignment: .top) {
                Text(standing.rank, format: .number)
                    .font(.system(.largeTitle, design: .rounded, weight: .heavy))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.25), radius: 2, y: 1)
                    .padding(.top, 10)
                    .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(standing.rank)))
            }
            .frame(maxWidth: .infinity)
            .frame(height: firstBlockHeight * blockShares[position])
            .scaleEffect(x: 1, y: hasRisen ? 1 : 0.01, anchor: .bottom)
            .animation(reduceMotion ? nil : .spring(duration: 0.6, bounce: 0.3).delay(delay(position)), value: hasRisen)
    }

    private func podiumPlayer(_ player: PodiumLeaderboardPlayer, standing: PodiumLeaderboardStanding, position: Int) -> some View {
        VStack(spacing: 4) {
            avatar(player, diameter: podiumAvatar, position: position, onPodium: true)
                .overlay(alignment: .top) {
                    if standing.rank == 1 {
                        Image(systemName: "crown.fill")
                            .font(.system(size: podiumAvatar * 0.4))
                            .foregroundStyle(LinearGradient(colors: medals[0], startPoint: .top, endPoint: .bottom))
                            .rotationEffect(.degrees(-12))
                            .offset(y: -podiumAvatar * 0.42)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.bottom, 4)

            Text(verbatim: player.name)
                .font(.subheadline.weight(.semibold))
                .lineLimit(2)
                .minimumScaleFactor(0.5)
                .multilineTextAlignment(.center)

            score(player)
                .font(.footnote.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .geometryGroup()
        .padding(.bottom, firstBlockHeight * blockShares[position] + spacing)
        .offset(y: hasRisen ? 0 : -podiumAvatar * 2)
        .opacity(hasRisen ? 1 : 0)
        .animation(reduceMotion ? nil : .spring(duration: 0.55, bounce: 0.4).delay(delay(position) + 0.35), value: hasRisen)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label(player, standing: standing))
        .accessibilityValue(value(player))
        .accessibilitySortPriority(Double(PodiumLeaderboardLogic.podiumSize - position))
    }

    // MARK: - Rows

    private func row(_ player: PodiumLeaderboardPlayer, standing: PodiumLeaderboardStanding, position: Int) -> some View {
        let isCurrent = player.id == currentPlayerID
        let rank = VStack(spacing: 0) {
            Text(standing.rank, format: .number)
                .font(.headline.monospacedDigit())
                .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(standing.rank)))
            movementArrow(player.id)
        }
        .frame(minWidth: rankWidth)
        let name = HStack(spacing: 6) {
            Text(verbatim: player.name)
                .font(.body.weight(isCurrent ? .semibold : .regular))
            if isCurrent {
                Text("You")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.tint)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(.tint.opacity(0.15), in: .capsule)
            }
        }
        let points = score(player).font(.body.weight(.semibold))

        return Group {
            if dynamicTypeSize.isAccessibilitySize {
                VStack(alignment: .leading, spacing: spacing) {
                    HStack(spacing: 12) {
                        rank
                        avatar(player, diameter: rowAvatar, position: position, onPodium: false)
                    }
                    name
                    points
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                HStack(spacing: 12) {
                    rank
                    avatar(player, diameter: rowAvatar, position: position, onPodium: false)
                    name
                    Spacer(minLength: spacing)
                    points
                }
            }
        }
        .geometryGroup()
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(isCurrent ? AnyShapeStyle(.tint.opacity(0.14)) : AnyShapeStyle(.fill.quaternary), in: .rect(cornerRadius: cornerRadius))
        .overlay {
            if isCurrent {
                RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.tint, lineWidth: 1.5)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label(player, standing: standing))
        .accessibilityValue(value(player))
    }

    @ViewBuilder
    private func movementArrow(_ id: String) -> some View {
        if let move = movements[id] {
            Image(systemName: move > 0 ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
                .font(.system(size: rankWidth * 0.3))
                .foregroundStyle(move > 0 ? .green : .red)
                .transition(.opacity)
        }
    }

    // MARK: - Pieces

    private func avatar(_ player: PodiumLeaderboardPlayer, diameter: CGFloat, position: Int, onPodium: Bool) -> some View {
        let ringed = onPodium && player.id == currentPlayerID

        return Circle()
            .fill(player.color.gradient)
            .overlay {
                Text(verbatim: PodiumLeaderboardLogic.initials(of: player.name))
                    .font(.system(size: diameter * 0.38, weight: .bold, design: .rounded))
                    .foregroundStyle(PodiumLeaderboardContrastingForeground(background: player.color))
            }
            .frame(width: diameter, height: diameter)
            .padding(ringed ? 3 : 0)
            .overlay {
                if ringed {
                    Circle().strokeBorder(.tint, lineWidth: 3)
                }
            }
            .matchedGeometryEffect(id: key(player.id, position), in: namespace)
            .accessibilityHidden(true)
    }

    private func score(_ player: PodiumLeaderboardPlayer) -> some View {
        Text(player.score, format: .number)
            .monospacedDigit()
            .contentTransition(reduceMotion ? .opacity : .numericText(value: Double(player.score)))
    }

    private func label(_ player: PodiumLeaderboardPlayer, standing: PodiumLeaderboardStanding) -> Text {
        standing.isTied
            ? Text("Rank \(standing.rank), tied, \(player.name), score \(player.score)")
            : Text("Rank \(standing.rank), \(player.name), score \(player.score)")
    }

    private func value(_ player: PodiumLeaderboardPlayer) -> Text {
        let isCurrent = player.id == currentPlayerID
        switch (isCurrent, movements[player.id].map { $0 > 0 }) {
        case (true, true?): return Text("You, moved up")
        case (true, false?): return Text("You, moved down")
        case (true, nil): return Text("You")
        case (false, true?): return Text("Moved up")
        case (false, false?): return Text("Moved down")
        case (false, nil): return Text("")
        }
    }

    /// The identity of a player's views: the player, or with Reduce Motion the player in one place, so a move crossfades.
    private func key(_ id: String, _ position: Int) -> String {
        reduceMotion ? "\(id)#\(position)" : id
    }

    private func delay(_ position: Int) -> Double {
        Double(PodiumLeaderboardLogic.podiumSize - 1 - position) * 0.1
    }
}

/// White or black, whichever reads better on a color.
nonisolated struct PodiumLeaderboardContrastingForeground: ShapeStyle {
    /// The color the text sits on.
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct PodiumLeaderboardDemo: View {
    private static let league = [
        PodiumLeaderboardPlayer(id: "lena", name: "Lena Park", score: 1480, color: .pink),
        PodiumLeaderboardPlayer(id: "omar", name: "Omar Haddad", score: 1420, color: .orange),
        PodiumLeaderboardPlayer(id: "iris", name: "Iris Nakamura", score: 1365, color: .teal),
        PodiumLeaderboardPlayer(id: "sam", name: "Sam Rivera", score: 1290, color: .indigo),
        PodiumLeaderboardPlayer(id: "noah", name: "Noah Bennett", score: 1210, color: .mint),
        PodiumLeaderboardPlayer(id: "zoe", name: "Zoe Laurent", score: 1180, color: .purple),
        PodiumLeaderboardPlayer(id: "kai", name: "Kai Mendes", score: 1105, color: .blue),
        PodiumLeaderboardPlayer(id: "ada", name: "Ada Novak", score: 1040, color: .yellow),
        PodiumLeaderboardPlayer(id: "leo", name: "Leo Fischer", score: 990, color: .red),
        PodiumLeaderboardPlayer(id: "mia", name: "Mia Torres", score: 940, color: .cyan),
    ]

    private static let rounds: [[String: Int]] = [
        ["omar": 90, "mia": 40],
        ["sam": 110, "zoe": 45, "kai": 105],
        ["lena": 60, "iris": 50, "ada": 80],
    ]

    @State private var players = Self.league
    @State private var round = 0
    @State private var week = 0

    /// Only for this demo: it plays by itself until someone touches it.
    @State private var isAutoPlaying = true

    var body: some View {
        NavigationStack {
            PodiumLeaderboard(players: players, currentPlayerID: "sam")
                .id(week)
                .background(Color(.systemGroupedBackground))
                .navigationTitle("Weekly League")
                .navigationBarTitleDisplayMode(.inline)
                .safeAreaInset(edge: .bottom) {
                    Label("Ends in 2 days. The top three move up a league.", systemImage: "clock")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 12)
                        .background(.bar)
                }
        }
        .gesture(DemoTouchObserver { isAutoPlaying = false })
        .task {
            while isAutoPlaying {
                try? await Task.sleep(for: .seconds(1.3))
                guard !Task.isCancelled, isAutoPlaying else { return }
                if round == Self.rounds.count {
                    players = Self.league
                    round = 0
                    week += 1
                } else {
                    let gains = Self.rounds[round]
                    for index in players.indices {
                        players[index].score += gains[players[index].id] ?? 0
                    }
                    round += 1
                }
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
    PodiumLeaderboardDemo()
}
