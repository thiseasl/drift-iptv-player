import Foundation

enum PlaylistSizeError: LocalizedError {
    case fileTooLarge

    var errorDescription: String? {
        "The playlist exceeds the 50 MB import limit."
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
