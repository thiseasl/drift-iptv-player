import AVKit
import Foundation
import SwiftUI
import Security
import CryptoKit

private struct TVPlaylistEntry: Identifiable {
    let id: String
    let name: String
    let category: String
    let epgChannelId: String?
    let streamURL: URL
}

private struct TVProgramme: Sendable {
    let title: String
    let start: Date
    let stop: Date
}

private struct TVProgrammeSchedule: Sendable {
    let now: TVProgramme?
    let next: TVProgramme?
}

@main
struct DRIFTTvOSApp: App {
    var body: some Scene {
        WindowGroup {
            TVHomeView().preferredColorScheme(.dark)
        }
    }
}

struct TVHomeView: View {
    @State private var playlistURL = TVPlaylistStore.load()
    @State private var xmltvURL = TVPlaylistStore.loadGuideURL()
    @State private var searchText = ""
    @State private var entries: [TVPlaylistEntry] = []
    @State private var guideByChannel: [String: TVProgrammeSchedule] = [:]
    @State private var selectedEntry: TVPlaylistEntry?
    @State private var player: AVPlayer?
    @State private var isLoading = false
    @State private var errorMessage: String?
    @State private var favoriteIDs = Set(UserDefaults.standard.stringArray(forKey: "favoriteStreamURLs") ?? [])
    @State private var favoritesOnly = false
    @State private var recentlyWatchedIDs = UserDefaults.standard.stringArray(forKey: "recentlyWatchedStreamIDs") ?? []
    @State private var recentlyWatchedOnly = false
    @State private var playbackTimeObserver: Any?
    @State private var recordedPlaybackKey: String?
    @State private var activePlaybackKey: String?
    @State private var watchProgressSeconds = UserDefaults.standard.dictionary(forKey: "watchProgressSeconds") as? [String: Double] ?? [:]
    @State private var continueWatchingOnly = false
    @State private var selectedCategory = "All"

