import Foundation

public enum MacXtreamError: LocalizedError, Equatable {
    case invalidServer, invalidCredentials, unauthorized, invalidResponse, emptyCatalogue
    case emptyVodCatalogue, emptySeriesCatalogue, emptyEpisodes, programmeLimitExceeded
    public var errorDescription: String? {
        switch self {
        case .invalidServer: "Enter a valid Xtream server address using HTTP or HTTPS."
        case .invalidCredentials: "Enter your Xtream username and password."
        case .unauthorized: "The Xtream server rejected these credentials."
        case .invalidResponse: "The Xtream server returned an unexpected response."
        case .emptyCatalogue: "The Xtream account connected, but no live channels were returned."
        case .emptyVodCatalogue: "The Xtream account connected, but no movies were returned."
        case .emptySeriesCatalogue: "The Xtream account connected, but no series were returned."
        case .emptyEpisodes: "No playable episodes were returned for this series."
        case .programmeLimitExceeded: "The XMLTV guide exceeds the programme safety limit."
        }
    }
}

public struct MacXtreamChannel: Identifiable {
    public let id: String
    public let name: String
    public let group: String
    public let epgChannelID: String?
    public let streamURL: URL
    public let logoURL: URL?
}

public struct MacXtreamService {
    private let server: URL
    private let username: String
    private let password: String
    private let session: URLSession

