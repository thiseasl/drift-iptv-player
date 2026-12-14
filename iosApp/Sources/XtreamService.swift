import Foundation

struct XtreamLiveChannel: Identifiable {
    let id: String
    let name: String
    let groupTitle: String?
    let streamURL: URL
}

enum XtreamServiceError: LocalizedError {
    case invalidServer
    case unauthorized
    case invalidResponse
    case emptyCatalogue

    var errorDescription: String? {
        switch self {
        case .invalidServer: return "Enter a valid Xtream server address using HTTP or HTTPS."
        case .unauthorized: return "The Xtream server rejected these credentials."
        case .invalidResponse: return "The Xtream server returned an unexpected response."
        case .emptyCatalogue: return "The Xtream account connected, but no live channels were returned."
        }
    }
}

struct XtreamService {
    let server: URL
    let username: String
    let password: String
    private let session: URLSession

    init(serverAddress: String, username: String, password: String, session: URLSession = .shared) throws {
        let trimmed = serverAddress.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              url.host != nil else {
            throw XtreamServiceError.invalidServer
        }
        self.server = url
        self.username = username
        self.password = password
        self.session = session
    }

    func loadLiveCatalogue() async throws -> [XtreamLiveChannel] {
        let accountData = try await request(path: "player_api.php")
        guard let account = try JSONSerialization.jsonObject(with: accountData) as? [String: Any],
              let userInfo = account["user_info"] as? [String: Any],
              let auth = userInfo["auth"] as? Int,
              auth == 1 else {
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
                streamURL: url
            )
        }

        guard !channels.isEmpty else { throw XtreamServiceError.emptyCatalogue }
        return channels
    }

    private func request(path: String, action: String? = nil) async throws -> Data {
        guard var components = URLComponents(url: server.appendingPathComponent(path), resolvingAgainstBaseURL: false) else {
            throw XtreamServiceError.invalidServer
        }
        var query = [
            URLQueryItem(name: "username", value: username),
            URLQueryItem(name: "password", value: password)
        ]
        if let action { query.append(URLQueryItem(name: "action", value: action)) }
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
