// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import CryptoKit
import SwiftUI
import UIKit

/// A row for a one-time code, as in an authenticator app.
///
/// It shows the service and the account, the current six-digit code in two groups and a ring
/// that empties over the thirty seconds the code lasts. In the last five seconds the ring and
/// the digits turn red and the digits pulse, then the next code rolls in. Tapping the row copies
/// the code, without the space, and shows Copied for a moment; VoiceOver announces it.
///
/// The code is a time-based one-time password (RFC 6238): HMAC-SHA1 of the secret, six digits,
/// steps of thirty seconds. The digits and the ring stay left to right in a right-to-left
/// layout. VoiceOver reads the service and the account, then the code digit by digit and the
/// seconds left, and the row is a button that copies. With Reduce Motion the digits do not
/// pulse and the new code fades in; the ring still empties. The symbol and the ring take the
/// tint of the environment.
struct TOTPCodeRow: View {
    /// The name of the service the code signs in to.
    let issuer: String
    /// The account at that service, such as an email address.
    let account: String
    /// The shared secret in base32, as a setup QR code or a service shows it. Case, spaces and
    /// `=` padding do not matter. A secret that is not base32 shows dashes and cannot be copied.
    let secret: String
    /// The SF Symbol on the tinted square at the leading edge.
    var systemImage: String = "key.fill"
    /// Seconds added to the device clock, to correct one that drifts from the server's.
    var clockOffset: TimeInterval = 0

    @State private var copies = 0
    @State private var showsCopied = false
    @ScaledMetric(relativeTo: .body) private var iconSize = 40.0
    @ScaledMetric(relativeTo: .body) private var ringSize = 30.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let key = TOTPCodeRowLogic.decodeBase32(secret).flatMap { $0.isEmpty ? nil : $0 }
        let offset = clockOffset
        let start = TOTPCodeRowLogic.tickStart(now: .now, clockOffset: offset)