    public init(serverAddress: String, username: String, password: String, session: URLSession? = nil) throws {
        let trimmed = serverAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              ["http", "https"].contains(url.scheme?.lowercased() ?? ""),
              url.host != nil, components.user == nil, components.password == nil,
              components.query == nil, components.fragment == nil,
              components.port.map({ (1...65535).contains($0) }) ?? true else { throw MacXtreamError.invalidServer }
        let user = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !user.isEmpty, !password.isEmpty,
              Self.isSafeCredential(user), Self.isSafeCredential(password) else { throw MacXtreamError.invalidCredentials }
        self.server = url
        self.username = user
        self.password = password
        if let session { self.session = session }
        else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.urlCache = nil
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            configuration.timeoutIntervalForRequest = 15
            configuration.timeoutIntervalForResource = 120
            self.session = URLSession(configuration: configuration)
        }
    }

    public func loadLiveCatalogue() async throws -> [MacXtreamChannel] {
        let account = try await request(action: nil)
        guard let root = try JSONSerialization.jsonObject(with: account) as? [String: Any],
              let userInfo = root["user_info"] as? [String: Any],
              Self.string(userInfo["auth"]) == "1" else { throw MacXtreamError.unauthorized }
        async let categoryData = request(action: "get_live_categories")
        async let streamData = request(action: "get_live_streams")
        let (categoryPayload, streamPayload) = try await (categoryData, streamData)
        guard let categories = try JSONSerialization.jsonObject(with: categoryPayload) as? [[String: Any]],
              let streams = try JSONSerialization.jsonObject(with: streamPayload) as? [[String: Any]] else { throw MacXtreamError.invalidResponse }
        let categoryNames = Dictionary(
            categories.compactMap { row -> (String, String)? in
                guard let id = Self.string(row["category_id"]), let name = Self.string(row["category_name"]) else { return nil }
                return (id, name)
            }, uniquingKeysWith: { first, _ in first }
        )
        let channels = streams.compactMap { row -> MacXtreamChannel? in
            guard let id = Self.string(row["stream_id"]), let name = Self.string(row["name"]),
                  let url = streamURL(id: id) else { return nil }
            let categoryID = Self.string(row["category_id"])
            return MacXtreamChannel(id: id, name: name, group: categoryID.flatMap { categoryNames[$0] } ?? "",
                epgChannelID: Self.string(row["epg_channel_id"]), streamURL: url,
                logoURL: Self.string(row["stream_icon"]).flatMap(URL.init(string:)))
        }
        guard !channels.isEmpty else { throw MacXtreamError.emptyCatalogue }
        return channels
    }

    public func loadVodCatalogue() async throws -> [MacXtreamMovie] {
        let (categories, streams) = try await catalogue(categoriesAction: "get_vod_categories", itemsAction: "get_vod_streams")
        let movies = streams.compactMap { row -> MacXtreamMovie? in
            guard let id = Self.pathToken(Self.string(row["stream_id"])),
                  let name = Self.string(row["name"]),
                  let url = mediaURL(kind: "movie", id: id, container: Self.string(row["container_extension"])) else { return nil }
            return MacXtreamMovie(
                id: id,
                name: name,
                group: categories[Self.string(row["category_id"]) ?? ""] ?? "",
                streamURL: url,
                logoURL: Self.string(row["stream_icon"]).flatMap(URL.init(string:))
            )
        }
        guard !movies.isEmpty else { throw MacXtreamError.emptyVodCatalogue }
        return movies
    }

    public func loadVodInfo(streamID: String) async throws -> MacXtreamVodInfo {
        guard Self.pathToken(streamID) != nil else { throw MacXtreamError.invalidResponse }
        let data = try await request(action: "get_vod_info", extra: [URLQueryItem(name: "vod_id", value: streamID)])
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw MacXtreamError.invalidResponse
        }
        let info = (root["info"] as? [String: Any]) ?? root
        let movieData = root["movie_data"] as? [String: Any]
        return MacXtreamVodInfo(
            plot: Self.string(info["plot"]) ?? Self.string(info["description"]),
            trailerRaw: Self.string(info["youtube_trailer"])
                ?? Self.string(info["trailer"])
                ?? Self.string(movieData?["youtube_trailer"])
        )
    }

    public func loadSeriesCatalogue() async throws -> [MacXtreamSeriesItem] {
        let (categories, rows) = try await catalogue(categoriesAction: "get_series_categories", itemsAction: "get_series")
        let series = rows.compactMap { row -> MacXtreamSeriesItem? in
            guard let id = Self.pathToken(Self.string(row["series_id"])),
                  let name = Self.string(row["name"]) else { return nil }
            return MacXtreamSeriesItem(id: id, name: name, group: categories[Self.string(row["category_id"]) ?? ""] ?? "")
        }
        guard !series.isEmpty else { throw MacXtreamError.emptySeriesCatalogue }
        return series
    }

    public func loadEpisodes(seriesID: String) async throws -> [MacXtreamEpisode] {
        guard Self.pathToken(seriesID) != nil else { throw MacXtreamError.invalidResponse }
        let data = try await request(action: "get_series_info", extra: [URLQueryItem(name: "series_id", value: seriesID)])
        guard let response = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let rawEpisodes = response["episodes"] else { throw MacXtreamError.invalidResponse }
        let episodesBySeason: [String: Any]
        if let object = rawEpisodes as? [String: Any] {
            episodesBySeason = object
        } else if let array = rawEpisodes as? [Any], array.isEmpty {
            throw MacXtreamError.emptyEpisodes
        } else {
            throw MacXtreamError.invalidResponse
        }
        var result: [MacXtreamEpisode] = []
        for (season, value) in episodesBySeason {
            guard let episodes = value as? [[String: Any]] else { continue }
            for episode in episodes {
                guard let id = Self.pathToken(Self.string(episode["id"])),
                      let url = mediaURL(kind: "series", id: id, container: Self.string(episode["container_extension"])) else { continue }
                result.append(MacXtreamEpisode(
                    id: id,
                    name: Self.string(episode["title"]) ?? "Episode",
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
        guard !result.isEmpty else { throw MacXtreamError.emptyEpisodes }
        return result
    }

    public func loadXMLTV(channelIDs: Set<String>, maximumProgrammes: Int = 250_000) async throws -> [String: [MacEPGProgramme]] {
        guard !channelIDs.isEmpty else { return [:] }
        var components = URLComponents(url: server.appendingPathComponent("xmltv.php"), resolvingAgainstBaseURL: false)
        components?.queryItems = [URLQueryItem(name: "username", value: username), URLQueryItem(name: "password", value: password)]
        guard let url = components?.url else { throw MacXtreamError.invalidServer }
        var request = URLRequest(url: url)
        request.timeoutInterval = 60
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
              response.expectedContentLength < 0 || response.expectedContentLength <= 100 * 1024 * 1024 else { throw MacXtreamError.invalidResponse }
        var data = Data()
        data.reserveCapacity(64 * 1024)
        for try await byte in bytes {
            guard data.count < 100 * 1024 * 1024 else { throw MacXtreamError.invalidResponse }
            data.append(byte)
        }
        return try Self.parseXMLTV(data, channelIDs: channelIDs, maximumProgrammes: maximumProgrammes)
    }

    public static func parseXMLTV(_ data: Data, channelIDs: Set<String>, maximumProgrammes: Int = 250_000) throws -> [String: [MacEPGProgramme]] {
        guard maximumProgrammes > 0 else { throw MacXtreamError.programmeLimitExceeded }
        let parser = XMLParser(data: data)
        let delegate = MacXMLTVParser(channelIDs: channelIDs, maximumProgrammes: maximumProgrammes)
        parser.delegate = delegate
        parser.shouldResolveExternalEntities = false
        guard parser.parse() else {
            if delegate.didExceedLimit { throw MacXtreamError.programmeLimitExceeded }
            throw parser.parserError ?? MacXtreamError.invalidResponse
        }
        return Dictionary(grouping: delegate.programmes, by: \.channelID)
    }

    private func catalogue(categoriesAction: String, itemsAction: String) async throws -> ([String: String], [[String: Any]]) {
        async let categoryData = request(action: categoriesAction)
        async let itemData = request(action: itemsAction)
        let (categoryPayload, itemPayload) = try await (categoryData, itemData)
        guard let categories = try? JSONSerialization.jsonObject(with: categoryPayload) as? [[String: Any]],
              let items = try? JSONSerialization.jsonObject(with: itemPayload) as? [[String: Any]] else { throw MacXtreamError.invalidResponse }
        let names = Dictionary(
            categories.compactMap { row -> (String, String)? in
                guard let id = Self.string(row["category_id"]), let name = Self.string(row["category_name"]) else { return nil }
                return (id, name)
            }, uniquingKeysWith: { first, _ in first }
        )
        return (names, items)
    }

    private func request(action: String?, extra: [URLQueryItem] = []) async throws -> Data {
        var components = URLComponents(url: server.appendingPathComponent("player_api.php"), resolvingAgainstBaseURL: false)
        var query = [URLQueryItem(name: "username", value: username), URLQueryItem(name: "password", value: password)]
        if let action { query.append(URLQueryItem(name: "action", value: action)) }
        query.append(contentsOf: extra)
        components?.queryItems = query
        guard let url = components?.url else { throw MacXtreamError.invalidServer }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw MacXtreamError.invalidResponse }
        return data
    }

    private func streamURL(id: String) -> URL? {
        guard let token = Self.pathToken(id) else { return nil }
        return server.appendingPathComponent("live").appendingPathComponent(username)
            .appendingPathComponent(password).appendingPathComponent(token + ".m3u8")
    }

    private func mediaURL(kind: String, id: String, container: String?) -> URL? {
        let file = id + "." + Self.containerExtension(container)
        return server.appendingPathComponent(kind).appendingPathComponent(username)
            .appendingPathComponent(password).appendingPathComponent(file)
    }

    private static func containerExtension(_ raw: String?) -> String {
        let value = raw?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
        guard !value.isEmpty, value.count <= 8,
              value.unicodeScalars.allSatisfy({ CharacterSet.alphanumerics.contains($0) }) else { return "mp4" }
        return value
    }

    private static func pathToken(_ value: String?) -> String? {
        guard let value, !value.isEmpty, value.count <= 64,
              value.unicodeScalars.allSatisfy({ CharacterSet.alphanumerics.contains($0) || $0 == "_" || $0 == "-" }) else { return nil }
        return value
    }

    private static func isSafeCredential(_ value: String) -> Bool {
        !value.contains("/") && !value.contains("\\") && !value.contains("..") && value.count <= 128
    }

    private static func string(_ value: Any?) -> String? {
        if let value = value as? String {
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? nil : trimmed
        }
        if let value = value as? NSNumber { return value.stringValue }
        return nil
    }
}

public struct MacXtreamMovie: Identifiable, Equatable {
    public let id: String
    public let name: String
    public let group: String
    public let streamURL: URL
    public let logoURL: URL?
}

public struct MacXtreamVodInfo: Equatable {
    public let plot: String?
    public let trailerRaw: String?
}

public struct MacXtreamSeriesItem: Identifiable, Equatable {
    public let id: String
    public let name: String
    public let group: String
}

public struct MacXtreamEpisode: Identifiable, Equatable {
    public let id: String
    public let name: String
    public let season: String
    public let episodeNumber: String
    public let streamURL: URL
}

public struct MacEPGProgramme: Identifiable, Equatable {
    public let channelID: String
    public let start: Date
    public let stop: Date
    public let title: String
    public let summary: String
    public var id: String { "\(channelID):\(Int(start.timeIntervalSince1970))" }
}

private final class MacXMLTVParser: NSObject, XMLParserDelegate {
    private let channelIDs: Set<String>
    private let maximumProgrammes: Int
    private(set) var programmes: [MacEPGProgramme] = []
    private(set) var didExceedLimit = false
    private var channel: String?
    private var start: Date?
    private var stop: Date?
    private var title = ""
    private var summary = ""
    private var activeText: String?
    private var ignoredDepth = 0

    init(channelIDs: Set<String>, maximumProgrammes: Int) {
        self.channelIDs = channelIDs
        self.maximumProgrammes = maximumProgrammes
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes: [String: String] = [:]) {
        if ignoredDepth > 0 { ignoredDepth += 1; return }
        if elementName == "programme" {
            guard let id = attributes["channel"], channelIDs.contains(id), let begins = Self.date(attributes["start"]) else {
                ignoredDepth = 1
                return
            }
            channel = id
            start = begins
            stop = Self.date(attributes["stop"]).flatMap { $0 > begins ? $0 : nil } ?? begins.addingTimeInterval(1800)
            title = ""
            summary = ""
        } else if channel != nil, elementName == "title" || elementName == "desc" {
            activeText = elementName
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if activeText == "title" { title += string }
        else if activeText == "desc" { summary += string }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if ignoredDepth > 0 { ignoredDepth -= 1; return }
        if elementName == "title" || elementName == "desc" { activeText = nil }
        if elementName == "programme" {
            if let channel, let start, let stop, stop > start {
                let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty {
                    if programmes.count >= maximumProgrammes {
                        didExceedLimit = true
                        parser.abortParsing()
                        return
                    }
                    programmes.append(MacEPGProgramme(
                        channelID: channel,
                        start: start,
                        stop: stop,
                        title: name,
                        summary: summary.trimmingCharacters(in: .whitespacesAndNewlines)
                    ))
                }
            }
            channel = nil
            start = nil
            stop = nil
            activeText = nil
        }
    }

    private static func date(_ raw: String?) -> Date? {
        guard let raw else { return nil }
        for format in ["yyyyMMddHHmmss Z", "yyyyMMddHHmm Z", "yyyyMMddHHmmssZ", "yyyyMMddHHmmZ"] {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.isLenient = false
            formatter.dateFormat = format
            if let date = formatter.date(from: raw) { return date }
        }
        return nil
    }
}
