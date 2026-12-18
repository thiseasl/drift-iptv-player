import AVKit
import DRIFTmacOSCore
import SwiftUI
import UniformTypeIdentifiers

private struct MacChannel: Identifiable {
    let id: String
    let name: String
    let group: String
    let url: URL
}

struct MacContentView: View {
    @State private var playlistAddress = ""
    @State private var channels: [MacChannel] = []
    @State private var selectedChannelID: String?
    @State private var searchText = ""
    @State private var errorMessage: String?
    @State private var isLoading = false
    @State private var player = AVPlayer()
    @State private var showImporter = false
    @State private var showPremiumActivation = false
    @State private var activeProfileID = "default"
    @State private var favouritesOnly = false
    @State private var continueOnly = false
    @State private var progressTimer: Timer?
    @State private var libraryRevision = 0
    private let library = MacLibraryStore()

    private var filteredChannels: [MacChannel] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let favourites = library.favouriteIDs(profileID: activeProfileID)
        let progress = library.watchProgress(profileID: activeProfileID)
        return channels.filter {
            let matchesSearch = query.isEmpty
                || $0.name.localizedCaseInsensitiveContains(query)
                || $0.group.localizedCaseInsensitiveContains(query)
            let matchesFavourite = !favouritesOnly || favourites.contains($0.id)
            let matchesContinue = !continueOnly
                || progress[$0.id]?.isResumeCandidate == true
            return matchesSearch && matchesFavourite && matchesContinue
        }
    }

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 12) {
                HStack {
                    TextField("M3U playlist URL", text: $playlistAddress)
                        .textFieldStyle(.roundedBorder)
                    Button("Load") { Task { await loadRemotePlaylist() } }
                        .disabled(isLoading || playlistAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
                Button("Import M3U File…") { showImporter = true }
                    .frame(maxWidth: .infinity, alignment: .leading)
                TextField("Search channels", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                HStack(spacing: 8) {
                    Button(favouritesOnly ? "Favourites: On" : "Favourites: Off") {
                        favouritesOnly.toggle()
                        if favouritesOnly { continueOnly = false }
                    }
                    Button(continueOnly ? "Continue: On" : "Continue: Off") {
                        continueOnly.toggle()
                        if continueOnly { favouritesOnly = false }
                    }
                }
                .buttonStyle(.bordered)
                if isLoading { ProgressView().controlSize(.small) }
                List(filteredChannels, selection: $selectedChannelID) { channel in
                    HStack {
                        VStack(alignment: .leading, spacing: 3) {
                            Text(channel.name).lineLimit(1)
                            if !channel.group.isEmpty {
                                Text(channel.group).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                        Spacer()
                        Button {
                            let key = library.favouriteIDs(profileID: activeProfileID)
                            library.setFavourite(!key.contains(channel.id), id: channel.id, profileID: activeProfileID)
                            libraryRevision &+= 1
                        } label: {
                            Image(systemName: library.favouriteIDs(profileID: activeProfileID).contains(channel.id)
                                ? "star.fill" : "star")
                        }
                        .buttonStyle(.borderless)
                    }
                    .tag(channel.id)
                    .contentShape(Rectangle())
                    .onTapGesture { play(channel) }
                }
                .listStyle(.sidebar)
                Text("\(channels.count) entries")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding()
            .navigationTitle("DRIFT")
            .frame(minWidth: 280)
        } detail: {
            VStack(spacing: 0) {
                VideoPlayer(player: player)
                    .background(.black)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                HStack {
                    Text(channels.first(where: { $0.id == selectedChannelID })?.name ?? "Choose a channel")
                        .font(.headline)
                    Spacer()
                    Button { player.seek(to: CMTime(seconds: max(0, player.currentTime().seconds - 15), preferredTimescale: 600)) } label: {
                        Image(systemName: "gobackward.15")
                    }
                    Button { player.rate == 0 ? player.play() : player.pause() } label: {
                        Image(systemName: player.rate == 0 ? "play.fill" : "pause.fill")
                    }
                    Button { player.seek(to: CMTime(seconds: player.currentTime().seconds + 15, preferredTimescale: 600)) } label: {
                        Image(systemName: "goforward.15")
                    }
                }
                .buttonStyle(.bordered)
                .padding()
            }
            .navigationTitle("Player")
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.plainText, UTType(filenameExtension: "m3u") ?? .plainText, .data]) { result in
            do {
                let url = try result.get()
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                try installPlaylist(String(decoding: data, as: UTF8.self))
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        .alert("Unable to load playlist", isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button("OK", role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? "Unknown error")
        }
        .onDisappear {
            saveProgress()
            progressTimer?.invalidate()
            progressTimer = nil
            player.pause()
        }
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button("Premium") { showPremiumActivation = true }
            }
        }
        .sheet(isPresented: $showPremiumActivation) {
            ApplePremiumActivationView(platform: "macos")
        }
    }

    @MainActor
    private func loadRemotePlaylist() async {
        isLoading = true
        defer { isLoading = false }
        do {
            guard let url = URL(string: playlistAddress.trimmingCharacters(in: .whitespacesAndNewlines)),
                  ["http", "https"].contains(url.scheme?.lowercased() ?? "") else {
                throw PlaylistError.invalidURL
            }
            var request = URLRequest(url: url)
            request.timeoutInterval = 30
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                throw PlaylistError.badResponse
            }
            guard data.count <= 25 * 1024 * 1024 else { throw PlaylistError.tooLarge }
            try installPlaylist(String(decoding: data, as: UTF8.self))
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func installPlaylist(_ text: String) throws {
        let lines = text.replacingOccurrences(of: "\r", with: "").components(separatedBy: "\n")
        guard lines.first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })?
            .trimmingCharacters(in: .whitespaces).hasPrefix("#EXTM3U") == true else {
            throw PlaylistError.invalidPlaylist
        }
        var parsed: [MacChannel] = []
        var pendingName: String?
        var pendingGroup = ""
        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            if line.hasPrefix("#EXTINF:") {
                let comma = line.firstIndex(of: ",")
                pendingName = comma.map { String(line[line.index(after: $0)...]).trimmingCharacters(in: .whitespaces) } ?? "Channel \(parsed.count + 1)"
                if let range = line.range(of: #"group-title="([^"]*)""#, options: .regularExpression) {
                    let attribute = String(line[range])
                    pendingGroup = attribute.split(separator: "\"").dropFirst().first.map(String.init) ?? ""
                } else {
                    pendingGroup = ""
                }
            } else if !line.hasPrefix("#"), let name = pendingName, let url = URL(string: line) {
                parsed.append(MacChannel(id: "\(parsed.count)-\(line)", name: name, group: pendingGroup, url: url))
                pendingName = nil
            }
        }
        guard !parsed.isEmpty else { throw PlaylistError.emptyPlaylist }
        channels = parsed
        selectedChannelID = nil
        player.pause()
        player.replaceCurrentItem(with: nil)
    }

    private func play(_ channel: MacChannel) {
        saveProgress()
        selectedChannelID = channel.id
        library.recordRecentlyWatched(id: channel.id, profileID: activeProfileID)
        let item = AVPlayerItem(url: channel.url)
        player.replaceCurrentItem(with: item)
        player.play()
        if let progress = library.watchProgress(profileID: activeProfileID)[channel.id],
           progress.isResumeCandidate {
            item.seek(to: CMTime(seconds: progress.seconds, preferredTimescale: 600)) { _ in }
        }
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { _ in
            saveProgress()
        }
    }

    private func saveProgress() {
        guard let channel = channels.first(where: { $0.id == selectedChannelID }) else { return }
        let seconds = player.currentTime().seconds
        let duration = player.currentItem?.duration.seconds ?? 0
        if seconds.isFinite, duration.isFinite, seconds >= 0, duration >= 15, seconds <= duration {
            library.saveWatchProgress(
                id: channel.id,
                seconds: seconds,
                duration: duration,
                profileID: activeProfileID)
            libraryRevision &+= 1
        }
    }
}

private enum PlaylistError: LocalizedError {
    case invalidURL, badResponse, tooLarge, invalidPlaylist, emptyPlaylist

    var errorDescription: String? {
        switch self {
        case .invalidURL: "Enter a valid HTTP or HTTPS playlist URL."
        case .badResponse: "The playlist server returned an unsuccessful response."
        case .tooLarge: "The playlist exceeds the 25 MB import limit."
        case .invalidPlaylist: "The selected file is not a valid M3U playlist."
        case .emptyPlaylist: "No playable entries were found in this playlist."
        }
    }
}
