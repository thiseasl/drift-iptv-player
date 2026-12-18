import Foundation

enum MacXtreamError: LocalizedError {
    case invalidServer, invalidCredentials, unauthorized, invalidResponse, emptyCatalogue
    var errorDescription: String? {
        switch self {
        case .invalidServer: "Enter a valid Xtream server address using HTTP or HTTPS."
        case .invalidCredentials: "Enter your Xtream username and password."
        case .unauthorized: "The Xtream server rejected these credentials."
        case .invalidResponse: "The Xtream server returned an unexpected response."
        case .emptyCatalogue: "The Xtream account connected, but no live channels were returned."
        }
    }
}

public struct MacXtreamChannel: Identifiable {
    public let id: String
    public let name: String
    public let group: String
    public let epgChannelID: String?
    public let streamURL: URL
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
              components.query == nil, components.fragment == nil else { throw MacXtreamError.invalidServer }
        let user = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !user.isEmpty, !password.isEmpty else { throw MacXtreamError.invalidCredentials }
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
                epgChannelID: Self.string(row["epg_channel_id"]), streamURL: url)
        }
        guard !channels.isEmpty else { throw MacXtreamError.emptyCatalogue }
        return channels
    }

    public func loadXMLTV(channelIDs: Set<String>) async throws -> [String: [MacEPGProgramme]] {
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
        let parser = XMLParser(data: data)
        let delegate = MacXMLTVParser(channelIDs: channelIDs)
        parser.delegate = delegate
        parser.shouldResolveExternalEntities = false
        guard parser.parse() else { throw parser.parserError ?? MacXtreamError.invalidResponse }
        return Dictionary(grouping: delegate.programmes, by: \.channelID)
    }

    private func request(action: String?) async throws -> Data {
        var components = URLComponents(url: server.appendingPathComponent("player_api.php"), resolvingAgainstBaseURL: false)
        var query = [URLQueryItem(name: "username", value: username), URLQueryItem(name: "password", value: password)]
        if let action { query.append(URLQueryItem(name: "action", value: action)) }
        components?.queryItems = query
        guard let url = components?.url else { throw MacXtreamError.invalidServer }
        let (data, response) = try await session.data(from: url)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else { throw MacXtreamError.invalidResponse }
        return data
    }

    private func streamURL(id: String) -> URL? {
        server.appendingPathComponent("live").appendingPathComponent(username)
            .appendingPathComponent(password).appendingPathComponent(id + ".m3u8")
    }

    private static func string(_ value: Any?) -> String? {
        if let value = value as? String { return value }
        if let value = value as? NSNumber { return value.stringValue }
        return nil
    }
}

public struct MacEPGProgramme: Identifiable {
    public let channelID: String
    public let start: Date
    public let stop: Date
    public let title: String
    public var id: String { "\(channelID):\(Int(start.timeIntervalSince1970))" }
}

private final class MacXMLTVParser: NSObject, XMLParserDelegate {
    private let channelIDs: Set<String>
    private(set) var programmes: [MacEPGProgramme] = []
    private var channel: String?
    private var start: Date?
    private var stop: Date?
    private var title = ""
    private var readingTitle = false
    private var ignoredDepth = 0

    init(channelIDs: Set<String>) { self.channelIDs = channelIDs }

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
        } else if elementName == "title", channel != nil { readingTitle = true }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { if readingTitle { title += string } }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if ignoredDepth > 0 { ignoredDepth -= 1; return }
        if elementName == "title" { readingTitle = false }
        if elementName == "programme" {
            if let channel, let start, let stop, stop > start {
                let name = title.trimmingCharacters(in: .whitespacesAndNewlines)
                if !name.isEmpty { programmes.append(MacEPGProgramme(channelID: channel, start: start, stop: stop, title: name)) }
            }
            channel = nil
            start = nil
            stop = nil
            readingTitle = false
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
