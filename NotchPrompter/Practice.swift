import SwiftUI
import AVFoundation
import NotchPrompterKit

final class PracticeQueue: ObservableObject {
    static let shared = PracticeQueue()
    @Published private(set) var ids: [UUID] = []
    func toggle(_ id: UUID) {
        if ids.contains(id) { ids.removeAll { $0 == id } }
        else { ids.append(id) }
    }
}

/// Only store file names and script identifiers. Moving a movie never removes the movie.
final class TakeHistory: ObservableObject {
    struct Entry: Codable, Identifiable {
        let id: String
        let script: UUID?
        var url: URL { Recorder.folder.appendingPathComponent(id) }
    }
    static let shared = TakeHistory()
    private static let key = "localTakeIndex"
    @Published private(set) var entries: [Entry] = [] {
        didSet { UserDefaults.standard.set(try? JSONEncoder().encode(entries), forKey: Self.key) }
    }
    private init() {
        if let data = UserDefaults.standard.data(forKey: Self.key),
           let saved = try? JSONDecoder().decode([Entry].self, from: data) { entries = saved }
    }
    func add(_ url: URL, script: UUID?) {
        entries.insert(Entry(id: url.lastPathComponent, script: script), at: 0)
    }
    func remove(_ urls: [URL]) {
        let names = Set(urls.map(\.lastPathComponent))
        entries.removeAll { names.contains($0.id) }
    }
}

struct TakeHistoryView: View {
    @ObservedObject var library: ScriptLibrary
    @ObservedObject private var history = TakeHistory.shared
    var body: some View {
        List {
            ForEach(library.scripts.filter { script in history.entries.contains { $0.script == script.id } }) { script in
                Section(script.displayTitle) {
                    ForEach(history.entries.filter { $0.script == script.id }) { TakeRow(entry: $0) }
                }
            }
            let other = history.entries.filter { entry in !library.scripts.contains { $0.id == entry.script } }
            if !other.isEmpty {
                Section("Other recordings") { ForEach(other) { TakeRow(entry: $0) } }
            }
        }
        .overlay {
            if history.entries.isEmpty { ContentUnavailableView("New takes appear here", systemImage: "film") }
        }
        .frame(height: 340)
    }
}

private struct TakeRow: View {
    let entry: TakeHistory.Entry
    @ViewState private var detail = "Checking…"
    @ViewState private var available = false
    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(entry.id).lineLimit(1).truncationMode(.middle)
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            Button("Reveal") { NSWorkspace.shared.activateFileViewerSelecting([entry.url]) }
                .disabled(!available)
        }.task(id: entry.id) {
            available = FileManager.default.fileExists(atPath: entry.url.path)
            guard available else { detail = "Moved or missing"; return }
            let duration = try? await AVURLAsset(url: entry.url).load(.duration)
            let seconds = duration?.seconds ?? 0
            let time = seconds.isFinite ? Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond)) : "Unknown"
            let captions = FileManager.default.fileExists(atPath: TakeTranscriber.transcript(for: entry.url).path)
            detail = time + (captions ? " · Subtitles saved" : " · No subtitle file")
        }
    }
}
