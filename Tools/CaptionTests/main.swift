import Foundation
for token in ["personalization", "hello", String(repeating: "X", count: 45)] {
    let words = (0..<15).map { TimedWord(text: token, start: Double($0) / 3, duration: 0.3) }
    let cues = Subtitles.cues(words)
    let lines = cues.flatMap { $0.text.split(separator: "\n") }
    precondition(lines.allSatisfy { $0.count <= 42 || String($0) == token })
    precondition(cues.allSatisfy { $0.text.split(separator: "\n").count <= 2 })
    precondition(lines.flatMap { $0.split(separator: " ").map(String.init) } == words.map(\.text))
    for (a, b) in zip(cues, cues.dropFirst()) { precondition(a.end <= b.start) }
}
print("Caption wrapping, content and timing passed")