        TimelineView(.periodic(from: start, by: 1)) { context in
            let date = context.date.addingTimeInterval(offset)
            let code = key.map { TOTPCodeRowLogic.code(secret: $0, at: date) }
            let secondsLeft = TOTPCodeRowLogic.secondsLeft(at: date)

            Button {
                copy(key)
            } label: {
                row(code: code, secondsLeft: secondsLeft)
                    .foregroundStyle(Color.primary)
            }
            .disabled(key == nil)
            .accessibilityLabel(Text(verbatim: "\(issuer), \(account)"))
            .accessibilityValue(accessibilityValue(code: code, secondsLeft: secondsLeft))
            .accessibilityHint(Text("Copies the code"))
            .accessibilityAddTraits(.updatesFrequently)
        }
        .sensoryFeedback(.success, trigger: copies)
        .task(id: copies) {
            guard copies > 0 else { return }
            do {
                try await Task.sleep(for: .seconds(1.5))
            } catch {
                return
            }
            withAnimation(.smooth) { showsCopied = false }
        }
    }

    @ViewBuilder
    private func row(code: String?, secondsLeft: Int) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    icon
                    Spacer(minLength: 0)
                    ring(secondsLeft: secondsLeft)
                }
                names
                digits(code: code, secondsLeft: secondsLeft)
            }
        } else {
            HStack(spacing: 14) {
                icon
                VStack(alignment: .leading, spacing: 2) {
                    names
                    digits(code: code, secondsLeft: secondsLeft)
                }
                Spacer(minLength: 0)
                ring(secondsLeft: secondsLeft)
            }
        }
    }

    private var icon: some View {
        Image(systemName: systemImage)
            .font(.system(size: iconSize * 0.45, weight: .semibold))
            .foregroundStyle(.tint)
            .frame(width: iconSize, height: iconSize)
            .background(.tint.opacity(0.15), in: .rect(cornerRadius: iconSize * 0.28, style: .continuous))
    }

    private var names: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(issuer)
                .font(.subheadline.weight(.semibold))

            ZStack(alignment: .leading) {
                Text(account)
                    .foregroundStyle(.secondary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? nil : 1)
                    .opacity(showsCopied ? 0 : 1)
                HStack(spacing: 4) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    Text("Copied")
                        .foregroundStyle(.secondary)
                }
                .opacity(showsCopied ? 1 : 0)
            }
            .font(.footnote)
        }
    }

    private func digits(code: String?, secondsLeft: Int) -> some View {
        let expiring = TOTPCodeRowLogic.isExpiring(secondsLeft: secondsLeft)
        let pulses = expiring && !reduceMotion
        let text = code.map { TOTPCodeRowLogic.groups(of: $0).joined(separator: " ") } ?? "––– –––"

        return Text(verbatim: text)
            .font(.system(.title, design: .rounded, weight: .semibold).monospacedDigit())
            .foregroundStyle(expiring ? AnyShapeStyle(.red) : AnyShapeStyle(.primary))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .contentTransition(reduceMotion ? .opacity : .numericText())
            .animation(.snappy, value: code)
            .animation(.smooth, value: expiring)
            .environment(\.layoutDirection, .leftToRight)
            .keyframeAnimator(initialValue: 1.0, trigger: secondsLeft) { content, scale in
                content.scaleEffect(pulses ? scale : 1, anchor: .leading)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(1.08, duration: 0.12)
                    CubicKeyframe(1, duration: 0.35)
                }
            }
    }

    private func ring(secondsLeft: Int) -> some View {
        let expiring = TOTPCodeRowLogic.isExpiring(secondsLeft: secondsLeft)
        let lineWidth = ringSize * 0.12

        return ZStack {
            Circle()
                .stroke(.quaternary, lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: TOTPCodeRowLogic.ringFraction(secondsLeft: secondsLeft))
                .stroke(expiring ? AnyShapeStyle(.red) : AnyShapeStyle(.tint), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 1), value: secondsLeft)
            Text(secondsLeft, format: .number)
                .font(.caption2.weight(.semibold).monospacedDigit())
                .foregroundStyle(expiring ? AnyShapeStyle(.red) : AnyShapeStyle(.secondary))
        }
        .frame(width: ringSize, height: ringSize)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityHidden(true)
    }

    private func accessibilityValue(code: String?, secondsLeft: Int) -> Text {
        guard let code else { return Text("Invalid secret") }
        let left = Duration.seconds(secondsLeft).formatted(.units(allowed: [.seconds], width: .wide))
        return Text("\(TOTPCodeRowLogic.spelledOut(code)), \(left) left")
    }

    private func copy(_ key: Data?) {
        guard let key else { return }
        UIPasteboard.general.string = TOTPCodeRowLogic.code(secret: key, at: .now.addingTimeInterval(clockOffset))
        copies += 1
        withAnimation(.smooth) { showsCopied = true }
        AccessibilityNotification.Announcement(String(localized: "Copied")).post()
    }
}