    private var filteredEntries: [TVPlaylistEntry] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        return entries.filter { entry in
            let matchesSearch = query.isEmpty
                || entry.name.localizedCaseInsensitiveContains(query)
                || entry.category.localizedCaseInsensitiveContains(query)
            let matchesCategory = selectedCategory == "All" || entry.category == selectedCategory
            let key = favoriteKey(for: entry)
            let matchesFavorites = !favoritesOnly || favoriteIDs.contains(key)
            let matchesRecentlyWatched = !recentlyWatchedOnly || recentlyWatchedIDs.contains(key)
            let matchesContinueWatching = !continueWatchingOnly || watchProgressSeconds[key] != nil
            return matchesSearch && matchesCategory && matchesFavorites && matchesRecentlyWatched && matchesContinueWatching
        }
    }

    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("DRIFT")
                            .font(.system(size: 44, weight: .black, design: .rounded))
                            .tracking(3)
                        Text("Your entertainment, organised.")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if !entries.isEmpty {
                        Text("\(entries.count) channels")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                }
                HStack(spacing: 16) {
                    TextField("HTTPS M3U / M3U8 playlist URL", text: $playlistURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                    Button {
                        Task { await loadPlaylist() }
                    } label: {
                        if isLoading { ProgressView() }
                        else { Label("Connect", systemImage: "arrow.down.circle.fill") }
                    }
                    .disabled(isLoading || playlistURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                TextField("XMLTV EPG URL (optional)", text: $xmltvURL)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                if !entries.isEmpty {
                    TextField("Search channels and categories", text: $searchText)
                    HStack(spacing: 18) {
                        Menu("Category: \(selectedCategory)") {
                            Button("All") { selectedCategory = "All" }
                            ForEach(Array(Set(entries.map(\.category).filter { !$0.isEmpty })).sorted(), id: \.self) { category in
                                Button(category) { selectedCategory = category }
                            }
                        }
                        Button(favoritesOnly ? "Favourites: On" : "Favourites: Off") {
                            favoritesOnly.toggle()
                        }
                        Button(recentlyWatchedOnly ? "Recently Watched: On" : "Recently Watched: Off") {
                            recentlyWatchedOnly.toggle()
                            if recentlyWatchedOnly { favoritesOnly = false; continueWatchingOnly = false }
                        }
                        Button(continueWatchingOnly ? "Continue Watching: On" : "Continue Watching: Off") {
                            continueWatchingOnly.toggle()
                            if continueWatchingOnly { favoritesOnly = false; recentlyWatchedOnly = false }
                        }
                        Spacer()
                    }
                    List(filteredEntries) { entry in
                        HStack(spacing: 18) {
                            Button {
                                play(entry)
                            } label: {
                                HStack(spacing: 18) {
                                    Image(systemName: "play.rectangle.fill")
                                        .font(.title2)
                                        .foregroundStyle(.cyan)
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(entry.name).font(.headline)
                                        if !entry.category.isEmpty {
                                            Text(entry.category)
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                        }
                                        if let channelId = entry.epgChannelId,
                                           let schedule = guideByChannel[channelId] {
                                            if let current = schedule.now {
                                                Text("Now: \(current.title)")
                                                    .font(.caption)
                                                    .foregroundStyle(.cyan)
                                            }
                                            if let next = schedule.next {
                                                Text("Next: \(next.title)")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                    }
                                    if selectedEntry?.id == entry.id {
                                        Image(systemName: "speaker.wave.2.fill").foregroundStyle(.cyan)
                                    }
                                }
                                .padding(.vertical, 8)
                            }
                            Spacer()
                            Button {
                                toggleFavorite(entry)
                            } label: {
                                Image(systemName: favoriteIDs.contains(favoriteKey(for: entry)) ? "star.fill" : "star")
                                    .foregroundStyle(.yellow)
                            }
                        }
                    }
                    .listStyle(.plain)
                } else {
                    ContentUnavailableView(
                        "Connect your playlist",
                        systemImage: "play.rectangle.on.rectangle",
                        description: Text("DRIFT is a player only. Add an HTTPS M3U playlist you are authorised to use.")
                    )
                    .frame(maxHeight: .infinity)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red).font(.callout)
                }
            }
            .padding(44)
            .background(Color(red: 0.02, green: 0.03, blue: 0.09))
            .navigationTitle("")
            .navigationBarHidden(true)
            .fullScreenCover(item: $selectedEntry, onDismiss: stopPlayback) { entry in
                VStack(spacing: 18) {
                    HStack {
                        Text(entry.name).font(.headline)
                        Spacer()
                        Button("Close") { selectedEntry = nil }
                    }
                    if let player {
                        VideoPlayer(player: player).background(.black)
                    } else {
                        ContentUnavailableView("Unable to play stream", systemImage: "exclamationmark.triangle")
                    }
                }
                .padding(28)
                .background(.black)
            }
        }
    }

    @MainActor
    private func loadPlaylist() async {
        let value = playlistURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard TVPlaylistStore.isSafeHTTPSURL(value),
              let url = URL(string: value) else {
            errorMessage = "Enter a valid HTTPS playlist URL without embedded credentials or a fragment."
            return
        }
        isLoading = true
        errorMessage = nil
        defer { isLoading = false }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 30
            request.cachePolicy = .reloadIgnoringLocalCacheData
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode) else {
                throw TVPlaylistError.invalidResponse
            }
            if response.expectedContentLength > 25 * 1024 * 1024 {
                throw TVPlaylistError.tooLarge
            }
            var data = Data()
            for try await byte in bytes {
                data.append(byte)
                if data.count > 25 * 1024 * 1024 { throw TVPlaylistError.tooLarge }
            }
            guard let text = String(data: data, encoding: .utf8) else {
                throw TVPlaylistError.invalidEncoding
            }
            let parsed = parseM3U(text)
            guard !parsed.isEmpty else { throw TVPlaylistError.empty }
            entries = parsed
            TVPlaylistStore.save(value)
            guideByChannel = [:]
            let guideValue = xmltvURL.trimmingCharacters(in: .whitespacesAndNewlines)
            if guideValue.isEmpty {
                TVPlaylistStore.saveGuideURL("")
            } else if TVPlaylistStore.isSafeHTTPSURL(guideValue) {
                TVPlaylistStore.saveGuideURL(guideValue)
                await loadGuide(from: guideValue)
            } else {
                errorMessage = "Playlist connected, but the XMLTV guide URL must be a safe HTTPS URL."
            }
            searchText = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadGuide(from value: String) async {
        guard TVPlaylistStore.isSafeHTTPSURL(value), let url = URL(string: value) else {
            errorMessage = "Enter a valid HTTPS XMLTV guide URL."
            return
        }
        do {
            var request = URLRequest(url: url)
            request.timeoutInterval = 30
            request.cachePolicy = .reloadIgnoringLocalCacheData
            let (bytes, response) = try await URLSession.shared.bytes(for: request)
            guard let http = response as? HTTPURLResponse,
                  (200..<300).contains(http.statusCode) else {
                throw TVGuideError.invalidResponse
            }
            if response.expectedContentLength > 25 * 1024 * 1024 {
                throw TVGuideError.tooLarge
            }
            var data = Data()
            for try await byte in bytes {
                data.append(byte)
                if data.count > 25 * 1024 * 1024 { throw TVGuideError.tooLarge }
            }
            let parsed = try await Task.detached(priority: .utility) {
                try TVGuideParser.parse(data: data, now: Date())
            }.value
            guideByChannel = parsed
            if parsed.isEmpty {
                errorMessage = "Playlist connected, but the XMLTV guide contained no usable programmes."
            }
        } catch {
            guideByChannel = [:]
            errorMessage = "Playlist connected, but the TV guide could not be loaded: \(error.localizedDescription)"
        }
    }

    private func parseM3U(_ source: String) -> [TVPlaylistEntry] {
        var result: [TVPlaylistEntry] = []
        var pendingName: String?
        var pendingCategory = ""
        var pendingLine = ""
        for rawLine in source.replacingOccurrences(of: "\r", with: "").components(separatedBy: "\n") {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            if line.lowercased().hasPrefix("#extinf") {
                let parts = line.split(separator: ",", maxSplits: 1, omittingEmptySubsequences: false)
                pendingName = parts.count > 1
                    ? String(parts[1]).trimmingCharacters(in: .whitespacesAndNewlines)
                    : nil
                pendingCategory = Self.attribute("group-title", in: line) ?? ""
                pendingLine = line
            } else if !line.hasPrefix("#"), let name = pendingName,
                      TVPlaylistStore.isSafeHTTPSURL(line), let url = URL(string: line) {
                result.append(TVPlaylistEntry(
                    id: url.absoluteString,
                    name: name.isEmpty ? "Channel \(result.count + 1)" : name,
                    category: pendingCategory,
                    epgChannelId: Self.attribute("tvg-id", in: pendingLine),
                    streamURL: url
                ))
                pendingName = nil
                pendingCategory = ""
                pendingLine = ""
            }
        }
        return result
    }

    private static func attribute(_ name: String, in line: String) -> String? {
        guard let keyRange = line.range(of: name + "=\"") else { return nil }
        let valueStart = keyRange.upperBound
        guard let valueEnd = line[valueStart...].firstIndex(of: "\"") else { return nil }
        return String(line[valueStart..<valueEnd])
    }

    /// Hash stream URLs before persisting favourites: provider URLs may contain
    /// bearer tokens or credentials in their path/query components.
    private func favoriteKey(for entry: TVPlaylistEntry) -> String {
        SHA256.hash(data: Data(entry.streamURL.absoluteString.utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    private func toggleFavorite(_ entry: TVPlaylistEntry) {
        let key = favoriteKey(for: entry)
        if favoriteIDs.contains(key) {
            favoriteIDs.remove(key)
        } else {
            favoriteIDs.insert(key)
        }
        UserDefaults.standard.set(Array(favoriteIDs).sorted(), forKey: "favoriteStreamURLs")
    }

    private func play(_ entry: TVPlaylistEntry) {
        stopPlayback()
        selectedEntry = entry
        let next = AVPlayer(url: entry.streamURL)
        next.automaticallyWaitsToMinimizeStalling = true
        player = next
        let key = favoriteKey(for: entry)
        recordedPlaybackKey = nil
        activePlaybackKey = key
        if let resumeSeconds = watchProgressSeconds[key], resumeSeconds > 30 {
            next.seek(to: CMTime(seconds: resumeSeconds, preferredTimescale: 600))
        }
        let observer = next.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 10, preferredTimescale: 600),
            queue: .main
        ) { time in
            guard time.seconds.isFinite, time.seconds > 0, next.rate > 0 else { return }
            Task { @MainActor in
                if recordedPlaybackKey != key {
                    recordRecentlyWatched(entry)
                    recordedPlaybackKey = key
                }
                guard let duration = next.currentItem?.duration.seconds,
                      duration.isFinite, duration > 0 else { return }
                if duration - time.seconds <= 60 {
                    watchProgressSeconds.removeValue(forKey: key)
                } else {
                    watchProgressSeconds[key] = time.seconds
                }
                UserDefaults.standard.set(watchProgressSeconds, forKey: "watchProgressSeconds")
            }
        }
        playbackTimeObserver = observer
        next.play()
    }

    private func recordRecentlyWatched(_ entry: TVPlaylistEntry) {
        let key = favoriteKey(for: entry)
        recentlyWatchedIDs.removeAll { $0 == key }
        recentlyWatchedIDs.insert(key, at: 0)
        if recentlyWatchedIDs.count > 50 {
            recentlyWatchedIDs = Array(recentlyWatchedIDs.prefix(50))
        }
        UserDefaults.standard.set(recentlyWatchedIDs, forKey: "recentlyWatchedStreamIDs")
    }

    private func stopPlayback() {
        if let key = activePlaybackKey, let player {
            let position = player.currentTime().seconds
            let duration = player.currentItem?.duration.seconds ?? .nan
            if position.isFinite, position > 0, duration.isFinite, duration > 0 {
                if duration - position <= 60 {
                    watchProgressSeconds.removeValue(forKey: key)
                } else {
                    watchProgressSeconds[key] = position
                }
                UserDefaults.standard.set(watchProgressSeconds, forKey: "watchProgressSeconds")
            }
        }
        if let token = playbackTimeObserver, let player {
            player.removeTimeObserver(token)
            playbackTimeObserver = nil
        }
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
        activePlaybackKey = nil
    }
}


