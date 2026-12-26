import Foundation

/// Central URL policy for user-supplied provider endpoints.
/// Provider credentials belong in dedicated fields, never in URL user-info.
enum ProviderURLValidator {
    static func httpURL(_ rawValue: String, allowQuery: Bool = true) -> URL? {
        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty,
              let components = URLComponents(string: value),
              let scheme = components.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              let host = components.host, !host.isEmpty,
              components.user == nil,
              components.password == nil,
              components.fragment == nil,
              (allowQuery || components.query == nil),
              (components.port == nil || (1...65535).contains(components.port!)),
              let url = components.url else {
            return nil
        }
        return url
    }
}

/// Provider URLs can contain usernames, passwords or signed playlist tokens.
/// Keep provider traffic out of persistent URL caches and bound stalled requests.
enum ProviderURLSession {
    static let shared: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 120
        return URLSession(configuration: configuration)
    }()
}

struct XtreamLiveChannel: Identifiable {
    let id: String
    let name: String
    let groupTitle: String?
    let epgChannelId: String?
    let streamURL: URL
    let logoURL: URL?
}

struct XtreamVodMovie: Identifiable {
    let id: String
    let name: String
    let groupTitle: String?
    let streamURL: URL
    let logoURL: URL?
}

struct XtreamVodInfo {
    let plot: String?
    let trailerURL: URL?
}

struct XtreamSeriesItem: Identifiable {
    let id: String
    let name: String
    let groupTitle: String?
    let logoURL: URL?
}

struct XtreamEpisode: Identifiable {
    let id: String
    let name: String
    let season: String
    let episodeNumber: String
    let streamURL: URL
}

enum XtreamServiceError: LocalizedError {
    case invalidServer
    case invalidCredentials
    case unauthorized
    case invalidResponse
    case emptyCatalogue
    case emptyVodCatalogue
    case emptySeriesCatalogue
    case emptyEpisodes

    var errorDescription: String? {
        switch self {
        case .invalidServer: return DriftUILanguage.text("xtreamInvalidServer")
        case .invalidCredentials: return DriftUILanguage.text("xtreamNeedCreds")
        case .unauthorized: return DriftUILanguage.text("xtreamUnauthorized")
        case .invalidResponse: return DriftUILanguage.text("xtreamBadResponse")
        case .emptyCatalogue: return DriftUILanguage.text("xtreamEmptyLive")
        case .emptyVodCatalogue: return DriftUILanguage.text("xtreamEmptyMovies")
        case .emptySeriesCatalogue: return DriftUILanguage.text("xtreamEmptySeries")
        case .emptyEpisodes: return DriftUILanguage.text("xtreamEmptyEpisodes")
        }
    }
}

struct XtreamService {
    let server: URL
    let username: String
    let password: String
    private let session: URLSession

    init(serverAddress: String, username: String, password: String, session: URLSession = ProviderURLSession.shared) throws {
        let trimmed = serverAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = ProviderURLValidator.httpURL(trimmed, allowQuery: false) else {
            throw XtreamServiceError.invalidServer
        }
        let trimmedUsername = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedUsername.isEmpty, !password.isEmpty else {
            throw XtreamServiceError.invalidCredentials
        }
        self.server = url
        self.username = trimmedUsername
        self.password = password
        self.session = session
    }

    func loadLiveCatalogue() async throws -> [XtreamLiveChannel] {
        let accountData = try await request(path: "player_api.php")
        guard let account = try JSONSerialization.jsonObject(with: accountData) as? [String: Any],
              let userInfo = account["user_info"] as? [String: Any],
              Self.string(userInfo["auth"]) == "1" else {
            throw XtreamServiceError.unauthorized
        }

        let categoriesData = try await request(path: "player_api.php", action: "get_live_categories")
        let streamsData = try await request(path: "player_api.php", action: "get_live_streams")
        guard let categories = try JSONSerialization.jsonObject(with: categoriesData) as? [[String: Any]],
              let streams = try JSONSerialization.jsonObject(with: streamsData) as? [[String: Any]] else {
            throw XtreamServiceError.invalidResponse
        }

        let categoryNames = Dictionary(
            categories.compactMap { category -> (String, String)? in
                guard let id = Self.string(category["category_id"]),
                      let name = Self.string(category["category_name"]) else { return nil }
                return (id, name)
            },
            uniquingKeysWith: { first, _ in first }
        )

        let channels = streams.compactMap { stream -> XtreamLiveChannel? in
            guard let id = Self.string(stream["stream_id"]),
                  let name = Self.string(stream["name"]),
                  let url = streamURL(streamID: id) else { return nil }
            let categoryID = Self.string(stream["category_id"])
            return XtreamLiveChannel(
                id: id,
                name: name,
                groupTitle: categoryID.flatMap { categoryNames[$0] },
                epgChannelId: Self.string(stream["epg_channel_id"]),
                streamURL: url,
                logoURL: Self.string(stream["stream_icon"]).flatMap(URL.init(string:))
            )
        }

        guard !channels.isEmpty else { throw XtreamServiceError.emptyCatalogue }
        return channels
    }

