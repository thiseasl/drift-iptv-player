import Foundation

/// Streams remote M3U responses to disk while enforcing the size ceiling during transfer.
/// Unlike URLSession.download(for:), this prevents an oversized response from consuming
/// unbounded temporary-disk space before its final size can be inspected.
enum BoundedPlaylistDownloader {
    static func download(
        from url: URL,
        maximumBytes: Int = PlaylistLoadLimits.maximumFileSizeBytes,
        session: URLSession = ProviderURLSession.shared,
        onProgress: (@Sendable (Int, Int64) -> Void)? = nil
    ) async throws -> (fileURL: URL, response: URLResponse) {
        let request = URLRequest(url: url)
        let (bytes, response) = try await session.bytes(for: request)

        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        if response.expectedContentLength > Int64(maximumBytes) {
            throw PlaylistSizeError.fileTooLarge
        }

        let fileURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("drift-playlist-\(UUID().uuidString).tmp")
        guard FileManager.default.createFile(atPath: fileURL.path, contents: nil) else {
            throw CocoaError(.fileWriteUnknown)
        }

        let handle: FileHandle
        do {
            handle = try FileHandle(forWritingTo: fileURL)
        } catch {
            try? FileManager.default.removeItem(at: fileURL)
            throw error
        }
        var keepFile = false
        defer {
            try? handle.close()
            if !keepFile { try? FileManager.default.removeItem(at: fileURL) }
        }

        var buffer = Data()
        buffer.reserveCapacity(64 * 1024)
        var totalBytes = 0

        for try await byte in bytes {
            try Task.checkCancellation()
            guard totalBytes < maximumBytes else {
                throw PlaylistSizeError.fileTooLarge
            }
            totalBytes += 1
            buffer.append(byte)
            if buffer.count == 64 * 1024 {
                try handle.write(contentsOf: buffer)
                buffer.removeAll(keepingCapacity: true)
                onProgress?(totalBytes, response.expectedContentLength)
            }
        }
        onProgress?(totalBytes, response.expectedContentLength)

        if !buffer.isEmpty {
            try handle.write(contentsOf: buffer)
        }
        try handle.close()
        keepFile = true
        return (fileURL, response)
    }
}