/// Stores only the user's playlist URL. Provider credentials are never embedded
/// in this value; Keychain accessibility is restricted to this Apple TV.
private enum TVPlaylistStore {
    private static let service = "com.drift.iptvplayer.tvOS"
    private static let account = "active-playlist-url"

    static func isSafeHTTPSURL(_ value: String) -> Bool {
        guard let components = URLComponents(string: value),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty,
              components.user == nil,
              components.password == nil,
              components.fragment == nil,
              components.url != nil else {
            return false
        }
        return true
    }

    static func loadGuideURL() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "active-xmltv-url",
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8),
              isSafeHTTPSURL(value) else { return "" }
        return value
    }

    static func saveGuideURL(_ value: String) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "active-xmltv-url"
        ]
        SecItemDelete(query as CFDictionary)
        guard !value.isEmpty, isSafeHTTPSURL(value), let data = value.data(using: .utf8) else { return }
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }

    static func load() -> String {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let value = String(data: data, encoding: .utf8),
              isSafeHTTPSURL(value) else {
            return ""
        }
        return value
    }

    static func save(_ value: String) {
        guard isSafeHTTPSURL(value), let data = value.data(using: .utf8) else { return }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
    }
}

private final class TVGuideParser: NSObject, XMLParserDelegate {
    private var programmes: [String: [TVProgramme]] = [:]
    private var activeChannel: String?
    private var activeStart: Date?
    private var activeStop: Date?
    private var activeTitle = ""
    private var readingTitle = false

