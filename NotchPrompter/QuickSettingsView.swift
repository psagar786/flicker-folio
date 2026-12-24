import SwiftUI
import NotchPrompterKit

struct PromptScaleSlider: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    let detail: String
    var percentage: Int { Int((value / range.upperBound * 100).rounded()) }

    var body: some View {
        LabeledContent(title) {
            HStack(spacing: 8) {
                Slider(value: $value, in: range, step: 1)
                    .accessibilityLabel(title)
                    .accessibilityValue("\(percentage) percent, \(detail)")
                VStack(alignment: .trailing, spacing: 1) {
                    Text("\(percentage)%").monospacedDigit()
                    Text(title == "Panel width" ? "\(Int(value))% of screen" : "\(Int(value)) pt")
                        .font(.caption).foregroundStyle(.secondary)
                }.fixedSize()
            }
        }
        .help(detail)
    }
}

struct QuickSettingsView: View {
    @ObservedObject var settings: AppSettings
    let openAll: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 13) {
            Picker("Pacing", selection: $settings.readingMode) {
                ForEach(ReadingMode.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            if settings.readingMode == .followWords {
                Text("Follow My Words uses your speaking pace.")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                PacingSpeedSlider(settings: settings)
            }
            PromptScaleSlider(title: "Text size", value: $settings.fontSize, range: AppSettings.fontSizeRange,
                              detail: "\(Int(settings.fontSize)) pt. Maximum 35 pt.")
            PromptScaleSlider(title: "Panel width", value: $settings.width, range: AppSettings.widthRange,
                              detail: "\(Int(settings.width))% of the display. Maximum 55%.")
            Toggle("Camera focus", isOn: $settings.cameraFocus)
            if settings.cameraFocus {
                LabeledContent("Dim upcoming lines") { Slider(value: $settings.dimming, in: 0...0.8) }
            }
            Toggle("3–2–1 countdown", isOn: $settings.countdown)
            if settings.countdown { Toggle("Countdown sound", isOn: $settings.countdownSound) }
            Divider()
            Button("More Settings…", action: openAll)
        }
        .padding(18)
        .frame(width: 360)
    }
}

struct ScriptSwitcherView: View {
    @ObservedObject var library: ScriptLibrary
    let speed: Double
    let start: (Script, Bool) -> Void
    @ObservedObject private var queue = PracticeQueue.shared
    @ViewState private var search = ""
    @ViewState private var selection: UUID?
    @FocusState private var searchFocused: Bool

    private var matches: [Script] { library.scripts.filter { $0.matchesSearch(search) } }
    private var selected: Script? { matches.first { $0.id == selection } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Search scripts and notes", text: $search)
                .textFieldStyle(.roundedBorder)
                .focused($searchFocused)
            List(selection: $selection) {
                ForEach(matches) { script in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            if let place = queue.ids.firstIndex(of: script.id) {
                                Text("#\(place + 1)").foregroundStyle(.secondary)
                            }
                            if script.id == library.activeID {
                                Image(systemName: "checkmark.circle.fill").accessibilityLabel("In prompter")
                            }
                            Text(script.displayTitle).lineLimit(1)
                            Spacer()
                            Text(script.readingTime(at: speed)).font(.caption)
                        }
                        Text([script.folder, script.spokenPreview].compactMap { $0 }.joined(separator: " · "))
                            .font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .tag(script.id)
                }
            }
            .listStyle(.inset)
            .overlay {
                if matches.isEmpty { Text("No matching scripts").foregroundStyle(.secondary) }
            }
            HStack {
                Button(selected.map { queue.ids.contains($0.id) } == true ? "Remove from queue" : "Queue") {
                    if let selected { queue.toggle(selected.id) }
                }.disabled((selected?.wordCount ?? 0) == 0)
                Spacer()
                Button("Resume") {
                    if let selected { start(selected, true) }
                }.disabled((selected?.wordCount ?? 0) == 0)
                Button("Start Selected Script") {
                    if let selected { start(selected, false) }
                }
                .keyboardShortcut(.defaultAction)
                .disabled((selected?.wordCount ?? 0) == 0)
            }
        }
        .padding(16)
        .frame(width: 420, height: 330)
        .onAppear { selection = library.activeID; searchFocused = true }
        .onChange(of: search) { _, _ in
            if !matches.contains(where: { $0.id == selection }) { selection = matches.first?.id }
        }
    }
}

struct DurationSlider: View {
    @ObservedObject var settings: AppSettings
    let words: Int

    var body: some View {
        let scale = Double(words) * 60
        let limits = AppSettings.speedRange
        let seconds = Binding<Double>(
            get: { scale / settings.speed },
            set: { settings.speed = min(limits.upperBound, max(limits.lowerBound, (scale / $0).rounded())) }
        )
        VStack(alignment: .leading) {
            Text("Target time · \(Duration.seconds(seconds.wrappedValue).formatted(.time(pattern: .minuteSecond)))")
                .monospacedDigit()
            Slider(value: seconds, in: (scale / limits.upperBound)...(scale / limits.lowerBound))
                .accessibilityLabel("Target duration in seconds")
            Text("Approximate, excluding countdown and pauses.").font(.caption).foregroundStyle(.secondary)
        }
    }
}
