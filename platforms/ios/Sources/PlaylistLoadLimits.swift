import Foundation

enum PlaylistSizeError: LocalizedError {
    case fileTooLarge

    var errorDescription: String? {
        DriftUILanguage.text("playlistLimit50")
    }
}

enum PlaylistLoadLimits {
    static let maximumFileSizeBytes = 50 * 1024 * 1024

    static func validateSize(_ byteCount: Int) throws {
        guard byteCount >= 0, byteCount <= maximumFileSizeBytes else {
            throw PlaylistSizeError.fileTooLarge
        }
    }
}