    static func parse(data: Data, now: Date) throws -> [String: TVProgrammeSchedule] {
        let delegate = TVGuideParser()
        let parser = XMLParser(data: data)
        parser.delegate = delegate
        parser.shouldResolveExternalEntities = false
        guard parser.parse() else { throw TVGuideError.invalidXML }
        return delegate.schedules(at: now)
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        if elementName == "programme" {
            activeChannel = attributeDict["channel"]?.trimmingCharacters(in: .whitespacesAndNewlines)
            activeStart = attributeDict["start"].flatMap(Self.parseDate)
            activeStop = attributeDict["stop"].flatMap(Self.parseDate)
            activeTitle = ""
        } else if elementName == "title", activeChannel != nil {
            readingTitle = true
            activeTitle = ""
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        if readingTitle { activeTitle += string }
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if readingTitle, let value = String(data: CDATABlock, encoding: .utf8) {
            activeTitle += value
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        if elementName == "title" {
            readingTitle = false
        } else if elementName == "programme" {
            if let channel = activeChannel, !channel.isEmpty,
               let start = activeStart, let stop = activeStop, stop > start {
                let title = activeTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                if !title.isEmpty {
                    programmes[channel, default: []].append(
                        TVProgramme(title: title, start: start, stop: stop)
                    )
                }
            }
            activeChannel = nil
            activeStart = nil
            activeStop = nil
            activeTitle = ""
            readingTitle = false
        }
    }

    private func schedules(at now: Date) -> [String: TVProgrammeSchedule] {
        programmes.mapValues { items in
            let sorted = items.sorted { $0.start < $1.start }
            let currentIndex = sorted.firstIndex { $0.start <= now && now < $0.stop }
            let current = currentIndex.map { sorted[$0] }
            let next: TVProgramme?
            if let current {
                next = sorted.first { $0.start >= current.stop }
            } else {
                next = sorted.first { $0.start > now }
            }
            return TVProgrammeSchedule(now: current, next: next)
        }
    }

    private static func parseDate(_ value: String) -> Date? {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        for format in ["yyyyMMddHHmmss Z", "yyyyMMddHHmm Z", "yyyyMMddHHmmss", "yyyyMMddHHmm"] {
            formatter.dateFormat = format
            if let date = formatter.date(from: value.trimmingCharacters(in: .whitespacesAndNewlines)) {
                return date
            }
        }
        return nil
    }
}

private enum TVGuideError: LocalizedError {
    case invalidResponse
    case tooLarge
    case invalidXML

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "The guide server returned an unsuccessful response."
        case .tooLarge: return "The XMLTV guide exceeds the 25 MB import limit."
        case .invalidXML: return "The XMLTV guide is malformed or could not be parsed."
        }
    }
}

private enum TVPlaylistError: LocalizedError {
    case invalidResponse
    case tooLarge
    case invalidEncoding
    case empty

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return "The playlist server returned an unsuccessful response."
        case .tooLarge: return "The playlist exceeds the 25 MB import limit."
        case .invalidEncoding: return "The playlist is not valid UTF-8."
        case .empty: return "No HTTPS playable entries were found in this playlist."
        }
    }
}
