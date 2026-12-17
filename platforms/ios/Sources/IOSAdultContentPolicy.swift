import Foundation

/// Shared iOS Kids Mode classification for provider titles and categories.
enum IOSAdultContentPolicy {
    private static let labels = ["adult", "xxx", "porn", "pornography", "erotic", "18+", "18plus"]

    static func isAdultContent(title: String?, category: String?) -> Bool {
        [title, category].compactMap { $0 }.contains { value in
            let normalized = value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            let tokens = normalized.split { !$0.isLetter && !$0.isNumber }.map(String.init)
            return labels.contains { label in
                normalized.contains(label) || tokens.contains(label)
            }
        }
    }
}
