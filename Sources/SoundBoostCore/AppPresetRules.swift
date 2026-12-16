/// Picks the EQ preset for whatever is playing: the frontmost playing app's rule wins,
/// otherwise the first playing app with a rule (by bundle ID, so the choice is stable).
public enum AppPresetRules {
    public static func preset(playing: [String], frontmost: String?, rules: [String: String], available: Set<String>) -> String? {
        let candidates = playing.filter { rules[$0].map(available.contains) ?? false }.sorted()
        let chosen = frontmost.flatMap { candidates.contains($0) ? $0 : nil } ?? candidates.first
        return chosen.flatMap { rules[$0] }
    }
}
