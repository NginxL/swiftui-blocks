// SPDX-License-Identifier: MIT
// Copyright (c) 2026 Oscar Canton and SwiftUI Blocks contributors

import SwiftUI

/// One choice of a picker row.
nonisolated struct SettingsScreenGroupedOption: Identifiable {
    /// The value the picker writes to its selection.
    let id: String
    /// The text shown for the choice.
    let title: LocalizedStringResource
}

/// What a settings row does, which decides the control at its trailing end.
nonisolated enum SettingsScreenGroupedRowKind {
    /// A switch.
    case toggle(Binding<Bool>)
    /// A disclosure that pushes the screen's detail for the row's `id`, with an optional value before the chevron.
    case link(value: LocalizedStringResource? = nil)
    /// A menu of choices that shows the current one.
    case picker(Binding<String>, options: [SettingsScreenGroupedOption])
    /// A plain action.
    case button(() -> Void)
    /// An action that deletes or signs out, drawn in red.
    case destructive(() -> Void)
}

/// One row: a symbol on a colored rounded square, a title, and the control of its kind.
nonisolated struct SettingsScreenGroupedRow: Identifiable {
    /// A unique name for the row, also the one passed to the screen's `detail` when a link row is tapped.
    let id: String
    /// The text of the row, which the search matches.
    let title: LocalizedStringResource
    /// The SF Symbol on the square, or `nil` for no square.
    var systemImage: String?
    /// The fill of the square. The symbol takes white or black from it.
    var iconColor: Color = .gray
    /// The control of the row.
    let kind: SettingsScreenGroupedRowKind
}

/// A group of rows with an optional header and footer.
nonisolated struct SettingsScreenGroupedSection: Identifiable {
    /// A unique name for the section.
    let id: String
    /// The small text above the group.
    var header: LocalizedStringResource?
    /// The text under the group, hidden while searching.
    var footer: LocalizedStringResource?
    /// The rows, in order.
    let rows: [SettingsScreenGroupedRow]
}

/// The person at the top of the screen, as a row that pushes the screen's detail for `id`.
nonisolated struct SettingsScreenGroupedProfile {
    /// The name passed to the screen's `detail` when the row is tapped.
    var id = "profile"
    /// The person's name, from which the avatar takes its initials.
    let name: String
    /// The line under the name.
    let subtitle: LocalizedStringResource
    /// The color of the avatar.
    var color: Color = .blue
}

nonisolated enum SettingsScreenGroupedLogic {
    static func filtered(_ sections: [SettingsScreenGroupedSection], query: String) -> [SettingsScreenGroupedSection] {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return sections }
        return sections.compactMap { section in
            let rows = section.rows.filter {
                String(localized: $0.title).range(of: query, options: [.caseInsensitive, .diacriticInsensitive]) != nil
            }
            guard !rows.isEmpty else { return nil }
            return SettingsScreenGroupedSection(id: section.id, header: section.header, footer: section.footer, rows: rows)
        }
    }

    static func initials(of name: String) -> String {
        let words = name.split(whereSeparator: \.isWhitespace)
        return [words.first, words.count > 1 ? words.last : nil]
            .compactMap { $0?.first.map { String($0).uppercased() } }
            .joined()
    }
}

/// A settings screen in the style of the Settings app: an optional profile row, then grouped
/// sections of rows with a switch, a value that pushes a detail, a picker, a button or a
/// destructive action, and a search field that filters the rows by title.
///
/// Put it inside a `NavigationStack` and set the title there. Every control is a native one in a
/// grouped `List`, so Dynamic Type, right-to-left and VoiceOver behave as in the system. While
/// searching, the profile row and the footers hide, and sections with no match drop out.
struct SettingsScreenGrouped<Detail: View>: View {
    /// The groups of rows.
    let sections: [SettingsScreenGroupedSection]
    /// The person shown on top, or `nil` for none.
    var profile: SettingsScreenGroupedProfile?
    /// The placeholder of the search field.
    var searchPrompt: LocalizedStringResource = "Search"
    /// The screen pushed for the `id` of a tapped link row or of the profile.
    @ViewBuilder let detail: (String) -> Detail