    func loadVodCatalogue() async throws -> [XtreamVodMovie] {
        let categoriesData = try await request(path: "player_api.php", action: "get_vod_categories")
        let streamsData = try await request(path: "player_api.php", action: "get_vod_streams")
        guard let categories = try JSONSerialization.jsonObject(with: categoriesData) as? [[String: Any]],
              let streams = try JSONSerialization.jsonObject(with: streamsData) as? [[String: Any]] else {
            throw XtreamServiceError.invalidResponse
        }

        let categoryNames = Dictionary(
            categories.compactMap { category -> (String, String)? in
                guard let id = Self.string(category["category_id"]),
                      let name = Self.string(category["category_name"]) else { return nil }
                return (id, name)
            },
            uniquingKeysWith: { first, _ in first }
        )

        let movies = streams.compactMap { stream -> XtreamVodMovie? in
            guard let id = Self.string(stream["stream_id"]),
                  let name = Self.string(stream["name"]) else { return nil }
            let extensionName = (stream["container_extension"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
            let fileName = id + "." + ((extensionName?.isEmpty == false) ? extensionName! : "mp4")
            guard let url = vodStreamURL(fileName: fileName) else { return nil }
            let categoryID = Self.string(stream["category_id"])
            return XtreamVodMovie(
                id: id,
                name: name,
                groupTitle: categoryID.flatMap { categoryNames[$0] },
                streamURL: url,
                logoURL: Self.string(stream["stream_icon"]).flatMap(URL.init(string:))
            )
        }

        guard !movies.isEmpty else { throw XtreamServiceError.emptyVodCatalogue }
        return movies
    }

    func loadVodInfo(streamID: String) async throws -> XtreamVodInfo {
        let data = try await request(path: "player_api.php", action: "get_vod_info", extra: [
            URLQueryItem(name: "vod_id", value: streamID)
        ])
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw XtreamServiceError.invalidResponse
        }
        let info = (root["info"] as? [String: Any]) ?? root
        let movieData = root["movie_data"] as? [String: Any]
        let trailer = DriftTrailerURL.normalized(Self.string(info["youtube_trailer"]))
            ?? DriftTrailerURL.normalized(Self.string(info["trailer"]))
            ?? DriftTrailerURL.normalized(Self.string(movieData?["youtube_trailer"]))
        return XtreamVodInfo(
            plot: Self.string(info["plot"]) ?? Self.string(info["description"]),
            trailerURL: trailer
        )
    }

    func loadSeriesCatalogue() async throws -> [XtreamSeriesItem] {
        let categoriesData = try await request(path: "player_api.php", action: "get_series_categories")
        let seriesData = try await request(path: "player_api.php", action: "get_series")
        guard let categories = try JSONSerialization.jsonObject(with: categoriesData) as? [[String: Any]],
              let rows = try JSONSerialization.jsonObject(with: seriesData) as? [[String: Any]] else {
            throw XtreamServiceError.invalidResponse
        }
        let categoryNames = Dictionary(
            categories.compactMap { category -> (String, String)? in
                guard let id = Self.string(category["category_id"]),
                      let name = Self.string(category["category_name"]) else { return nil }
                return (id, name)
            },
            uniquingKeysWith: { first, _ in first }
        )
        let result = rows.compactMap { row -> XtreamSeriesItem? in
            guard let id = Self.string(row["series_id"]),
                  let name = Self.string(row["name"]) else { return nil }
            let categoryID = Self.string(row["category_id"])
            return XtreamSeriesItem(
                id: id,
                name: name,
                groupTitle: categoryID.flatMap { categoryNames[$0] },
                logoURL: Self.string(row["cover"]).flatMap(URL.init(string:))
            )
        }
        guard !result.isEmpty else { throw XtreamServiceError.emptySeriesCatalogue }
        return result
    }

    func loadEpisodes(seriesID: String) async throws -> [XtreamEpisode] {
        let data = try await request(path: "player_api.php", action: "get_series_info", extra: [
            URLQueryItem(name: "series_id", value: seriesID)
        ])
        guard let response = try JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawEpisodes = response["episodes"] else {
            throw XtreamServiceError.invalidResponse
        }
        // Xtream providers commonly return a season-keyed object; an empty catalogue
        // may instead be represented as an empty JSON array.
        let episodesBySeason: [String: Any]
        if let object = rawEpisodes as? [String: Any] {
            episodesBySeason = object
        } else if let array = rawEpisodes as? [Any], array.isEmpty {
            throw XtreamServiceError.emptyEpisodes
        } else {
            throw XtreamServiceError.invalidResponse
        }

        var result: [XtreamEpisode] = []
        for (season, value) in episodesBySeason {
            guard let episodes = value as? [[String: Any]] else { continue }
            for episode in episodes {
                guard let id = Self.string(episode["id"]) else { continue }
                let extensionName = (episode["container_extension"] as? String)?
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                let fileName = id + "." + ((extensionName?.isEmpty == false) ? extensionName! : "mp4")
                guard let url = seriesStreamURL(fileName: fileName) else { continue }
                result.append(XtreamEpisode(
                    id: id,
                    name: (episode["title"] as? String) ?? "Episode",
                    season: season,
                    episodeNumber: Self.string(episode["episode_num"]) ?? "",
                    streamURL: url
                ))
            }
        }
        result.sort {
            if $0.season != $1.season { return $0.season.localizedStandardCompare($1.season) == .orderedAscending }
            return $0.episodeNumber.localizedStandardCompare($1.episodeNumber) == .orderedAscending
        }
        guard !result.isEmpty else { throw XtreamServiceError.emptyEpisodes }
        return result
    }

    func loadXmltv(for channelIDs: Set<String>) async throws -> [String: [EPGProgramme]] {
        guard !channelIDs.isEmpty else { return [:] }
        guard var components = URLComponents(
            url: server.appendingPathComponent("xmltv.php"),
            resolvingAgainstBaseURL: false
        ) else {
            throw XtreamServiceError.invalidServer
        }
        components.queryItems = [
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password)
        ]
        guard let url = components.url else { throw XtreamServiceError.invalidServer }
        return try await XMLTVFeedService.load(from: url, channelIDs: channelIDs, session: session)
    }

