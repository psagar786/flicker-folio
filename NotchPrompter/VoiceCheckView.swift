import SwiftUI
import NotchPrompterKit

private final class VoiceCheck: ObservableObject {
    static let paragraph = """
    Hello, my name is Sagar. I’m speaking from Surat, Gujarat.

    Today I’ll share a short product update. We simplified our booking flow after watching customers struggle with the first screen. Instead of asking for every detail up front, we now ask one question at a time. Next week we will compare how many people finish their first booking and how many come back to make a second one.
    """
    @Published var status = "Ready to listen"
    @Published var transcript = ""
    @Published var matched = 0
    @Published var active = false
    @Published var elapsed = 0
    @Published var suggested: Int?
    private var clock: Timer?
    private var started: TimeInterval?
    private let voice = VoiceListener()
    private var matcher = VoiceMatcher()
    var total: Int { matcher.words.count }

    init() {
        matcher.setText(Self.paragraph)
        voice.onWords = { [weak self] task, words in
            guard let self else { return }
            transcript = words.joined(separator: " ")
            matcher.follow(words, task: task)
            matched = matcher.cursor
            if matched == total { stop() }
        }
        voice.onStatus = { [weak self] in self?.status = $0 }
        voice.onStopped = { [weak self] in self?.stop(keepStatus: true) }
        voice.onPermissionProblem = { [weak self] message, _ in self?.status = message }
        voice.onNeedsDictation = { [weak self] in
            self?.status = "Turn on Dictation in System Settings → Keyboard and retry."
        }
    }

    func start(locale: String, inputDeviceUID: String) {
        suggested = nil
        started = nil
        elapsed = 0
        transcript = ""
        matched = 0
        matcher = VoiceMatcher()
        matcher.setText(Self.paragraph)
        matcher.numberLocale = locale
        voice.inputDeviceUID = inputDeviceUID
        voice.hints = ["Sagar", "Surat", "Gujarat"]
        status = "Starting on-device recognition…"
        active = true
        clock = Timer.scheduledTimer(withTimeInterval: 0.2, repeats: true) { [weak self] timer in
            guard let self, active else { timer.invalidate(); return }
            guard voice.running else { return }
            if started == nil { started = ProcessInfo.processInfo.systemUptime }
            elapsed = Int(ProcessInfo.processInfo.systemUptime - (started ?? 0))
            if elapsed >= 30 { stop() }
        }
        voice.start(locale: locale)
    }

    func stop(keepStatus: Bool = false) {
        clock?.invalidate()
        if let started, !keepStatus {
            let interval = ProcessInfo.processInfo.systemUptime - started
            if interval >= 5 && matched >= 5 {
                suggested = min(300, max(60, Int((Double(matched) * 60 / interval).rounded())))
            }
        }
        started = nil
        voice.stop()
        active = false
        if !keepStatus { status = "Stopped" }
    }
}

struct VoiceCheckView: View {
    let locale: String
    let inputDeviceUID: String
    let prepare: () -> Bool
    @StateObject private var check = VoiceCheck()
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Test My Voice").font(.title2.bold())
            Text("Read for up to 30 seconds. Estimated pace uses matched script progress.")
                .foregroundStyle(.secondary)
            Text(VoiceCheck.paragraph).textSelection(.enabled)
            Divider()
            LabeledContent("Recognition", value: check.status)
            LabeledContent("Script progress", value: "\(check.matched) of \(check.total) words")
            Text("\(check.elapsed) / 30 seconds").monospacedDigit()
            if let wpm = check.suggested {
                Button("Apply \(wpm) WPM to timed modes") {
                    AppSettings.shared.speed = Double(wpm)
                    dismiss()
                }
            }
            ScrollView {
                Text(check.transcript.isEmpty ? "Recognized words appear here." : check.transcript)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(height: 60)
            HStack {
                Button(check.active ? "Stop Listening" : "Start Listening") {
                    if check.active { check.stop() }
                    else if prepare() { check.start(locale: locale, inputDeviceUID: inputDeviceUID) }
                    else { check.status = "Stop recording before starting the voice check." }
                }
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.cancelAction)
            }
        }
        .padding(22).frame(width: 470)
        .onDisappear { check.stop() }
    }
}