    @State private var query = ""
    @ScaledMetric(relativeTo: .body) private var iconSize = 29.0
    @ScaledMetric(relativeTo: .title) private var avatarSize = 60.0

    private var isSearching: Bool { !query.trimmingCharacters(in: .whitespaces).isEmpty }

    var body: some View {
        let visible = SettingsScreenGroupedLogic.filtered(sections, query: query)
        List {
            if let profile, !isSearching {
                Section {
                    NavigationLink(value: SettingsScreenGroupedRoute(id: profile.id)) { profileRow(profile) }
                }
            }
            ForEach(visible) { section in
                Section {
                    ForEach(section.rows) { row($0) }
                } header: {
                    if let header = section.header { Text(header) }
                } footer: {
                    if let footer = section.footer, !isSearching { Text(footer) }
                }
            }
        }
        .listStyle(.insetGrouped)
        .searchable(text: $query, prompt: Text(searchPrompt))
        .overlay {
            if visible.isEmpty, isSearching {
                ContentUnavailableView.search(text: query)
                    .background(Color(.systemGroupedBackground))
            }
        }
        .navigationDestination(for: SettingsScreenGroupedRoute.self) { detail($0.id) }
    }

    @ViewBuilder
    private func row(_ row: SettingsScreenGroupedRow) -> some View {
        switch row.kind {
        case .toggle(let isOn):
            Toggle(isOn: isOn) { label(row) }
        case .link(let value):
            NavigationLink(value: SettingsScreenGroupedRoute(id: row.id)) {
                LabeledContent {
                    if let value { Text(value) }
                } label: {
                    label(row)
                }
            }
        case .picker(let selection, let options):
            Picker(selection: selection) {
                ForEach(options) { Text($0.title).tag($0.id) }
            } label: {
                label(row)
            }
        case .button(let action):
            Button(action: action) { label(row) }
                .tint(.primary)
        case .destructive(let action):
            Button(role: .destructive, action: action) { label(row) }
        }
    }

    private func label(_ row: SettingsScreenGroupedRow) -> some View {
        Label {
            Text(row.title)
        } icon: {
            if let systemImage = row.systemImage {
                Image(systemName: systemImage)
                    .font(.system(size: iconSize * 0.55, weight: .medium))
                    .foregroundStyle(SettingsScreenGroupedContrastingForeground(background: row.iconColor))
                    .frame(width: iconSize, height: iconSize)
                    .background(row.iconColor.gradient, in: .rect(cornerRadius: iconSize * 0.24, style: .continuous))
                    .accessibilityHidden(true)
            }
        }
    }