    private func seriesStreamURL(fileName: String) -> URL? {
        server
            .appendingPathComponent("series")
            .appendingPathComponent(username)
            .appendingPathComponent(password)
            .appendingPathComponent(fileName)
    }

    private func vodStreamURL(fileName: String) -> URL? {
        server
            .appendingPathComponent("movie")
            .appendingPathComponent(username)
            .appendingPathComponent(password)
            .appendingPathComponent(fileName)
    }

    private func request(path: String, action: String? = nil, extra: [URLQueryItem] = []) async throws -> Data {
        guard var components = URLComponents(url: server.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw XtreamServiceError.invalidServer
        }
        var query = [
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password)
        ]
        if let action { query.append(URLQueryItem(name: "action", value: action)) }
        query.append(contentsOf: extra)
        components.queryItems = query
        guard let url = components.url else { throw XtreamServiceError.invalidServer }

        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse,
              (200..<300).contains(http.statusCode) else {
            throw XtreamServiceError.invalidResponse
        }
        return data
    }

    private func streamURL(streamID: String) -> URL? {
        server
            .appendingPathComponent("live")
            .appendingPathComponent(username)
            .appendingPathComponent(password)
            .appendingPathComponent(streamID + ".ts")
    }

    private static func string(_ value: Any?) -> String? {
        if let value = value as? String, !value.isEmpty { return value }
        if let value = value as? NSNumber { return value.stringValue }
        return nil
    }
}
