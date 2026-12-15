import Foundation

enum XMLTVFeedService {
    enum FeedError: LocalizedError {
        case invalidResponse
        case parseFailed
        case fileTooLarge

        var errorDescription: String? {
            switch self {
            case .invalidResponse:
                return "The XMLTV server returned an unsuccessful response."
            case .parseFailed:
                return "The XMLTV feed could not be parsed. Check that the URL points to an XML feed."
            case .fileTooLarge:
                return "The XMLTV feed exceeds the 50 MB download limit."
            }
        }
    }

    /// Downloads a potentially large XMLTV document to a temporary file and parses only
    /// programmes belonging to the supplied channel IDs. The source feed is not retained.
    static func load(
        from url: URL,
        channelIDs: Set<String>,
        session: URLSession = ProviderURLSession.shared
    ) async throws -> [String: [EPGProgramme]] {
        guard !channelIDs.isEmpty else { return [:] }

        let fileURL: URL
        let response: URLResponse
        do {
            // XMLTV feeds can be large, but must not be allowed to fill temporary storage.
            // Reuse the same streaming byte ceiling as remote playlist imports.
            (fileURL, response) = try await BoundedPlaylistDownloader.download(
                from: url,
                maximumBytes: PlaylistLoadLimits.maximumFileSizeBytes,
                session: session
            )
        } catch is PlaylistSizeError {
            throw FeedError.fileTooLarge
        } catch let error as URLError where error.code == .badServerResponse {
            throw FeedError.invalidResponse
        }
        defer { try? FileManager.default.removeItem(at: fileURL) }

        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            throw FeedError.invalidResponse
        }

        guard let parser = XMLParser(contentsOf: fileURL) else {
            throw FeedError.parseFailed
        }
        let delegate = XMLTVParserDelegate(channelIDs: channelIDs)
        parser.delegate = delegate
        parser.shouldResolveExternalEntities = false
        guard parser.parse() else {
            throw parser.parserError ?? FeedError.parseFailed
        }

        return Dictionary(grouping: delegate.programmes, by: \.channelID)
    }
}