    private func profileRow(_ profile: SettingsScreenGroupedProfile) -> some View {
        HStack(spacing: 14) {
            Text(SettingsScreenGroupedLogic.initials(of: profile.name))
                .font(.title2.weight(.semibold))
                .foregroundStyle(SettingsScreenGroupedContrastingForeground(background: profile.color))
                .frame(width: avatarSize, height: avatarSize)
                .background(profile.color.gradient, in: .circle)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(profile.name)
                    .font(.title3.weight(.semibold))
                Text(profile.subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

private nonisolated struct SettingsScreenGroupedRoute: Hashable {
    let id: String
}

/// White or black, whichever reads better on `background`. Black only on a
/// light color, so the system's own colors keep white.
nonisolated struct SettingsScreenGroupedContrastingForeground: ShapeStyle {
    let background: Color

    func resolve(in environment: EnvironmentValues) -> Color {
        let color = background.resolve(in: environment)
        let luminance = 0.2126 * color.linearRed + 0.7152 * color.linearGreen + 0.0722 * color.linearBlue
        return luminance > 0.5 ? .black : .white
    }
}

// MARK: - Demo

struct SettingsScreenGroupedDemo: View {
    @State private var allowNotifications = true
    @State private var sounds = false
    @State private var theme = "system"
    @State private var appLock = true
    @State private var location = "while-using"
    @State private var signedOut = false
    @State private var rated = false

    private let locationOptions = [
        SettingsScreenGroupedOption(id: "never", title: "Never"),
        SettingsScreenGroupedOption(id: "ask", title: "Ask Next Time"),
        SettingsScreenGroupedOption(id: "while-using", title: "While Using the App"),
        SettingsScreenGroupedOption(id: "always", title: "Always"),
    ]

    var body: some View {
        NavigationStack {
            SettingsScreenGrouped(sections: sections, profile: SettingsScreenGroupedProfile(name: "Alex Rivera", subtitle: "Account, Sync & Devices", color: .indigo)) { id in
                if id == "location" {
                    Form {
                        Section {
                            Picker("Allow Location Access", selection: $location) {
                                ForEach(locationOptions) { Text($0.title).tag($0.id) }
                            }
                            .pickerStyle(.inline)
                            .labelsHidden()
                        } footer: {
                            Text("Nearby places and the local weather use your location.")
                        }
                    }
                    .navigationTitle("Location")
                } else {
                    ContentUnavailableView("Nothing here yet", systemImage: "gearshape", description: Text("Your app shows this setting's screen here."))
                }
            }
            .navigationTitle("Settings")
        }
        .preferredColorScheme(theme == "light" ? .light : theme == "dark" ? .dark : nil)
        .alert("Signed out", isPresented: $signedOut) {
            Button("OK") {}
        } message: {
            Text("In your app, this is where the session ends.")
        }
        .alert("Thanks for rating", isPresented: $rated) {
            Button("OK") {}
        } message: {
            Text("In your app, this would open the review prompt.")
        }
    }

    private var sections: [SettingsScreenGroupedSection] {
        [
            SettingsScreenGroupedSection(id: "notifications", header: "Notifications", footer: "Sounds play only for messages from your contacts.", rows: [
                SettingsScreenGroupedRow(id: "allow", title: "Allow Notifications", systemImage: "bell.badge.fill", iconColor: .red, kind: .toggle($allowNotifications)),
                SettingsScreenGroupedRow(id: "sounds", title: "Sounds", systemImage: "speaker.wave.2.fill", iconColor: .pink, kind: .toggle($sounds)),
            ]),
            SettingsScreenGroupedSection(id: "appearance", header: "Appearance", rows: [
                SettingsScreenGroupedRow(id: "theme", title: "Theme", systemImage: "circle.lefthalf.filled", iconColor: .blue, kind: .picker($theme, options: [
                    SettingsScreenGroupedOption(id: "system", title: "System"),
                    SettingsScreenGroupedOption(id: "light", title: "Light"),
                    SettingsScreenGroupedOption(id: "dark", title: "Dark"),
                ])),
                SettingsScreenGroupedRow(id: "text-size", title: "Text Size", systemImage: "textformat.size", iconColor: .cyan, kind: .link(value: "Default")),
            ]),
            SettingsScreenGroupedSection(id: "privacy", header: "Privacy", rows: [
                SettingsScreenGroupedRow(id: "app-lock", title: "Lock with Face ID", systemImage: "faceid", iconColor: .green, kind: .toggle($appLock)),
                SettingsScreenGroupedRow(id: "location", title: "Location", systemImage: "location.fill", iconColor: .blue, kind: .link(value: locationOptions.first { $0.id == location }?.title)),
            ]),
            SettingsScreenGroupedSection(id: "about", header: "About", footer: "Version 2.4 (318)", rows: [
                SettingsScreenGroupedRow(id: "help", title: "Help & Feedback", systemImage: "questionmark.circle.fill", iconColor: .orange, kind: .link()),
                SettingsScreenGroupedRow(id: "rate", title: "Rate the App", systemImage: "star.fill", iconColor: .purple, kind: .button { rated = true }),
            ]),
            SettingsScreenGroupedSection(id: "session", rows: [
                SettingsScreenGroupedRow(id: "sign-out", title: "Sign Out", kind: .destructive { signedOut = true }),
            ]),
        ]
    }
}

#Preview {
    SettingsScreenGroupedDemo()
}