/// The time-based one-time password behind a ``TOTPCodeRow``, and the numbers it shows.
nonisolated enum TOTPCodeRowLogic {
    /// How long a code lasts, in seconds.
    static let period = 30
    /// The seconds left from which a code is about to expire.
    static let warningSeconds = 5

    private static let base32Alphabet = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ234567")
    private static let bitsPerByte = 8

    /// The bytes of a base32 secret, ignoring case, spaces and `=` padding, or `nil` when it
    /// has any other character.
    static func decodeBase32(_ text: String) -> Data? {
        var characters = text.uppercased().filter { !$0.isWhitespace }
        while characters.last == "=" {
            characters.removeLast()
        }
        var bytes: [UInt8] = []
        var buffer: UInt32 = 0
        var bits = 0
        for character in characters {
            guard let value = base32Alphabet.firstIndex(of: character) else { return nil }
            buffer = buffer << 5 | UInt32(value)
            bits += 5
            if bits >= bitsPerByte {
                bits -= bitsPerByte
                bytes.append(UInt8(truncatingIfNeeded: buffer >> UInt32(bits)))
            }
        }
        return Data(bytes)
    }

    /// The code for a moment: the counter is the number of whole periods since 1970.
    static func code(secret: Data, at date: Date, digits: Int = 6) -> String {
        let steps = (max(0, date.timeIntervalSince1970) / Double(period)).rounded(.down)
        return code(secret: secret, counter: UInt64(steps), digits: digits)
    }

    /// The HMAC-based one-time password (RFC 4226) for a counter, padded with zeros to `digits`.
    static func code(secret: Data, counter: UInt64, digits: Int = 6) -> String {
        let message = withUnsafeBytes(of: counter.bigEndian) { Data($0) }
        let mac = Array(HMAC<Insecure.SHA1>.authenticationCode(for: message, using: SymmetricKey(data: secret)))
        let offset = Int(mac[mac.count - 1] & 0x0f)
        let truncated = mac[offset..<offset + 4].reduce(UInt64(0)) { $0 << bitsPerByte | UInt64($1) } & 0x7fff_ffff
        let modulus = (0..<digits).reduce(UInt64(1)) { result, _ in result * 10 }
        let number = String(truncated % modulus)
        return String(repeating: "0", count: max(0, digits - number.count)) + number
    }

    /// The whole seconds the code of a moment has left, from the period down to 1.
    static func secondsLeft(at date: Date) -> Int {
        let seconds = Int(date.timeIntervalSince1970.rounded(.down))
        return period - (seconds % period + period) % period
    }

    /// Whether a code with these seconds left is about to expire.
    static func isExpiring(secondsLeft: Int) -> Bool {
        secondsLeft <= warningSeconds
    }

    /// How full the ring is drawn while a second goes by: the part of the period left at its end,
    /// so the ring reaches empty as the code expires.
    static func ringFraction(secondsLeft: Int) -> Double {
        Double(secondsLeft - 1) / Double(period)
    }

    /// The code in two halves, the first one longer when the count is odd.
    static func groups(of code: String) -> [String] {
        let middle = code.index(code.startIndex, offsetBy: (code.count + 1) / 2)
        return [String(code[..<middle]), String(code[middle...])]
    }

    /// The digits of a code separated by spaces, so VoiceOver reads them one by one.
    static func spelledOut(_ code: String) -> String {
        code.map(String.init).joined(separator: " ")
    }

    /// The first tick of a once-a-second schedule that lands on whole seconds of the corrected clock.
    static func tickStart(now: Date, clockOffset: TimeInterval) -> Date {
        let corrected = (now.timeIntervalSince1970 + clockOffset).rounded(.down)
        return Date(timeIntervalSince1970: corrected - clockOffset)
    }
}

// MARK: - Demo

struct TOTPCodeRowDemo: View {
    /// Only for this demo: shifts its clock so the codes roll over a few seconds after it opens.
    @State private var clockOffset: TimeInterval = {
        let elapsed = Date.now.timeIntervalSince1970.rounded(.down).truncatingRemainder(dividingBy: 30)
        return 21 - elapsed
    }()

    var body: some View {
        NavigationStack {
            List {
                Section {
                    TOTPCodeRow(issuer: "Orbit Mail", account: "ana.lopez@example.com", secret: "N5ZG E2LU FVWW C2LM FVSG K3LP EE", systemImage: "envelope.fill", clockOffset: clockOffset)
                        .tint(.blue)
                    TOTPCodeRow(issuer: "Lumen Cloud", account: "ana@lumen.example", secret: "GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ", systemImage: "cloud.fill", clockOffset: clockOffset)
                        .tint(.orange)
                    TOTPCodeRow(issuer: "Copperline Bank", account: "Personal checking", secret: "mnxxa4dfojwgs3tffvrgc3tlfvsgk3lp", systemImage: "building.columns.fill", clockOffset: clockOffset)
                        .tint(.green)
                    TOTPCodeRow(issuer: "Fieldnote", account: "ana_writes", secret: "MZUWK3DENZXXIZJNONQW24DMMU======", systemImage: "note.text", clockOffset: clockOffset)
                        .tint(.purple)
                } footer: {
                    Text("Tap a code to copy it. Codes change every 30 seconds.")
                }
            }
            .navigationTitle("Codes")
        }
    }
}

#Preview {
    TOTPCodeRowDemo()
}
