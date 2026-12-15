import Foundation

enum PlaylistLoadLimits {
    static let maximumFileSizeBytes = 50 * 1024 * 1024

    static func validateSize(_ byteCount: Int) throws {
        guard byteCount >= 0, byteCount <= maximumFileSizeBytes else {
            throw PlaylistLoadError.fileTooLarge
        }
    }
}
