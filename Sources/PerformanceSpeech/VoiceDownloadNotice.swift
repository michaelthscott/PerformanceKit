//
//  VoiceDownloadNotice.swift
//  PerformanceKit
//
//  Created by Michael Scott on 11/11/2026.
//

import SwiftUI

/// Asks for the preferred voices to be downloaded while any aren't installed, saying where.
/// Apps can't download voices themselves, so the listener has to, in the system's settings.
public struct VoiceDownloadNotice: View {
    @Environment(Speakers.self) var speakers
    /// What's recited, as the notice names it, such as "The ballad".
    let work: String

    /// A notice that names what's recited, such as "The ballad".
    public init(work: String) {
        self.work = work
    }

    /// Where the voices in the language are downloaded on this platform.
    private static func whereToDownload(_ language: String) -> String {
        let languageName = Locale.current.localizedString(forIdentifier: language) ?? language
        #if os(macOS)
        return "System Settings → Accessibility → Read & Speak → System voice → Manage Voices… → \(languageName)"
        #else
        return "Settings → Accessibility → Read & Speak → Voices → \(languageName)"
        #endif
    }

    public var body: some View {
        if !speakers.missingVoices.isEmpty {
            let voices = speakers.missingVoiceNames.map { "\($0) (Enhanced)" }.formatted(.list(type: .and))
            let places = Array(Set(speakers.missingVoices.map(\.language))).sorted().map(Self.whereToDownload).formatted(.list(type: .and))
            Label {
                VStack(alignment: .leading, spacing: 4) {
                    Text("\(work) is best recited by \(voices). Download them in \(places).")
                    Text("Until then, other voices stand in.")
                        .foregroundStyle(.secondary)
                }
            } icon: {
                Image(systemName: "arrow.down.circle")
            }
            .font(.callout)
        }
    }
}
