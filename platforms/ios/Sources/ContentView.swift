import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import DriftShared
import SwiftUI
import UIKit
import UniformTypeIdentifiers

private struct PlaylistChannel: Identifiable, Sendable {
    let id: String
    let name: String
    let groupTitle: String?
    let epgChannelId: String?
    let streamURL: URL?
    let contentType: String
    let logoURL: URL?
    var trailerURL: URL? = nil
}

struct ContentView: View {
    @State private var playlistURL = IOSPlaylistStore.initialConfiguration().playlistURL
    @State private var localPlaylistFileName = IOSPlaylistStore.initialConfiguration().localFileName
    @State private var showPlaylistFileImporter = false
    @State private var playlistXMLTVURL = IOSPlaylistStore.initialConfiguration().xmltvURL
    @State private var xtreamServer = IOSPlaylistStore.initialConfiguration().xtreamServer
    @State private var xtreamUsername = IOSPlaylistStore.initialConfiguration().xtreamUsername
    @State private var xtreamPassword = IOSPlaylistStore.initialConfiguration().xtreamPassword
    @State private var sourceType = IOSPlaylistStore.initialSourceType()
    @State private var savedPlaylists = IOSPlaylistStore.loadMigratingLegacySource()
    @State private var activePlaylistID = IOSPlaylistStore.activeID()
    @State private var playlistName = ""
    @State private var showRenamePlaylist = false
    @State private var renamePlaylistName = ""
    @State private var showDeletePlaylistConfirmation = false
    @State private var channels: [PlaylistChannel] = []
    @State private var searchText = ""
    @State private var recentSearches = IOSRecentSearchStore.load(profileID: IOSProfileStore.loadActiveProfileID())
    @State private var recentWatchEntries = IOSRecentWatchStore.load(profileID: IOSProfileStore.loadActiveProfileID())
    @State private var selectedGroup = "All"
    @State private var catalogueMode = "Live"
    @State private var selectedPlaylistType = "All"
    @State private var profiles = IOSProfileStore.loadProfiles()
    @State private var activeProfileID = IOSProfileStore.loadActiveProfileID()
    @State private var kidsProfileIDs = IOSProfileStore.loadKidsProfileIDs()
    @State private var showCreateProfile = false
    @State private var newProfileName = ""
    @State private var showRenameProfile = false
    @State private var renameProfileName = ""
    @State private var showDeleteProfileConfirmation = false
    @State private var showKidsPINPrompt = false
    @State private var kidsPINMode: KidsPINPrompt = .setup
    @State private var kidsPINValue = ""
    @State private var kidsPINConfirmation = ""
    @State private var pendingProfileID: String?
    @State private var pendingDeleteProfile = false
    @State private var favoriteIDs = IOSProfileStore.loadFavoriteIDs(
        profileID: IOSProfileStore.loadActiveProfileID()
    )
    @State private var watchProgress = WatchProgressStore.load(
        profileID: IOSProfileStore.loadActiveProfileID()
    )
    @State private var favoritesOnly = false
    @State private var epgByChannelID: [String: [EPGProgramme]] = [:]
    @State private var isLoadingEPG = false
    @State private var epgRefreshError: String?
    @State private var selectedChannel: PlaylistChannel?
    @State private var selectedSeries: XtreamSeriesItem?
    @State private var resumeEpisodeID: String?
    @State private var isLoading = false
    @State private var loadGeneration = 0
    @State private var loadingDetail = "Downloading the list …"
    @State private var loadingFraction: Double?
    @State private var showPremiumActivation = false
    @State private var showHelp = false
    @State private var errorMessage: String?
    @State private var connectionStatus: String?
    @State private var isTestingConnection = false
    @State private var showSourceImporter = false
    @State private var showSourceExporter = false
    @State private var exportedBackup = ""
    @State private var selectedGuideChannel: PlaylistChannel?
    @State private var uiLanguage = DriftUILanguage.current()
    @State private var autoRefreshEnabled = UserDefaults.standard.bool(forKey: "drift.ios.autoRefresh")
    @State private var showHome = true
    @State private var radiosOnly = false
    @State private var showSourceSetup = false
    @State private var showLanguageSheet = false
    @State private var showExitConfirm = false
    @State private var showSettingsModal = false
    @State private var showLibrarySearch = false
    @State private var selectedMovie: PlaylistChannel?
    @State private var movieDetailsPlot: String?
    @State private var movieDetailsTrailerURL: URL?
    @State private var playerResumeOverride: Double?
    @State private var playLastChannel = UserDefaults.standard.bool(forKey: "drift.ios.playLastChannel")
    @State private var searchWithinCategory = UserDefaults.standard.bool(forKey: "drift.ios.searchWithinCategory")
    @State private var previewChannelID: String?
    @State private var previewPlayer = AVPlayer()
    @StateObject private var licensing = IOSLicensingService()

    private var activeProfileName: String {
        profiles.first(where: { $0.id == activeProfileID })?.name ?? IOSProfileStore.defaultProfile.name
    }

    private var isKidsProfile: Bool {
        kidsProfileIDs.contains(activeProfileID)
    }

    private func isAdultContent(_ channel: PlaylistChannel) -> Bool {
        IOSAdultContentPolicy.isAdultContent(title: channel.name, category: channel.groupTitle)
    }

    private func requestProfileSwitch(_ profileID: String) {
        guard profiles.contains(where: { $0.id == profileID }), profileID != activeProfileID else { return }
        if isKidsProfile {
            beginKidsPINCheck(.leaveProfile)
            pendingProfileID = profileID
            return
        }
        activateProfile(profileID)
    }

    private func activateProfile(_ profileID: String) {
        guard profiles.contains(where: { $0.id == profileID }) else { return }
        activeProfileID = profileID
        IOSProfileStore.saveActiveProfileID(profileID)
        favoriteIDs = IOSProfileStore.loadFavoriteIDs(profileID: profileID)
        watchProgress = WatchProgressStore.load(profileID: profileID)
        recentSearches = IOSRecentSearchStore.load(profileID: profileID)
        recentWatchEntries = IOSRecentWatchStore.load(profileID: profileID)
        searchText = ""
        favoritesOnly = false
        selectedGroup = "All"
        resumeEpisodeID = nil
    }

    private func requestKidsModeToggle() {
        if isKidsProfile {
            beginKidsPINCheck(.disable)
            return
        }
        toggleKidsMode()
    }

    private func beginKidsPINCheck(_ mode: KidsPINPrompt) {
        kidsPINValue = ""
        kidsPINConfirmation = ""
        if mode != .deleteProfile { pendingDeleteProfile = false }
        if mode == .setup, IOSKidsModePINStore.hasPIN {
            kidsPINMode = .confirmCurrent
            showKidsPINPrompt = true
            return
        }
        if mode != .setup, IOSKidsModePINStore.pinIsAvailable() == nil {
            errorMessage = DriftUILanguage.text("kidsPinUnreadable")
            pendingProfileID = nil
            return
        }
        if mode != .setup, !IOSKidsModePINStore.hasPIN {
            kidsPINMode = .setup
            showKidsPINPrompt = true
            errorMessage = DriftUILanguage.text("kidsPinRequiredOff")
            return
        }
        kidsPINMode = mode
        showKidsPINPrompt = true
    }

    private func submitKidsPIN() {
        if kidsPINMode == .setup {
            guard kidsPINValue == kidsPINConfirmation, IOSKidsModePINStore.save(kidsPINValue) else {
                errorMessage = DriftUILanguage.text("pinInvalid")
                return
            }
            showKidsPINPrompt = false
            kidsPINValue = ""
            kidsPINConfirmation = ""
            return
        }
        guard IOSKidsModePINStore.verify(kidsPINValue) else {
            errorMessage = DriftUILanguage.text("pinIncorrectKids")
            return
        }
        if kidsPINMode == .confirmCurrent {
            kidsPINValue = ""
            kidsPINConfirmation = ""
            kidsPINMode = .setup
            showKidsPINPrompt = true
            return
        }
        showKidsPINPrompt = false
        kidsPINValue = ""
        switch kidsPINMode {
        case .disable:
            toggleKidsMode()
        case .leaveProfile:
            if let pendingProfileID {
                activateProfile(pendingProfileID)
            }
        case .deleteProfile:
            showDeleteProfileConfirmation = true
        case .setup, .confirmCurrent:
            break
        }
        pendingProfileID = nil
        pendingDeleteProfile = false
    }

    private func toggleKidsMode() {
        let enabled = !isKidsProfile
        IOSProfileStore.setKidsMode(enabled, profileID: activeProfileID)
        kidsProfileIDs = IOSProfileStore.loadKidsProfileIDs()
        // Enabling Kids Mode must also close any adult item already opened from
        // the catalogue; filtering the list alone would leave its player accessible.
        if enabled {
            if let selectedChannel, isAdultContent(selectedChannel) {
                self.selectedChannel = nil
            }
            if let selectedSeries,
               IOSAdultContentPolicy.isAdultContent(title: selectedSeries.name, category: selectedSeries.groupTitle) {
                self.selectedSeries = nil
            }
        }
        // A selected adult-only category may disappear when Kids Mode is enabled.
        selectedGroup = "All"
    }

    private var activePlaylistName: String {
        savedPlaylists.first(where: { $0.id == activePlaylistID })?.name ?? DriftUILanguage.text("playlists")
    }

    private var availableGroups: [String] {
        Array(Set(channels
            .filter { !isKidsProfile || !isAdultContent($0) }
            .filter { selectedPlaylistType == "All" || $0.contentType == selectedPlaylistType }
            .compactMap { $0.groupTitle?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }))
            .sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
    }

    private func matchesSearch(_ value: String?, query: String) -> Bool {
        guard let value else { return false }
        let options: String.CompareOptions = [.diacriticInsensitive, .caseInsensitive]
        return value.range(of: query, options: options, locale: .current) != nil
    }

    private var filteredChannels: [PlaylistChannel] {
        channels.filter { channel in
            (!isKidsProfile || !isAdultContent(channel)) &&
            (selectedPlaylistType == "All" || channel.contentType == selectedPlaylistType) &&
            (!favoritesOnly || favoriteIDs.contains(channel.id)) &&
            (selectedGroup == "All" || channel.groupTitle?.trimmingCharacters(in: .whitespacesAndNewlines) == selectedGroup) &&
            (searchText.isEmpty ||
                matchesSearch(channel.name, query: searchText) ||
                (!searchWithinCategory && matchesSearch(channel.groupTitle, query: searchText))) &&
            (!radiosOnly || isRadioChannel(channel))
        }
    }

    private var continueWatchingChannels: [PlaylistChannel] {
        var resumable: [PlaylistChannel] = []
        for channel in channels {
            if isKidsProfile && isAdultContent(channel) { continue }
            guard let progress = watchProgress[channel.id] else { continue }
            guard progress.position > 0, progress.duration > 0 else { continue }
            guard progress.position < progress.duration - 60 else { continue }
            guard channel.streamURL != nil else { continue }
            resumable.append(channel)
        }
        return resumable.sorted { left, right in
            let leftDate = watchProgress[left.id]?.updatedAt ?? .distantPast
            let rightDate = watchProgress[right.id]?.updatedAt ?? .distantPast
            return leftDate > rightDate
        }
    }

    private var continueWatchingEpisodes: [PlaybackProgress] {
        watchProgress.values
            .filter { progress in
                guard let seriesID = progress.seriesID,
                      progress.position > 0,
                      progress.duration > 0,
                      progress.position < progress.duration - 60 else { return false }
                if isKidsProfile {
                    let seriesChannel = channels.first { $0.id == seriesID }
                    if IOSAdultContentPolicy.isAdultContent(
                        title: progress.seriesTitle ?? progress.title,
                        category: seriesChannel?.groupTitle
                    ) || IOSAdultContentPolicy.isAdultContent(
                        title: progress.title,
                        category: seriesChannel?.groupTitle
                    ) { return false }
                }
                return true
            }
            .sorted { $0.updatedAt > $1.updatedAt }
            .prefix(10)
            .map { $0 }
    }

    private func recordProgress(_ progress: PlaybackProgress) {
        watchProgress[progress.id] = progress
        WatchProgressStore.save(watchProgress, profileID: activeProfileID)
    }

    private func recordRecentlyWatched(_ channelID: String) {
        recentWatchEntries = IOSRecentWatchStore.record(
            channelID: channelID,
            playlistID: activePlaylistID ?? "default",
            profileID: activeProfileID
        )
    }

    private var recentlyWatchedChannels: [PlaylistChannel] {
        var channelsByKey: [String: PlaylistChannel] = [:]
        for channel in channels {
            let key = IOSRecentWatchStore.itemKey(
                channelID: channel.id,
                playlistID: activePlaylistID ?? "default"
            )
            channelsByKey[key] = channel
        }
        return recentWatchEntries.compactMap { channelsByKey[$0.id] }
            .filter { !isKidsProfile || !isAdultContent($0) }
            .prefix(10)
            .map { $0 }
    }

    @MainActor
    private func selectPlaylist(_ playlist: IOSSavedPlaylist) async {
        let configuration = IOSPlaylistStore.configuration(for: playlist.id)
        activePlaylistID = playlist.id
        IOSPlaylistStore.setActiveID(playlist.id)
        playlistName = ""
        channels = []
        epgByChannelID = [:]
        selectedChannel = nil
        selectedSeries = nil
        searchText = ""
        selectedGroup = "All"
        sourceType = playlist.sourceType
        playlistURL = configuration.playlistURL
        localPlaylistFileName = configuration.localFileName
        playlistXMLTVURL = configuration.xmltvURL
        xtreamServer = configuration.xtreamServer
        xtreamUsername = configuration.xtreamUsername
        xtreamPassword = configuration.xtreamPassword
        _ = KeychainStore.save(playlist.sourceType, account: "active-source-type")
        if !configuration.localFileName.isEmpty {
            _ = KeychainStore.save(configuration.localFileName, account: "active-playlist-file")
        } else {
            _ = KeychainStore.delete(account: "active-playlist-file")
        }
        if playlist.sourceType == "Xtream" {
            await connectXtream()
        } else {
            await loadPlaylist()
        }
    }

    private func persistCurrentPlaylist() {
        let requestedName = playlistName.trimmingCharacters(in: .whitespacesAndNewlines)
        let existing = savedPlaylists.first(where: { $0.id == activePlaylistID })
        let name = requestedName.isEmpty ? (existing?.name ?? DriftUILanguage.text("myPlaylist")) : requestedName
        let existingID = requestedName.isEmpty ? existing?.id : nil
        let previousLocalFile = existing.flatMap { playlist in
            playlist.sourceType == "M3UFile"
                ? IOSPlaylistStore.configuration(for: playlist.id).localFileName
                : nil
        } ?? ""
        let isM3USource = sourceType == "M3U" || sourceType == "M3UFile"
        let isXtreamSource = sourceType == "Xtream"
        let configuration = IOSPlaylistConfiguration(
            playlistURL: sourceType == "M3U" ? playlistURL : "",
            localFileName: sourceType == "M3UFile" ? localPlaylistFileName : "",
            xmltvURL: isM3USource ? playlistXMLTVURL : "",
            xtreamServer: isXtreamSource ? xtreamServer : "",
            xtreamUsername: isXtreamSource ? xtreamUsername : "",
            xtreamPassword: isXtreamSource ? xtreamPassword : ""
        )
        do {
            let saved = try IOSPlaylistStore.save(
                name: name,
                existingID: existingID,
                sourceType: sourceType,
                configuration: configuration
            )
            savedPlaylists = IOSPlaylistStore.load()
            activePlaylistID = saved.id
            playlistName = ""
            if !previousLocalFile.isEmpty, previousLocalFile != configuration.localFileName {
                let stillReferenced = savedPlaylists.contains { playlist in
                    playlist.id != saved.id &&
                        IOSPlaylistStore.configuration(for: playlist.id).localFileName == previousLocalFile
                }
                if !stillReferenced {
                    let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    let oldFileURL = documents.appendingPathComponent("playlist-imports", isDirectory: true)
                        .appendingPathComponent(previousLocalFile)
                    try? FileManager.default.removeItem(at: oldFileURL)
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func renameActivePlaylist() {
        guard let activePlaylistID else { return }
        do {
            savedPlaylists = try IOSPlaylistStore.rename(id: activePlaylistID, name: renamePlaylistName)
            showRenamePlaylist = false
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func deleteActivePlaylist() {
        guard let activePlaylistID else { return }
        let oldConfiguration = IOSPlaylistStore.configuration(for: activePlaylistID)
        do {
            let result = try IOSPlaylistStore.delete(id: activePlaylistID)
            if !oldConfiguration.localFileName.isEmpty,
               !result.remaining.contains(where: {
                   IOSPlaylistStore.configuration(for: $0.id).localFileName == oldConfiguration.localFileName
               }) {
                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let fileURL = documents.appendingPathComponent("playlist-imports", isDirectory: true)
                    .appendingPathComponent(oldConfiguration.localFileName)
                try? FileManager.default.removeItem(at: fileURL)
            }
            savedPlaylists = result.remaining
            self.activePlaylistID = IOSPlaylistStore.activeID()
            if let next = result.remaining.first(where: { $0.id == self.activePlaylistID }) {
                Task { await selectPlaylist(next) }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func isRadioChannel(_ channel: PlaylistChannel) -> Bool {
        let haystack = "\(channel.name) \(channel.groupTitle ?? "")".lowercased()
        return haystack.contains("radio") || haystack.contains("ραδι") || haystack.contains("radyo")
    }

    private var iosHomeDashboard: some View {
        VStack(spacing: 16) {
            if let image = UIImage(named: "drift-logo") {
                Image(uiImage: image).resizable().scaledToFit().frame(width: 96, height: 96)
            }
            VStack(spacing: 8) {
                Text("YOUR PLAYLIST LINK STATUS").font(.caption.bold()).tracking(1.1)
                HStack(spacing: 10) {
                    Text(channels.isEmpty ? "No playlist" : "Playlist saved")
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background((channels.isEmpty ? Color.orange : Color.green).opacity(0.25), in: Capsule())
                    Text(licensing.status)
                        .padding(.horizontal, 10).padding(.vertical, 4)
                        .background(Color.white.opacity(0.08), in: Capsule())
                }
                Text("Licence status is for this Device ID. Playlist expiry is shown only when the provider supplies it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .padding(.horizontal, 22)
            .padding(.vertical, 12)
            .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 14))
            HStack(spacing: 14) {
                homeTile("LIVE", "play.tv", local: channels.contains { $0.contentType == "TV" }) { openLibrarySection(type: "TV", radios: false) }
                homeTile("MOVIES", "film", local: channels.contains { $0.contentType == "MOVIE" }) { openLibrarySection(type: "MOVIE", radios: false) }
                homeTile("SERIES", "rectangle.stack", local: channels.contains { $0.contentType == "SERIES" }) { openLibrarySection(type: "SERIES", radios: false) }
                homeTile("RADIO", "dot.radiowaves.left.and.right", local: channels.contains(where: isRadioChannel)) { openLibrarySection(type: "TV", radios: true) }
            }
            HStack {
                Button("Reload / Try Again") { Task { await reloadActiveSource() } }
                Button("Change Playlist") { showHome = false; showSourceSetup = true }
                Button("Language (\(uiLanguage.uppercased()))") { showLanguageSheet = true }
                Button(DriftUILanguage.text("settings")) { showSettingsModal = true }
                Button("Information") { showHelp = true }
                Button("Power") { showExitConfirm = true }
            }
            .buttonStyle(.bordered)
            Text("Local opens the list saved on this device, faster and without downloading. Open the card to get the latest list.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            Text("Device ID \(licensing.deviceCode)  ·  MAC \(licensing.appMAC)  ·  Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")  ·  © DRIFT")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("DRIFT is a media player only. No channels are included.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.02, green: 0.03, blue: 0.09))
        .task {
            await licensing.register()
            await licensing.refreshEntitlement()
        }
        .overlay {
            if isLoading {
                IOSLoadingOverlay(
                    sectionTitle: selectedPlaylistType == "MOVIE" ? "MOVIES" : selectedPlaylistType == "SERIES" ? "SERIES" : radiosOnly ? "RADIO" : "LIVE",
                    detail: loadingDetail,
                    fraction: loadingFraction,
                    onCancel: cancelLoading
                )
            }
        }
    }

    private func homeTile(_ title: String, _ icon: String, local: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.title)
                    .frame(width: 56, height: 56)
                    .background(Color.white.opacity(0.08), in: Circle())
                Text(title).font(.headline)
                if local {
                    Text("Local")
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.12), in: Capsule())
                }
            }
            .frame(maxWidth: .infinity, minHeight: 120)
            .background(Color(red: 0.08, green: 0.11, blue: 0.20), in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.22)))
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
    }

    private var iosSetupScreen: some View {
        VStack(spacing: 16) {
            if let image = UIImage(named: "drift-logo") {
                Image(uiImage: image).resizable().scaledToFit().frame(width: 96, height: 96)
            }
            Text("DRIFT Player")
                .accessibilityIdentifier("home.brand")
                .font(.largeTitle.bold())
            Image(systemName: "exclamationmark.bubble.fill").font(.system(size: 42))
            Text("No playlist is associated with this Device ID")
                .font(.title3.bold())
                .multilineTextAlignment(.center)
            Text("Add your playlist in DRIFT. Website upload does not sync into this app yet.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            if let qr = iosQRImage(licensing.deviceCode) {
                Image(uiImage: qr)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 132, height: 132)
                    .background(.white)
            }
            Text("Your Device ID: \(licensing.deviceCode)")
                .foregroundStyle(Color(red: 0.35, green: 0.84, blue: 0.90))
                .fontWeight(.bold)
            Text("MAC: \(licensing.appMAC)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(DriftDeviceIdentity.hardwareUnavailableDetail)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
            HStack {
                Button("Upload your playlist") { showSourceSetup = true }
                Button(DriftUILanguage.text("refresh")) { Task { await loadPlaylist() } }
                Button("Language (\(uiLanguage.uppercased()))") { showLanguageSheet = true }
                Button("Information") { showHelp = true }
            }
            .buttonStyle(.bordered)
            if let errorMessage { Text(errorMessage).foregroundStyle(.red).font(.caption) }
            Spacer()
            Text("Your Device ID: \(licensing.deviceCode)  |  MAC: \(licensing.appMAC)  |  Date: \(Date.now.formatted(date: .numeric, time: .shortened))")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("DRIFT is a media player only, and does not include any channels")
                .font(.caption)
                .foregroundStyle(Color(red: 0.35, green: 0.84, blue: 0.90))
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.02, green: 0.03, blue: 0.09))
        .foregroundStyle(.white)
        .task {
            await licensing.register()
            await licensing.refreshEntitlement()
        }
        .onAppear {
            if ProcessInfo.processInfo.arguments.contains(where: { $0.hasPrefix("--ui-testing") })
                || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
                showSourceSetup = true
            }
        }
    }

    private var iosChoosePlaylistScreen: some View {
        VStack(spacing: 18) {
            if let image = UIImage(named: "drift-logo") {
                Image(uiImage: image).resizable().scaledToFit().frame(width: 96, height: 96)
            }
            Text("DRIFT Player").font(.largeTitle.bold())
            Text("Choose Your Playlist").font(.title2.bold())
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 20) {
                    ForEach(savedPlaylists) { playlist in
                        Button {
                            Task { await selectPlaylist(playlist) }
                        } label: {
                            Text(playlist.name)
                                .font(.headline)
                                .multilineTextAlignment(.center)
                                .frame(width: 150, height: 150)
                                .background(Circle().fill(Color.white.opacity(0.001)))
                                .overlay(Circle().stroke(Color.white.opacity(0.55), lineWidth: 1.5))
                                .contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 16)
            }
            HStack {
                Button(DriftUILanguage.text("refresh")) { Task { await loadPlaylist() } }
                Button("Language (\(uiLanguage.uppercased()))") { showLanguageSheet = true }
                Button("Information") { showHelp = true }
                Button("Upload your playlist") { showSourceSetup = true }
            }
            .buttonStyle(.bordered)
            Spacer()
            Text("Your Device ID: \(licensing.deviceCode)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("MAC: \(licensing.appMAC)")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("DRIFT is a media player only, and does not include any channels")
                .font(.caption)
                .foregroundStyle(Color(red: 0.35, green: 0.84, blue: 0.90))
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.02, green: 0.03, blue: 0.09))
        .foregroundStyle(.white)
        .task {
            await licensing.register()
            await licensing.refreshEntitlement()
        }
    }

    private var iosLibraryChrome: some View {
        let cyan = Color(red: 0.35, green: 0.84, blue: 0.90)
        let preview = filteredChannels.first(where: { $0.id == previewChannelID }) ?? filteredChannels.first
        return HStack(spacing: 0) {
            VStack(spacing: 10) {
                iosRailButton("film", selected: selectedPlaylistType == "MOVIE", tooltip: "Movies") { openLibrarySection(type: "MOVIE", radios: false) }
                iosRailButton("rectangle.stack", selected: selectedPlaylistType == "SERIES", tooltip: "Series") { openLibrarySection(type: "SERIES", radios: false) }
                iosRailButton("play.tv", selected: selectedPlaylistType == "TV" && !radiosOnly, tooltip: "Live TV") { openLibrarySection(type: "TV", radios: false) }
                iosRailButton("dot.radiowaves.left.and.right", selected: radiosOnly, tooltip: "Radio") { openLibrarySection(type: "TV", radios: true) }
                iosRailButton("heart", selected: favoritesOnly, tooltip: "Favourites list") { favoritesOnly.toggle() }
                iosRailButton("magnifyingglass", selected: showLibrarySearch, tooltip: "Search") { showLibrarySearch.toggle() }
                iosRailButton("gearshape", selected: showSettingsModal, tooltip: "Settings") { showSettingsModal = true }
                iosRailButton("house", selected: false, tooltip: "Dashboard") { showHome = true }
                iosRailButton("globe", selected: showLanguageSheet, tooltip: "Language") { showLanguageSheet = true }
                iosRailButton("info.circle", selected: false, tooltip: "Information") { showHelp = true }
                Spacer()
                iosRailButton("power", selected: false, tooltip: "Exit the application") { showExitConfirm = true }
            }
            .padding(.vertical, 12)
            .frame(width: 58)
            .background(Color.black.opacity(0.28))
            VStack(spacing: 8) {
                HStack {
                    Text("DRIFT Player").font(.headline)
                    Spacer()
                    Text(selectedPlaylistType == "MOVIE" ? "Movies" : selectedPlaylistType == "SERIES" ? "Series" : radiosOnly ? "Radios" : "Live TV")
                        .font(.caption.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(cyan, in: RoundedRectangle(cornerRadius: 6))
                        .foregroundStyle(.black)
                    Spacer()
                    Text(activePlaylistName).font(.caption)
                }
                .padding(.horizontal, 10)
                if showLibrarySearch {
                    TextField(DriftUILanguage.text("search"), text: $searchText)
                        .textFieldStyle(.roundedBorder)
                        .padding(.horizontal, 10)
                }
                if !continueWatchingChannels.isEmpty || !continueWatchingEpisodes.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(continueWatchingChannels.prefix(8)) { channel in
                                Button("Continue · \(channel.name)") {
                                    playerResumeOverride = nil
                                    selectedChannel = channel
                                }
                                .buttonStyle(.bordered)
                            }
                            ForEach(continueWatchingEpisodes.prefix(6)) { progress in
                                Button("Continue · \(progress.seriesTitle ?? progress.title)") {
                                    guard let seriesID = progress.seriesID else { return }
                                    resumeEpisodeID = progress.id
                                    selectedSeries = XtreamSeriesItem(
                                        id: seriesID.hasPrefix("xt-series:") ? String(seriesID.dropFirst(10)) : seriesID,
                                        name: progress.seriesTitle ?? "Series",
                                        groupTitle: nil,
                                        logoURL: nil
                                    )
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                        .padding(.horizontal, 10)
                    }
                }
                HStack(alignment: .top, spacing: 8) {
                    ScrollView {
                        VStack(spacing: 8) {
                            iosCategoryRow("All", total: channelsForCurrentSection.count, selected: selectedGroup == "All" && !favoritesOnly) {
                                selectedGroup = "All"; favoritesOnly = false
                            }
                            ForEach(availableGroups, id: \.self) { group in
                                iosCategoryRow(group, total: channelsForCurrentSection.filter { $0.groupTitle == group }.count, selected: selectedGroup == group) {
                                    selectedGroup = group; favoritesOnly = false
                                }
                            }
                        }
                    }
                    .frame(width: 150)
                    if selectedPlaylistType == "TV" {
                        ScrollView {
                            LazyVStack(spacing: 6) {
                                ForEach(Array(filteredChannels.enumerated()), id: \.element.id) { index, channel in
                                    Button {
                                        previewChannelID = channel.id
                                        if !licensing.playbackAllowed {
                                            showPremiumActivation = true
                                            errorMessage = "Your DRIFT trial or licence has ended. Activate Premium to play. Saved playlists stay on this device."
                                        } else if let url = channel.streamURL {
                                            previewPlayer.replaceCurrentItem(with: AVPlayerItem(url: url))
                                            previewPlayer.play()
                                        }
                                    } label: {
                                        HStack {
                                            if let logoURL = channel.logoURL {
                                                AsyncImage(url: logoURL) { image in
                                                    image.resizable().scaledToFit()
                                                } placeholder: { Color.clear }
                                                .frame(width: 28, height: 28)
                                            }
                                            Text(channel.name).lineLimit(1)
                                            Spacer()
                                            Button {
                                                toggleFavorite(channel.id)
                                            } label: {
                                                Image(systemName: favoriteIDs.contains(channel.id) ? "heart.fill" : "heart")
                                                    .frame(width: 44, height: 44)
                                                    .contentShape(Rectangle())
                                            }
                                            .buttonStyle(.plain)
                                            Text("\(index + 1)")
                                                .font(.caption.bold())
                                                .padding(.horizontal, 8)
                                                .padding(.vertical, 3)
                                                .background(Color(red: 0.16, green: 0.39, blue: 0.94), in: Capsule())
                                        }
                                        .padding(8)
                                        .background(preview?.id == channel.id ? cyan : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                                        .foregroundStyle(preview?.id == channel.id ? Color.black : Color.white)
                                        .contentShape(RoundedRectangle(cornerRadius: 8))
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                        VStack(alignment: .leading, spacing: 8) {
                            if let preview {
                                VideoPlayer(player: previewPlayer)
                                    .frame(height: 160)
                                    .clipShape(RoundedRectangle(cornerRadius: 10))
                                HStack {
                                    Text(preview.name).font(.headline)
                                    Spacer()
                                    Text("PLAYING")
                                        .font(.caption.bold())
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 3)
                                        .background(Color.green.opacity(0.3), in: Capsule())
                                }
                                Text(preview.groupTitle ?? "Live TV").foregroundStyle(.secondary)
                                if let epgRefreshError {
                                    Text(epgRefreshError).font(.caption).foregroundStyle(.secondary)
                                }
                                Button(isLoadingEPG ? "Loading guide…" : "Refresh guide") {
                                    Task { await refreshTVGuide() }
                                }
                                .disabled(isLoadingEPG)
                                if let epgID = preview.epgChannelId, let schedule = epgByChannelID[epgID] {
                                    let now = Date()
                                    if let current = schedule.first(where: { $0.start <= now && $0.stop > now }) {
                                        Text(current.title).padding(10).frame(maxWidth: .infinity, alignment: .leading)
                                            .background(cyan, in: RoundedRectangle(cornerRadius: 10)).foregroundStyle(.black)
                                    }
                                    if let next = schedule.filter({ $0.start > Date() }).min(by: { $0.start < $1.start }) {
                                        Text(next.title).font(.caption)
                                    }
                                }
                                HStack {
                                    Button("Mini player") {
                                        if !licensing.playbackAllowed {
                                            showPremiumActivation = true
                                            errorMessage = "Your DRIFT trial or licence has ended. Activate Premium to play. Saved playlists stay on this device."
                                        } else if let url = preview.streamURL {
                                            previewPlayer.replaceCurrentItem(with: AVPlayerItem(url: url))
                                            previewPlayer.play()
                                        }
                                    }
                                    .frame(minWidth: 44, minHeight: 44)
                                    Button("Back / Menu") {
                                        previewPlayer.pause()
                                        showHome = true
                                    }
                                    .frame(minWidth: 44, minHeight: 44)
                                    Button("Enlarge") {
                                        previewPlayer.pause()
                                        playerResumeOverride = nil
                                        selectedChannel = preview
                                    }
                                    .frame(minWidth: 44, minHeight: 44)
                                }
                                .buttonStyle(.borderedProminent)
                            } else {
                                Text("Select a channel").foregroundStyle(.secondary)
                            }
                            Spacer()
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    } else {
                        ScrollView {
                            LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 10)], spacing: 10) {
                                ForEach(filteredChannels) { channel in
                                    Button {
                                        openCatalogueItem(channel)
                                    } label: {
                                        VStack(alignment: .leading, spacing: 6) {
                                            AsyncImage(url: channel.logoURL) { image in
                                                image.resizable().scaledToFill()
                                            } placeholder: {
                                                Color.white.opacity(0.08)
                                            }
                                            .frame(height: 140)
                                            .clipped()
                                            Text(channel.name).font(.caption).lineLimit(2)
                                        }
                                        .contentShape(Rectangle())
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, 8)
            }
        }
        .background(Color(red: 0.02, green: 0.03, blue: 0.09))
        .foregroundStyle(.white)
        .overlay {
            if isLoading {
                IOSLoadingOverlay(
                    sectionTitle: selectedPlaylistType == "MOVIE" ? "MOVIES" : selectedPlaylistType == "SERIES" ? "SERIES" : radiosOnly ? "RADIO" : "LIVE",
                    detail: loadingDetail,
                    fraction: loadingFraction,
                    onCancel: cancelLoading
                )
            }
        }
    }

    private var channelsForCurrentSection: [PlaylistChannel] {
        channels.filter { channel in
            (selectedPlaylistType == "All" || channel.contentType == selectedPlaylistType) &&
            (!radiosOnly || isRadioChannel(channel))
        }
    }

    private func openLibrarySection(type: String, radios: Bool) {
        selectedPlaylistType = type
        radiosOnly = radios
        selectedGroup = "All"
        showHome = false
        showSourceSetup = false
        if sourceType == "Xtream" {
            if type == "MOVIE", !channels.contains(where: { $0.contentType == "MOVIE" }) {
                Task { await loadXtreamMovies() }
            } else if type == "SERIES", !channels.contains(where: { $0.contentType == "SERIES" }) {
                Task { await loadXtreamSeries() }
            } else if type == "TV", !channels.contains(where: { $0.contentType == "TV" }) {
                Task { await connectXtream() }
            }
        }
        if type == "TV" {
            Task { await refreshTVGuide() }
        }
    }

    @MainActor
    private func reloadActiveSource() async {
        if sourceType == "Xtream" {
            if selectedPlaylistType == "MOVIE" {
                await loadXtreamMovies()
            } else if selectedPlaylistType == "SERIES" {
                await loadXtreamSeries()
            } else {
                await connectXtream()
            }
        } else {
            await loadPlaylist()
        }
    }

    private func replaceChannels(ofType type: String, with items: [PlaylistChannel]) {
        channels = channels.filter { $0.contentType != type } + items
    }

    private func openCatalogueItem(_ channel: PlaylistChannel) {
        if channel.contentType == "SERIES" {
            if sourceType == "Xtream" || channel.id.hasPrefix("xt-series:") {
                let seriesID = channel.id.hasPrefix("xt-series:") ? String(channel.id.dropFirst(10)) : channel.id
                selectedSeries = XtreamSeriesItem(
                    id: seriesID,
                    name: channel.name,
                    groupTitle: channel.groupTitle,
                    logoURL: channel.logoURL
                )
            } else if channel.streamURL != nil {
                movieDetailsPlot = nil
                movieDetailsTrailerURL = channel.trailerURL
                selectedMovie = channel
            }
            return
        }
        if channel.contentType == "MOVIE" {
            movieDetailsPlot = nil
            movieDetailsTrailerURL = channel.trailerURL
            selectedMovie = channel
            return
        }
        playerResumeOverride = nil
        selectedChannel = channel
    }

    private func iosCategoryRow(_ name: String, total: Int, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 3) {
                Text(name).font(.subheadline.bold()).lineLimit(1)
                Text("Total: \(total)").font(.caption2)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(10)
            .background(selected ? Color(red: 0.35, green: 0.84, blue: 0.90) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
            .foregroundStyle(selected ? Color.black : Color.white)
            .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private func iosRailButton(_ icon: String, selected: Bool, tooltip: String = "", action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .frame(width: 44, height: 44)
                .background(selected ? Color(red: 0.35, green: 0.84, blue: 0.90).opacity(0.25) : Color.white.opacity(0.08), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tooltip.isEmpty ? icon : tooltip)
        .help(tooltip)
    }

    private func iosQRImage(_ value: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(value.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    var body: some View {
        ZStack {
        NavigationStack {
            Group {
            if channels.isEmpty && !showSourceSetup {
                if savedPlaylists.isEmpty { iosSetupScreen } else { iosChoosePlaylistScreen }
            } else if !channels.isEmpty && showHome {
                iosHomeDashboard
            } else if !channels.isEmpty && !showSourceSetup {
                iosLibraryChrome
            } else {
            VStack(spacing: 16) {
                HStack(alignment: .center) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("DRIFT")
                            .accessibilityIdentifier("home.brand")
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .tracking(2)
                        Text(DriftUILanguage.text("tagline"))
                            .foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 8)
                    Menu {
                        ForEach(savedPlaylists) { playlist in
                            Button {
                                Task { await selectPlaylist(playlist) }
                            } label: {
                                if playlist.id == activePlaylistID {
                                    Label(playlist.name, systemImage: "checkmark")
                                } else {
                                    Text(playlist.name)
                                }
                            }
                        }
                        if !savedPlaylists.isEmpty {
                            Divider()
                            Button {
                                renamePlaylistName = activePlaylistName
                                showRenamePlaylist = true
                            } label: {
                                Label(DriftUILanguage.text("renamePlaylist"), systemImage: "pencil")
                            }
                            Button(role: .destructive) {
                                showDeletePlaylistConfirmation = true
                            } label: {
                                Label(DriftUILanguage.text("deletePlaylist"), systemImage: "trash")
                            }
                            .disabled(savedPlaylists.count <= 1)
                        }
                    } label: {
                        Label(activePlaylistName, systemImage: "list.bullet")
                            .lineLimit(1)
                            .frame(maxWidth: 112)
                            .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityLabel("\(DriftUILanguage.text("activePlaylist")): \(activePlaylistName)")
                    .accessibilityIdentifier("playlist.menu")

                    Menu {
                        ForEach(profiles) { profile in
                            Button {
                                requestProfileSwitch(profile.id)
                            } label: {
                                if profile.id == activeProfileID {
                                    Label(profile.name, systemImage: "checkmark")
                                } else {
                                    Text(profile.name)
                                }
                            }
                        }
                        Divider()
                        Button {
                            newProfileName = ""
                            showCreateProfile = true
                        } label: {
                            Label(DriftUILanguage.text("addProfile"), systemImage: "plus")
                        }
                        Button {
                            requestKidsModeToggle()
                        } label: {
                            Label(
                                isKidsProfile ? DriftUILanguage.text("disableKids") : DriftUILanguage.text("enableKids"),
                                systemImage: "figure.child"
                            )
                        }
                        Button {
                            pendingProfileID = nil
                            beginKidsPINCheck(.setup)
                        } label: {
                            Label(
                                IOSKidsModePINStore.hasPIN ? DriftUILanguage.text("changeKidsPin") : DriftUILanguage.text("setKidsPin"),
                                systemImage: "lock"
                            )
                        }
                        Button {
                            renameProfileName = activeProfileName
                            showRenameProfile = true
                        } label: {
                            Label(DriftUILanguage.text("renameProfile"), systemImage: "pencil")
                        }
                        Button(role: .destructive) {
                            if isKidsProfile {
                                pendingDeleteProfile = true
                                beginKidsPINCheck(.deleteProfile)
                            } else {
                                showDeleteProfileConfirmation = true
                            }
                        } label: {
                            Label(DriftUILanguage.text("deleteProfile"), systemImage: "trash")
                        }
                        .disabled(activeProfileID == IOSProfileStore.defaultProfile.id)
                    } label: {
                        Label(activeProfileName, systemImage: "person.crop.circle")
                            .lineLimit(1)
                            .frame(maxWidth: 112)
                            .font(.subheadline.weight(.semibold))
                    }
                    .accessibilityLabel("\(DriftUILanguage.text("activeProfile")): \(activeProfileName)")
                    .accessibilityIdentifier("profile.menu")

                    Button {
                        showPremiumActivation = true
                    } label: {
                        Label(DriftUILanguage.text("premium"), systemImage: "qrcode")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                    .accessibilityIdentifier("premium.open")

                    Button {
                        showHelp = true
                    } label: {
                        Label(DriftUILanguage.text("help"), systemImage: "questionmark.circle")
                            .font(.subheadline.weight(.semibold))
                    }
                    .buttonStyle(.bordered)
                }

                Picker(DriftUILanguage.text("sourceType"), selection: $sourceType) {
                    Text(DriftUILanguage.text("m3uUrl")).tag("M3U")
                    Text(DriftUILanguage.text("m3uFile")).tag("M3UFile")
                    Text(DriftUILanguage.text("xtreamCodes")).tag("Xtream")
                }
                .pickerStyle(.segmented)
                .accessibilityIdentifier("source.type.picker")

                if sourceType == "M3U" || sourceType == "M3UFile" {
                    VStack(spacing: 10) {
                        if sourceType == "M3U" {
                            TextField(DriftUILanguage.text("playlistUrl"), text: $playlistURL)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .keyboardType(.URL)
                                .textFieldStyle(.roundedBorder)
                                .accessibilityIdentifier("source.m3u.url")
                        } else {
                            Button {
                                showPlaylistFileImporter = true
                            } label: {
                                Label(
                                    localPlaylistFileName.isEmpty ? DriftUILanguage.text("chooseM3uFile") : DriftUILanguage.text("selectedFile") + ": " + localPlaylistFileName,
                                    systemImage: "doc.badge.plus"
                                )
                                .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }

                        TextField(DriftUILanguage.text("xmltvUrl"), text: $playlistXMLTVURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .textFieldStyle(.roundedBorder)

                        Button {
                            Task { await loadPlaylist() }
                        } label: {
                            HStack {
                                if isLoading { ProgressView().tint(.white) }
                                Text(isLoading ? DriftUILanguage.text("connecting") : DriftUILanguage.text("connect"))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("source.m3u.connect")
                        .disabled(
                            isLoading ||
                                (sourceType == "M3U" && playlistURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) ||
                                (sourceType == "M3UFile" && localPlaylistFileName.isEmpty)
                        )
                    }
                } else {
                    VStack(alignment: .leading, spacing: 8) {
                        TextField(DriftUILanguage.text("serverUrl"), text: $xtreamServer)
                            .accessibilityIdentifier("source.xtream.server")
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .keyboardType(.URL)
                            .textFieldStyle(.roundedBorder)
                        TextField(DriftUILanguage.text("username"), text: $xtreamUsername)
                            .accessibilityIdentifier("source.xtream.username")
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .textFieldStyle(.roundedBorder)
                        SecureField(DriftUILanguage.text("password"), text: $xtreamPassword)
                            .accessibilityIdentifier("source.xtream.password")
                            .textFieldStyle(.roundedBorder)
                        Button {
                            Task { await connectXtream() }
                        } label: {
                            HStack {
                                if isLoading { ProgressView().tint(.white) }
                                Text(isLoading ? DriftUILanguage.text("connecting") : DriftUILanguage.text("connectLive"))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .accessibilityIdentifier("source.xtream.connect")
                        .disabled(isLoading || xtreamServer.isEmpty || xtreamUsername.isEmpty || xtreamPassword.isEmpty)
                        HStack(spacing: 8) {
                            Button(DriftUILanguage.text("loadMovies")) { Task { await loadXtreamMovies() } }
                                .buttonStyle(.bordered)
                                .disabled(isLoading || xtreamServer.isEmpty || xtreamUsername.isEmpty || xtreamPassword.isEmpty)
                            Button(DriftUILanguage.text("loadSeries")) { Task { await loadXtreamSeries() } }
                                .buttonStyle(.bordered)
                                .disabled(isLoading || xtreamServer.isEmpty || xtreamUsername.isEmpty || xtreamPassword.isEmpty)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }

                TextField(DriftUILanguage.text("saveAsNew"), text: $playlistName)
                    .textFieldStyle(.roundedBorder)
                    .disabled(savedPlaylists.count >= IOSPlaylistStore.maximumPlaylists && playlistName.isEmpty)
                Text(
                    savedPlaylists.count >= IOSPlaylistStore.maximumPlaylists
                        ? DriftUILanguage.text("playlistLimitReached")
                        : DriftUILanguage.text("playlistNameHint")
                )
                .font(.caption)
                .foregroundStyle(.secondary)

                HStack(spacing: 8) {
                    Button(isTestingConnection ? DriftUILanguage.text("testing") : DriftUILanguage.text("test")) {
                        Task { await testCurrentConnection() }
                    }
                    .disabled(isTestingConnection || isLoading)
                    Button(DriftUILanguage.text("export")) { exportSavedSources() }
                    Button(DriftUILanguage.text("import")) { showSourceImporter = true }
                }
                .buttonStyle(.bordered)
                Toggle(DriftUILanguage.text("autoRefresh"), isOn: $autoRefreshEnabled)
                    .onChange(of: autoRefreshEnabled) { _, enabled in
                        UserDefaults.standard.set(enabled, forKey: "drift.ios.autoRefresh")
                    }
                Picker(DriftUILanguage.text("language"), selection: $uiLanguage) {
                    ForEach(DriftUILanguage.choices, id: \.0) { choice in
                        Text(choice.1).tag(choice.0)
                    }
                }
                .onChange(of: uiLanguage) { _, code in
                    DriftUILanguage.set(code)
                }
                if let connectionStatus {
                    Text(connectionStatus)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                if let errorMessage {
                    Text(errorMessage)
                        .accessibilityIdentifier("source.error")
                        .font(.footnote)
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }

                if !channels.isEmpty {
                    TextField(DriftUILanguage.text("search"), text: $searchText)
                        .textFieldStyle(.roundedBorder)
                    if searchText.isEmpty && !recentSearches.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text(DriftUILanguage.text("recentSearches")).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                                Spacer()
                                Button(DriftUILanguage.text("clear")) {
                                    IOSRecentSearchStore.clear(profileID: activeProfileID)
                                    recentSearches = []
                                }
                                .font(.caption)
                            }
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 8) {
                                    ForEach(recentSearches, id: \.self) { query in
                                        Button(query) { searchText = query }
                                            .buttonStyle(.bordered)
                                    }
                                }
                            }
                        }
                    }

                    Toggle(DriftUILanguage.text("favouritesOnly"), isOn: $favoritesOnly)
                        .tint(.orange)

                    if catalogueMode == "Playlist" {
                        Picker(DriftUILanguage.text("contentType"), selection: $selectedPlaylistType) {
                            Text(DriftUILanguage.text("all")).tag("All")
                            Text(DriftUILanguage.text("live")).tag("TV")
                            Text(DriftUILanguage.text("movies")).tag("MOVIE")
                            Text(DriftUILanguage.text("series")).tag("SERIES")
                        }
                        .pickerStyle(.segmented)
                    }

                    if !availableGroups.isEmpty {
                        Picker(DriftUILanguage.text("categoryLabel"), selection: $selectedGroup) {
                            Text(DriftUILanguage.text("allCategories")).tag("All")
                            ForEach(availableGroups, id: \.self) { group in
                                Text(group).tag(group)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(.white)
                    }

                    if (catalogueMode == "Live" && !xtreamServer.isEmpty) ||
                        (catalogueMode == "Playlist" && !playlistXMLTVURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty) {
                        HStack {
                            Button {
                                Task { await refreshTVGuide() }
                            } label: {
                                HStack(spacing: 8) {
                                    if isLoadingEPG { ProgressView().controlSize(.small) }
                                    Text(isLoadingEPG ? DriftUILanguage.text("loadingGuide") : DriftUILanguage.text("refreshGuide"))
                                }
                            }
                            .disabled(isLoadingEPG)
                            if let epgRefreshError {
                                Text(epgRefreshError)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }
                    }

                    HStack {
                        Text(catalogueMode.uppercased() + " CATALOGUE")
                            .font(.caption.weight(.semibold))
                            .tracking(1.2)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text("\(filteredChannels.count) items")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if !recentlyWatchedChannels.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(DriftUILanguage.text("recent"))
                                .font(.caption.weight(.semibold))
                                .tracking(1.2)
                                .foregroundStyle(.secondary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(recentlyWatchedChannels) { channel in
                                        VStack(alignment: .leading, spacing: 8) {
                                            Text(channel.name)
                                                .font(.headline)
                                                .lineLimit(2)
                                            Text(channel.groupTitle ?? channel.contentType)
                                                .font(.caption)
                                                .foregroundStyle(.secondary)
                                            Button(DriftUILanguage.text("watch")) {
                                                if channel.contentType == "SERIES" {
                                                    selectedSeries = XtreamSeriesItem(
                                                        id: channel.id,
                                                        name: channel.name,
                                                        groupTitle: channel.groupTitle,
                                                        logoURL: channel.logoURL
                                                    )
                                                } else if channel.streamURL != nil {
                                                    selectedChannel = channel
                                                }
                                            }
                                            .buttonStyle(.bordered)
                                        }
                                        .padding(12)
                                        .frame(width: 210, alignment: .leading)
                                        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                                    }
                                }
                            }
                        }
                    }

                    if !continueWatchingEpisodes.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(DriftUILanguage.text("continueSeries"))
                                .font(.caption.weight(.semibold))
                                .tracking(1.2)
                                .foregroundStyle(.secondary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(continueWatchingEpisodes) { progress in
                                        VStack(alignment: .leading, spacing: 8) {
                                            Text(progress.seriesTitle ?? progress.title)
                                                .font(.headline)
                                                .lineLimit(2)
                                            Text(progress.title)
                                                .font(.subheadline)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(2)
                                            if let season = progress.season, let episode = progress.episodeNumber {
                                                Text(String(format: DriftUILanguage.text("seasonEpisode"), season, episode))
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                            if progress.duration > 0 {
                                                ProgressView(value: min(progress.position / progress.duration, 1))
                                                Text("\(Int((progress.position / progress.duration * 100).rounded()))% watched")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                            Button(DriftUILanguage.text("continue")) {
                                                guard let seriesID = progress.seriesID else { return }
                                                let channel = channels.first { $0.id == seriesID }
                                                resumeEpisodeID = progress.id
                                                selectedSeries = XtreamSeriesItem(
                                                    id: seriesID,
                                                    name: progress.seriesTitle ?? channel?.name ?? "Series",
                                                    groupTitle: channel?.groupTitle,
                                                    logoURL: channel?.logoURL
                                                )
                                            }
                                            .buttonStyle(.borderedProminent)
                                        }
                                        .padding(12)
                                        .frame(width: 210, alignment: .leading)
                                        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                                    }
                                }
                            }
                        }
                    }
                    if !continueWatchingChannels.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(DriftUILanguage.text("continue"))
                                .font(.caption.weight(.semibold))
                                .tracking(1.2)
                                .foregroundStyle(.secondary)
                            ScrollView(.horizontal, showsIndicators: false) {
                                HStack(spacing: 12) {
                                    ForEach(continueWatchingChannels) { channel in
                                        let progress = watchProgress[channel.id]
                                        VStack(alignment: .leading, spacing: 8) {
                                            Text(channel.name)
                                                .font(.headline)
                                                .lineLimit(2)
                                            if let progress, progress.duration > 0 {
                                                ProgressView(value: min(progress.position / progress.duration, 1))
                                                Text("\(Int((progress.position / progress.duration * 100).rounded()))% watched")
                                                    .font(.caption)
                                                    .foregroundStyle(.secondary)
                                            }
                                            Button(DriftUILanguage.text("continue")) { selectedChannel = channel }
                                                .buttonStyle(.borderedProminent)
                                        }
                                        .padding(12)
                                        .frame(width: 210, alignment: .leading)
                                        .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 12))
                                    }
                                }
                            }
                        }
                    }

                    if filteredChannels.isEmpty {
                        ContentUnavailableView(
                            searchText.isEmpty ? DriftUILanguage.text("emptyCatalogueIos") : DriftUILanguage.text("noResultsIos"),
                            systemImage: "magnifyingglass",
                            description: Text(searchText.isEmpty ? DriftUILanguage.text("connectOrFilter") : DriftUILanguage.text("trySearch"))
                        )
                    }
                    List(filteredChannels) { channel in
                        HStack(spacing: 12) {
                            Button {
                                if catalogueMode == "Series" {
                                    selectedSeries = XtreamSeriesItem(id: channel.id, name: channel.name, groupTitle: channel.groupTitle, logoURL: channel.logoURL)
                                } else if channel.streamURL != nil {
                                    selectedChannel = channel
                                }
                            } label: {
                                HStack(alignment: .top, spacing: 10) {
                                    if let logoURL = channel.logoURL {
                                        AsyncImage(url: logoURL) { image in
                                            image.resizable().scaledToFit()
                                        } placeholder: {
                                            Color.clear
                                        }
                                        .frame(width: 36, height: 36)
                                    }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(channel.name)
                                        .foregroundStyle(.primary)
                                    if let group = channel.groupTitle, !group.isEmpty {
                                        Text(group)
                                            .font(.caption)
                                            .foregroundStyle(.secondary)
                                    }
                                    if let epgID = channel.epgChannelId, let schedule = epgByChannelID[epgID] {
                                        TimelineView(.periodic(from: .now, by: 60)) { timeline in
                                            let now = timeline.date
                                            let current = schedule.first { $0.start <= now && $0.stop > now }
                                            let next = schedule.filter { $0.start > now }.min { $0.start < $1.start }
                                            VStack(alignment: .leading, spacing: 3) {
                                                if let current {
                                                    Text("\(DriftUILanguage.text("nowPrefix")) · \(current.title)")
                                                        .foregroundStyle(.orange)
                                                        .lineLimit(1)
                                                    if let description = current.description, !description.isEmpty {
                                                        Text(description)
                                                            .foregroundStyle(.secondary)
                                                            .lineLimit(2)
                                                    }
                                                }
                                                if let next {
                                                    Text("\(DriftUILanguage.text("nextPrefix")) · \(next.title)")
                                                        .foregroundStyle(.secondary)
                                                        .lineLimit(1)
                                                }
                                            }
                                            .font(.caption)
                                        }
                                    }
                                }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(.vertical, 4)
                            }
                            .disabled(catalogueMode != "Series" && channel.streamURL == nil)

                            if channel.epgChannelId != nil {
                                Button {
                                    selectedGuideChannel = channel
                                } label: {
                                    Image(systemName: "calendar")
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel(DriftUILanguage.text("guide"))
                            }
                            Button {
                                toggleFavorite(channel.id)
                            } label: {
                                Image(systemName: favoriteIDs.contains(channel.id) ? "star.fill" : "star")
                                    .foregroundStyle(favoriteIDs.contains(channel.id) ? .orange : .secondary)
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(favoriteIDs.contains(channel.id) ? DriftUILanguage.text("removeFavourite") : DriftUILanguage.text("addFavourite"))
                        }
                        .listRowBackground(Color.white.opacity(0.04))
                    }
                    .listStyle(.plain)
                } else {
                    ContentUnavailableView(
                        DriftUILanguage.text("connectPlaylist"),
                        systemImage: "play.rectangle.on.rectangle",
                        description: Text(DriftUILanguage.text("playerOnlyIos"))
                    )
                    .frame(maxHeight: .infinity)
                }
            }
            }
            }
            .padding()
            .background(Color(red: 0.02, green: 0.03, blue: 0.09))
            .navigationTitle("")
            .navigationBarHidden(true)
            .fileImporter(
                isPresented: $showPlaylistFileImporter,
                allowedContentTypes: [
                    .plainText,
                    .data,
                    UTType(filenameExtension: "m3u") ?? .plainText,
                    UTType(filenameExtension: "m3u8") ?? .plainText
                ],
                allowsMultipleSelection: false
            ) { result in
                switch result {
                case .success(let urls):
                    guard let selected = urls.first else { return }
                    importPlaylistFile(from: selected)
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
            .task {
                #if DEBUG
                if ProcessInfo.processInfo.arguments.contains("--ui-testing-seed-playlist"),
                   savedPlaylists.isEmpty,
                   let seeded = IOSPlaylistStore.seedForUITesting() {
                    savedPlaylists = IOSPlaylistStore.load()
                    activePlaylistID = seeded.id
                }
                #endif
                guard channels.isEmpty else { return }
                if !savedPlaylists.isEmpty {
                    let active = savedPlaylists.first(where: { $0.id == activePlaylistID }) ?? savedPlaylists[0]
                    activePlaylistID = active.id
                    IOSPlaylistStore.setActiveID(active.id)
                    let configuration = IOSPlaylistStore.configuration(for: active.id)
                    sourceType = active.sourceType
                    playlistURL = configuration.playlistURL
                    localPlaylistFileName = configuration.localFileName
                    playlistXMLTVURL = configuration.xmltvURL
                    xtreamServer = configuration.xtreamServer
                    xtreamUsername = configuration.xtreamUsername
                    xtreamPassword = configuration.xtreamPassword
                }
                if sourceType == "M3UFile", !localPlaylistFileName.isEmpty {
                    await loadPlaylist()
                } else if sourceType == "M3U", !playlistURL.isEmpty {
                    await loadPlaylist()
                } else if sourceType == "Xtream",
                          !xtreamServer.isEmpty, !xtreamUsername.isEmpty, !xtreamPassword.isEmpty {
                    await connectXtream()
                } else if !playlistURL.isEmpty {
                    sourceType = "M3U"
                    await loadPlaylist()
                } else if !xtreamServer.isEmpty && !xtreamUsername.isEmpty && !xtreamPassword.isEmpty {
                    sourceType = "Xtream"
                    await connectXtream()
                }
            }
            .task(id: searchText) {
                let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                guard query.count >= 2 else { return }
                try? await Task.sleep(nanoseconds: 700_000_000)
                guard !Task.isCancelled else { return }
                recentSearches = IOSRecentSearchStore.push(query, profileID: activeProfileID)
            }
            .onChange(of: selectedPlaylistType) { _, _ in
                selectedGroup = "All"
            }
            .onChange(of: activeProfileID) { _, newProfileID in
                IOSProfileStore.saveActiveProfileID(newProfileID)
                favoriteIDs = IOSProfileStore.loadFavoriteIDs(profileID: newProfileID)
                watchProgress = WatchProgressStore.load(profileID: newProfileID)
                recentSearches = IOSRecentSearchStore.load(profileID: newProfileID)
                recentWatchEntries = IOSRecentWatchStore.load(profileID: newProfileID)
                searchText = ""
                selectedGroup = "All"
                favoritesOnly = false
            }
            .alert(kidsPINMode == .setup ? DriftUILanguage.text("setKidsPin") : DriftUILanguage.text("enterKidsPin"), isPresented: $showKidsPINPrompt) {
                SecureField("PIN", text: $kidsPINValue)
                    .keyboardType(.numberPad)
                if kidsPINMode == .setup {
                    SecureField(DriftUILanguage.text("confirmPin"), text: $kidsPINConfirmation)
                        .keyboardType(.numberPad)
                }
                Button(DriftUILanguage.text("cancel"), role: .cancel) {
                    kidsPINValue = ""
                    kidsPINConfirmation = ""
                    pendingProfileID = nil
                    pendingDeleteProfile = false
                }
                Button(kidsPINMode == .setup ? DriftUILanguage.text("savePin") : DriftUILanguage.text("unlock")) { submitKidsPIN() }
            } message: {
                Text(kidsPINMode == .setup
                     ? DriftUILanguage.text("pinKeychainHint")
                     : DriftUILanguage.text("kidsStayOn"))
            }
            .alert(DriftUILanguage.text("createProfile"), isPresented: $showCreateProfile) {
                TextField(DriftUILanguage.text("profileName"), text: $newProfileName)
                    .accessibilityIdentifier("profile.create.name")
                Button(DriftUILanguage.text("cancel"), role: .cancel) { }
                Button(DriftUILanguage.text("create")) { createProfile() }
            } message: {
                Text(DriftUILanguage.text("profileStorageHint"))
            }
            .alert(DriftUILanguage.text("renameProfileTitle"), isPresented: $showRenameProfile) {
                TextField(DriftUILanguage.text("profileName"), text: $renameProfileName)
                Button(DriftUILanguage.text("cancel"), role: .cancel) { }
                Button(DriftUILanguage.text("save")) { renameActiveProfile() }
            } message: {
                Text(DriftUILanguage.text("chooseProfileName"))
            }
            .confirmationDialog(
                DriftUILanguage.format("deleteNamedProfile", activeProfileName),
                isPresented: $showDeleteProfileConfirmation,
                titleVisibility: .visible
            ) {
                Button(DriftUILanguage.text("deleteProfileData"), role: .destructive) {
                    deleteActiveProfile()
                }
            } message: {
                Text(DriftUILanguage.text("deleteProfileBody"))
            }
            .alert(DriftUILanguage.text("renamePlaylistTitle"), isPresented: $showRenamePlaylist) {
                TextField(DriftUILanguage.text("playlistName"), text: $renamePlaylistName)
                Button(DriftUILanguage.text("cancel"), role: .cancel) { }
                Button(DriftUILanguage.text("save")) { renameActivePlaylist() }
            } message: {
                Text(DriftUILanguage.text("choosePlaylistName"))
            }
            .confirmationDialog(
                DriftUILanguage.format("deleteNamedPlaylist", activePlaylistName),
                isPresented: $showDeletePlaylistConfirmation,
                titleVisibility: .visible
            ) {
                Button(DriftUILanguage.text("deletePlaylist"), role: .destructive) {
                    deleteActivePlaylist()
                }
            } message: {
                Text(DriftUILanguage.text("deletePlaylistBody"))
            }
            .fullScreenCover(item: $selectedChannel, onDismiss: { playerResumeOverride = nil }) { channel in
                if !licensing.playbackAllowed {
                    IOSPremiumActivationView()
                } else if let url = channel.streamURL {
                    PlayerSheet(
                        url: url,
                        title: channel.name,
                        id: channel.id,
                        resumePosition: playerResumeOverride ?? watchProgress[channel.id]?.position ?? 0,
                        onProgress: recordProgress,
                        onStarted: { recordRecentlyWatched(channel.id) },
                        isFavorite: favoriteIDs.contains(channel.id),
                        onToggleFavorite: { toggleFavorite(channel.id) },
                        isLive: channel.contentType == "TV"
                    )
                }
            }
            .fullScreenCover(item: $selectedMovie) { movie in
                IOSMovieDetailsView(
                    title: movie.name,
                    category: movie.groupTitle ?? "Movies",
                    logoURL: movie.logoURL,
                    plot: movieDetailsPlot,
                    trailerURL: movieDetailsTrailerURL ?? movie.trailerURL,
                    progressFraction: {
                        guard let progress = watchProgress[movie.id], progress.duration > 0 else { return nil }
                        return progress.position / progress.duration
                    }(),
                    isFavorite: favoriteIDs.contains(movie.id),
                    onContinue: {
                        playerResumeOverride = nil
                        selectedMovie = nil
                        selectedChannel = movie
                    },
                    onPlayBeginning: {
                        playerResumeOverride = 0
                        selectedMovie = nil
                        selectedChannel = movie
                    },
                    onTrailer: {
                        if let url = movieDetailsTrailerURL ?? movie.trailerURL {
                            UIApplication.shared.open(url)
                        }
                    },
                    onFavourite: { toggleFavorite(movie.id) },
                    onBack: { selectedMovie = nil }
                )
                .task(id: movie.id) {
                    await loadMovieDetails(movie)
                }
            }
            .sheet(item: $selectedSeries, onDismiss: { resumeEpisodeID = nil }) { series in
                SeriesEpisodesSheet(
                    series: series,
                    service: makeXtreamService(),
                    watchProgress: watchProgress,
                    resumeEpisodeID: resumeEpisodeID,
                    onProgress: recordProgress,
                    onRecentWatch: recordRecentlyWatched
                )
            }
            .sheet(isPresented: $showHelp) {
                NavigationStack {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 12) {
                            Text(DriftUILanguage.text("helpBody"))
                            Text("Device ID \(licensing.deviceCode)")
                            Text("MAC: \(licensing.appMAC)")
                            Text(DriftDeviceIdentity.hardwareUnavailableDetail)
                                .foregroundStyle(.secondary)
                        }
                        .padding()
                    }
                    .navigationTitle(DriftUILanguage.text("help"))
                    .toolbar { Button(DriftUILanguage.text("done")) { showHelp = false } }
                }
            }
            .sheet(item: $selectedGuideChannel) { channel in
                NavigationStack {
                    List(epgByChannelID[channel.epgChannelId ?? ""] ?? []) { programme in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(programme.title).font(.headline)
                            Text("\(programme.start.formatted(date: .omitted, time: .shortened)) – \(programme.stop.formatted(date: .omitted, time: .shortened))")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if let description = programme.description, !description.isEmpty {
                                Text(description).font(.subheadline)
                            }
                        }
                    }
                    .navigationTitle(channel.name)
                    .toolbar { Button(DriftUILanguage.text("done")) { selectedGuideChannel = nil } }
                }
            }
            .fileImporter(isPresented: $showSourceImporter, allowedContentTypes: [.json]) { result in
                switch result {
                case .success(let url):
                    importSavedSources(from: url)
                case .failure(let error):
                    errorMessage = error.localizedDescription
                }
            }
            .sheet(isPresented: $showSourceExporter) {
                NavigationStack {
                    ScrollView {
                        Text(exportedBackup)
                            .font(.footnote.monospaced())
                            .textSelection(.enabled)
                            .padding()
                    }
                    .navigationTitle(DriftUILanguage.text("backupTitle"))
                    .toolbar { Button(DriftUILanguage.text("done")) { showSourceExporter = false } }
                }
            }
            .sheet(isPresented: $showPremiumActivation) {
                IOSPremiumActivationView()
            }
            .task(id: autoRefreshEnabled) {
                guard autoRefreshEnabled else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: 6 * 60 * 60 * 1_000_000_000)
                    guard autoRefreshEnabled, !channels.isEmpty else { continue }
                    if sourceType == "Xtream" { await connectXtream() }
                    else { await loadPlaylist() }
                }
            }
        }
        if showLanguageSheet {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 10) {
                Text("Change the language").font(.title3.bold())
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                    ForEach(DriftUILanguage.choices, id: \.0) { choice in
                        Button {
                            uiLanguage = choice.0
                            DriftUILanguage.set(choice.0)
                            showLanguageSheet = false
                        } label: {
                            Text("\(choice.1)  \(choice.0.uppercased())")
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 10)
                                .background(uiLanguage == choice.0 ? Color(red: 0.35, green: 0.84, blue: 0.90) : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
                                .foregroundStyle(uiLanguage == choice.0 ? Color.black : Color.white)
                                .contentShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
                Button {
                    showLanguageSheet = false
                } label: {
                    Text(DriftUILanguage.text("close"))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
            .padding(22)
            .frame(width: 520)
            .background(Color(red: 0.10, green: 0.13, blue: 0.22), in: RoundedRectangle(cornerRadius: 18))
            .foregroundStyle(.white)
        }
        if showExitConfirm {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 16) {
                Text("Do you want to exit the application?").font(.title3.bold())
                HStack(spacing: 16) {
                    Button("Stay") { showExitConfirm = false }
                        .frame(minWidth: 120, minHeight: 44)
                    Button("Exit the application") {
                        previewPlayer.pause()
                        showHome = true
                        showExitConfirm = false
                    }
                        .frame(minWidth: 180, minHeight: 44)
                }
                Text("Device ID \(licensing.deviceCode)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Text("MAC: \(licensing.appMAC)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(28)
            .background(Color(red: 0.10, green: 0.13, blue: 0.22), in: RoundedRectangle(cornerRadius: 18))
            .foregroundStyle(.white)
        }
        if showSettingsModal {
            IOSSettingsModal(
                deviceCode: licensing.deviceCode,
                macAddress: licensing.appMAC,
                licenceStatus: licensing.status,
                playlistQR: iosQRImage(licensing.deviceCode),
                pinQR: iosQRImage("DRIFT PIN · \(licensing.deviceCode)"),
                autoRefreshEnabled: $autoRefreshEnabled,
                playLastChannel: $playLastChannel,
                searchWithinCategory: $searchWithinCategory,
                kidsModeOn: isKidsProfile,
                hasKidsPIN: IOSKidsModePINStore.hasPIN,
                profileName: activeProfileName,
                onKidsMode: { requestKidsModeToggle() },
                onKidsPIN: { beginKidsPINCheck(.setup) },
                onProfiles: { showCreateProfile = true },
                onLanguage: { showSettingsModal = false; showLanguageSheet = true },
                onPremium: { showSettingsModal = false; showPremiumActivation = true },
                onChangePlaylist: { showSettingsModal = false; showHome = false; showSourceSetup = true },
                onClose: {
                    UserDefaults.standard.set(autoRefreshEnabled, forKey: "drift.ios.autoRefresh")
                    UserDefaults.standard.set(playLastChannel, forKey: "drift.ios.playLastChannel")
                    UserDefaults.standard.set(searchWithinCategory, forKey: "drift.ios.searchWithinCategory")
                    showSettingsModal = false
                }
            )
        }
        }
    }

    private func exportSavedSources() {
        let records = savedPlaylists.compactMap { playlist -> DriftBackupSource? in
            let configuration = IOSPlaylistStore.configuration(for: playlist.id)
            if playlist.sourceType == "Xtream" {
                return DriftBackupSource(
                    name: playlist.name,
                    type: "xtream",
                    host: configuration.xtreamServer,
                    username: configuration.xtreamUsername,
                    xmltvUrl: configuration.xmltvURL
                )
            }
            guard !configuration.playlistURL.isEmpty else { return nil }
            return DriftBackupSource(
                name: playlist.name,
                type: "m3u",
                playlistUrl: configuration.playlistURL,
                xmltvUrl: configuration.xmltvURL
            )
        }
        exportedBackup = DriftSourceBackup.serialize(records)
        showSourceExporter = true
    }

    private func importSavedSources(from url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        guard let raw = try? String(contentsOf: url, encoding: .utf8) else {
            errorMessage = DriftUILanguage.text("backupUnreadable")
            return
        }
        let imported = DriftSourceBackup.parse(raw)
        guard !imported.isEmpty else {
            errorMessage = DriftUILanguage.text("backupInvalid")
            return
        }
        var added = 0
        for source in imported {
            guard savedPlaylists.count < IOSPlaylistStore.maximumPlaylists else { break }
            do {
                if source.type == "xtream" {
                    _ = try IOSPlaylistStore.save(
                        name: source.name,
                        existingID: nil,
                        sourceType: "Xtream",
                        configuration: IOSPlaylistConfiguration(
                            xmltvURL: source.xmltvUrl ?? "",
                            xtreamServer: source.host ?? "",
                            xtreamUsername: source.username ?? ""
                        )
                    )
                } else {
                    _ = try IOSPlaylistStore.save(
                        name: source.name,
                        existingID: nil,
                        sourceType: "M3U",
                        configuration: IOSPlaylistConfiguration(
                            playlistURL: source.playlistUrl ?? "",
                            xmltvURL: source.xmltvUrl ?? ""
                        )
                    )
                }
                added += 1
            } catch {
                errorMessage = error.localizedDescription
            }
        }
        savedPlaylists = IOSPlaylistStore.load()
        connectionStatus = DriftUILanguage.format("importedSources", added)
    }

    @MainActor
    private func testCurrentConnection() async {
        isTestingConnection = true
        connectionStatus = nil
        defer { isTestingConnection = false }
        do {
            if sourceType == "Xtream" {
                let service = try XtreamService(serverAddress: xtreamServer, username: xtreamUsername, password: xtreamPassword)
                let live = try await service.loadLiveCatalogue()
                connectionStatus = DriftUILanguage.format("connectionLive", live.count)
            } else if sourceType == "M3U" {
                guard let url = URL(string: playlistURL.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                    throw PlaylistLoadError.invalidURL
                }
                let (temporaryFile, response) = try await BoundedPlaylistDownloader.download(from: url)
                defer { try? FileManager.default.removeItem(at: temporaryFile) }
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                    throw PlaylistLoadError.invalidResponse
                }
                let text = try String(contentsOf: temporaryFile, encoding: .utf8)
                let count = M3uParser.shared.parse(content: text).count
                connectionStatus = count == 0
                    ? DriftUILanguage.text("playlistEmptyDownload")
                    : DriftUILanguage.format("connectionChannels", count)
            } else {
                connectionStatus = localPlaylistFileName.isEmpty
                    ? DriftUILanguage.text("chooseLocalFirst")
                    : DriftUILanguage.format("localReady", localPlaylistFileName)
            }
        } catch {
            connectionStatus = error.localizedDescription
        }
    }

    @MainActor
    private func cancelLoading() {
        loadGeneration += 1
        isLoading = false
        loadingFraction = nil
    }

    @MainActor
    private func beginLoad(detail: String) -> Int {
        loadGeneration += 1
        loadingDetail = detail
        loadingFraction = nil
        isLoading = true
        return loadGeneration
    }

    @MainActor
    private func finishLoad(_ generation: Int) {
        if generation == loadGeneration {
            isLoading = false
            loadingFraction = nil
        }
    }

    @MainActor
    private func connectXtream() async {
        let generation = beginLoad(detail: "Downloading the list …")
        errorMessage = nil
        defer { finishLoad(generation) }

        do {
            let service = try XtreamService(
                serverAddress: xtreamServer,
                username: xtreamUsername,
                password: xtreamPassword
            )
            loadingDetail = "Reading the list …"
            let result = try await service.loadLiveCatalogue()
            guard generation == loadGeneration else { return }
            loadingDetail = "Organising the list…"
            catalogueMode = "Live"
            sourceType = "Xtream"
            _ = KeychainStore.save("Xtream", account: "active-source-type")
            replaceChannels(ofType: "TV", with: result.map { item in
                PlaylistChannel(
                    id: item.id,
                    name: item.name,
                    groupTitle: item.groupTitle,
                    epgChannelId: item.epgChannelId,
                    streamURL: item.streamURL,
                    contentType: "TV",
                    logoURL: item.logoURL
                )
            })
            searchText = ""
            selectedGroup = "All"
            let saved = KeychainStore.save(xtreamServer, account: "xtream-server") &&
                KeychainStore.save(xtreamUsername, account: "xtream-username") &&
                KeychainStore.save(xtreamPassword, account: "xtream-password")
            if !saved {
                errorMessage = DriftUILanguage.text("xtreamSaveFailed")
            }
            persistCurrentPlaylist()
            await loadXtreamEPG()
            resumeLastPlayedChannelIfNeeded()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadXtreamMovies() async {
        let generation = beginLoad(detail: "Downloading the list …")
        errorMessage = nil
        defer { finishLoad(generation) }

        do {
            let service = try XtreamService(
                serverAddress: xtreamServer,
                username: xtreamUsername,
                password: xtreamPassword
            )
            loadingDetail = "Reading the list …"
            let movies = try await service.loadVodCatalogue()
            guard generation == loadGeneration else { return }
            loadingDetail = "Organising the list…"
            sourceType = "Xtream"
            _ = KeychainStore.save("Xtream", account: "active-source-type")
            replaceChannels(ofType: "MOVIE", with: movies.map { item in
                PlaylistChannel(
                    id: "xt-movie:\(item.id)",
                    name: item.name,
                    groupTitle: item.groupTitle,
                    epgChannelId: nil,
                    streamURL: item.streamURL,
                    contentType: "MOVIE",
                    logoURL: item.logoURL
                )
            })
            catalogueMode = "Movies"
            searchText = ""
            selectedGroup = "All"
            let saved = KeychainStore.save(xtreamServer, account: "xtream-server") &&
                KeychainStore.save(xtreamUsername, account: "xtream-username") &&
                KeychainStore.save(xtreamPassword, account: "xtream-password")
            if !saved {
                errorMessage = DriftUILanguage.text("moviesSaveFailed")
            }
            persistCurrentPlaylist()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func makeXtreamService() -> XtreamService? {
        try? XtreamService(serverAddress: xtreamServer, username: xtreamUsername, password: xtreamPassword)
    }

    @MainActor
    private func loadMovieDetails(_ movie: PlaylistChannel) async {
        movieDetailsPlot = nil
        movieDetailsTrailerURL = movie.trailerURL
        guard movie.id.hasPrefix("xt-movie:"),
              let service = makeXtreamService() else { return }
        let streamID = String(movie.id.dropFirst("xt-movie:".count))
        guard !streamID.isEmpty else { return }
        do {
            let info = try await service.loadVodInfo(streamID: streamID)
            guard selectedMovie?.id == movie.id else { return }
            movieDetailsPlot = info.plot
            movieDetailsTrailerURL = info.trailerURL ?? movie.trailerURL
        } catch {
            movieDetailsTrailerURL = movie.trailerURL
        }
    }

    @MainActor
    private func loadXtreamSeries() async {
        let generation = beginLoad(detail: "Downloading the list …")
        errorMessage = nil
        defer { finishLoad(generation) }

        do {
            let service = try XtreamService(
                serverAddress: xtreamServer,
                username: xtreamUsername,
                password: xtreamPassword
            )
            loadingDetail = "Reading the list …"
            let series = try await service.loadSeriesCatalogue()
            guard generation == loadGeneration else { return }
            loadingDetail = "Organising the list…"
            sourceType = "Xtream"
            _ = KeychainStore.save("Xtream", account: "active-source-type")
            replaceChannels(ofType: "SERIES", with: series.map { item in
                PlaylistChannel(
                    id: "xt-series:\(item.id)",
                    name: item.name,
                    groupTitle: item.groupTitle,
                    epgChannelId: nil,
                    streamURL: nil,
                    contentType: "SERIES",
                    logoURL: item.logoURL
                )
            })
            catalogueMode = "Series"
            searchText = ""
            selectedGroup = "All"
            let saved = KeychainStore.save(xtreamServer, account: "xtream-server") &&
                KeychainStore.save(xtreamUsername, account: "xtream-username") &&
                KeychainStore.save(xtreamPassword, account: "xtream-password")
            if !saved {
                errorMessage = DriftUILanguage.text("seriesSaveFailed")
            }
            persistCurrentPlaylist()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func refreshTVGuide() async {
        if sourceType == "Xtream" {
            await loadXtreamEPG()
        } else {
            await loadPlaylistEPG()
        }
    }

    @MainActor
    private func loadPlaylistEPG() async {
        let trimmedURL = playlistXMLTVURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let url = ProviderURLValidator.httpURL(trimmedURL) else {
            epgRefreshError = DriftUILanguage.text("invalidXmltvUrl")
            return
        }
        let channelIDs = Set(channels.compactMap { $0.epgChannelId?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty })
        guard !channelIDs.isEmpty else {
            epgRefreshError = DriftUILanguage.text("noTvgIds")
            return
        }
        isLoadingEPG = true
        epgRefreshError = nil
        defer { isLoadingEPG = false }

        do {
            let result = try await XMLTVFeedService.load(from: url, channelIDs: channelIDs)
            epgByChannelID = result
            if result.isEmpty {
                epgRefreshError = DriftUILanguage.text("noMatchingGuide")
            }
        } catch {
            epgRefreshError = error.localizedDescription
        }
    }

    @MainActor
    private func loadXtreamEPG() async {
        let channelIDs = Set(channels.compactMap { $0.epgChannelId?.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty })
        guard !channelIDs.isEmpty else {
            epgRefreshError = DriftUILanguage.text("noEpgIds")
            return
        }
        isLoadingEPG = true
        epgRefreshError = nil
        defer { isLoadingEPG = false }

        do {
            let service = try XtreamService(
                serverAddress: xtreamServer,
                username: xtreamUsername,
                password: xtreamPassword
            )
            let result = try await service.loadXmltv(for: channelIDs)
            epgByChannelID = result
            if result.isEmpty {
                epgRefreshError = DriftUILanguage.text("noMatchingGuide")
            }
        } catch {
            epgRefreshError = error.localizedDescription
        }
    }

    private func createProfile() {
        let name = newProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            errorMessage = DriftUILanguage.text("enterProfileName")
            return
        }
        guard name.count <= 24 else {
            errorMessage = DriftUILanguage.text("profileNameLimit")
            return
        }
        guard profiles.count < 8 else {
            errorMessage = DriftUILanguage.text("profileLimitDevice")
            return
        }
        guard !profiles.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else {
            errorMessage = DriftUILanguage.text("profileNameExists")
            return
        }
        let profile = IOSProfile(id: UUID().uuidString, name: name)
        profiles.append(profile)
        IOSProfileStore.saveProfiles(profiles)
        activateProfile(profile.id)
        newProfileName = ""
    }

    private func renameActiveProfile() {
        let name = renameProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else {
            errorMessage = DriftUILanguage.text("enterProfileName")
            return
        }
        guard name.count <= 24 else {
            errorMessage = DriftUILanguage.text("profileNameLimit")
            return
        }
        guard !profiles.contains(where: {
            $0.id != activeProfileID && $0.name.caseInsensitiveCompare(name) == .orderedSame
        }) else {
            errorMessage = DriftUILanguage.text("profileNameExists")
            return
        }
        guard let index = profiles.firstIndex(where: { $0.id == activeProfileID }) else { return }
        profiles[index].name = name
        IOSProfileStore.saveProfiles(profiles)
        renameProfileName = ""
    }

    private func deleteActiveProfile() {
        guard activeProfileID != IOSProfileStore.defaultProfile.id else { return }
        let deletedID = activeProfileID
        profiles.removeAll { $0.id == deletedID }
        IOSProfileStore.saveProfiles(profiles)
        IOSProfileStore.deleteProfileData(profileID: deletedID)
        WatchProgressStore.delete(profileID: deletedID)
        IOSRecentWatchStore.delete(profileID: deletedID)
        kidsProfileIDs = IOSProfileStore.loadKidsProfileIDs()
        activateProfile(IOSProfileStore.defaultProfile.id)
    }

    private func toggleFavorite(_ id: String) {
        if favoriteIDs.contains(id) {
            favoriteIDs.remove(id)
        } else {
            favoriteIDs.insert(id)
        }
        IOSProfileStore.saveFavoriteIDs(favoriteIDs, profileID: activeProfileID)
    }

    @MainActor
    private func importPlaylistFile(from selectedURL: URL) {
        Task {
            let generation = beginLoad(detail: "Reading the list …")
            errorMessage = nil
            do {
                // Playlist files can be large. Keep document-provider reads, UTF-8
                // validation, parsing and the app-private copy off the main thread.
                let fileName = try await Task.detached(priority: .userInitiated) {
                    let hasAccess = selectedURL.startAccessingSecurityScopedResource()
                    defer { if hasAccess { selectedURL.stopAccessingSecurityScopedResource() } }

                    let values = try selectedURL.resourceValues(forKeys: [.fileSizeKey])
                    guard (values.fileSize ?? 0) <= 50 * 1024 * 1024 else {
                        throw PlaylistLoadError.fileTooLarge
                    }
                    let data = try Data(contentsOf: selectedURL)
                    guard data.count <= 50 * 1024 * 1024,
                          let text = String(data: data, encoding: .utf8) else {
                        throw PlaylistLoadError.invalidFile
                    }
                    let normalizedText = text.replacingOccurrences(of: "\u{FEFF}", with: "")
                    guard normalizedText.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("#EXTM3U") else {
                        throw PlaylistLoadError.invalidFile
                    }
                    guard !M3uParser.shared.parse(content: normalizedText).isEmpty else {
                        throw PlaylistLoadError.emptyPlaylist
                    }

                    let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                    let directory = documents.appendingPathComponent("playlist-imports", isDirectory: true)
                    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                    let fileName = UUID().uuidString.lowercased() + ".m3u8"
                    let destination = directory.appendingPathComponent(fileName)
                    try data.write(to: destination, options: .atomic)
                    return fileName
                }.value

                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let importedURL = documents.appendingPathComponent("playlist-imports", isDirectory: true)
                    .appendingPathComponent(fileName)
                guard KeychainStore.save(fileName, account: "active-playlist-file") else {
                    try? FileManager.default.removeItem(at: importedURL)
                    throw PlaylistLoadError.secureSaveFailed
                }
                guard KeychainStore.save("M3UFile", account: "active-source-type") else {
                    KeychainStore.delete(account: "active-playlist-file")
                    try? FileManager.default.removeItem(at: importedURL)
                    throw PlaylistLoadError.secureSaveFailed
                }
                localPlaylistFileName = fileName
                sourceType = "M3UFile"
                finishLoad(generation)
                await loadPlaylist()
            } catch {
                finishLoad(generation)
                errorMessage = error.localizedDescription
            }
        }
    }

    @MainActor
    private func loadPlaylist() async {
        let isLocalFile = sourceType == "M3UFile"
        let trimmed = playlistURL.trimmingCharacters(in: .whitespacesAndNewlines)
        if !isLocalFile {
            guard ProviderURLValidator.httpURL(trimmed) != nil else {
                errorMessage = DriftUILanguage.text("invalidPlaylistUrl")
                return
            }
        }

        let generation = beginLoad(detail: "Downloading the list …")
        errorMessage = nil
        defer { finishLoad(generation) }

        do {
            let data: Data
            if isLocalFile {
                loadingDetail = "Reading the list …"
                loadingFraction = nil
                guard !localPlaylistFileName.isEmpty else { throw PlaylistLoadError.missingLocalFile }
                let documents = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
                let fileURL = documents.appendingPathComponent("playlist-imports", isDirectory: true)
                    .appendingPathComponent(localPlaylistFileName)
                guard FileManager.default.fileExists(atPath: fileURL.path) else {
                    throw PlaylistLoadError.missingLocalFile
                }
                let fileSize = try FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? NSNumber
                guard let fileSize else { throw PlaylistLoadError.fileTooLarge }
                try PlaylistLoadLimits.validateSize(fileSize.intValue)
                // Avoid blocking the main actor while reading an imported playlist.
                data = try await Task.detached(priority: .userInitiated) {
                    try Data(contentsOf: fileURL, options: .mappedIfSafe)
                }.value
            } else {
                guard let url = URL(string: trimmed) else { throw PlaylistLoadError.invalidURL }
                // Stream to a temporary file with a hard transfer-time byte ceiling.
                let (temporaryFile, response) = try await BoundedPlaylistDownloader.download(from: url) { received, expected in
                    Task { @MainActor in
                        guard generation == self.loadGeneration else { return }
                        if expected > 0 {
                            self.loadingFraction = min(0.99, Double(received) / Double(expected))
                            self.loadingDetail = "Downloading the list … \(Int((self.loadingFraction ?? 0) * 100))%"
                        } else {
                            self.loadingFraction = nil
                            self.loadingDetail = "Downloading the list … \(received / 1024) KB"
                        }
                    }
                }
                defer { try? FileManager.default.removeItem(at: temporaryFile) }
                guard generation == loadGeneration else { return }
                guard let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode) else {
                    throw PlaylistLoadError.invalidResponse
                }
                let fileSize = try FileManager.default.attributesOfItem(atPath: temporaryFile.path)[.size] as? NSNumber
                guard let fileSize else { throw PlaylistLoadError.fileTooLarge }
                try PlaylistLoadLimits.validateSize(fileSize.intValue)
                data = try Data(contentsOf: temporaryFile, options: .mappedIfSafe)
            }
            guard let text = String(data: data, encoding: .utf8) else {
                throw PlaylistLoadError.invalidEncoding
            }

            loadingDetail = "Reading the list …"
            loadingFraction = nil
            // Parse and map large catalogues away from the main actor to keep navigation responsive.
            let mapped = await Task.detached(priority: .userInitiated) {
                M3uParser.shared.parse(content: text).map { item in
                    PlaylistChannel(
                        id: item.id,
                        name: item.name,
                        groupTitle: item.groupTitle,
                        epgChannelId: item.epgChannelId,
                        streamURL: item.streamUrl.flatMap { URL(string: $0) },
                        contentType: item.type.name,
                        logoURL: item.logoUrl.flatMap { URL(string: $0) }
                    )
                }
            }.value

            guard generation == loadGeneration else { return }
            guard !mapped.isEmpty else {
                throw PlaylistLoadError.emptyPlaylist
            }

            loadingDetail = "Organising the list…"
            channels = mapped
            catalogueMode = "Playlist"
            selectedPlaylistType = "All"
            sourceType = isLocalFile ? "M3UFile" : "M3U"
            _ = KeychainStore.save(sourceType, account: "active-source-type")
            selectedGroup = "All"
            searchText = ""
            if !isLocalFile {
                playlistURL = trimmed
                if !KeychainStore.save(trimmed, account: "active-playlist-url") {
                    errorMessage = DriftUILanguage.text("playlistUrlSaveFailed")
                }
            }
            let guideURL = playlistXMLTVURL.trimmingCharacters(in: .whitespacesAndNewlines)
            if guideURL.isEmpty {
                _ = KeychainStore.delete(account: "playlist-xmltv-url")
            } else if !KeychainStore.save(guideURL, account: "playlist-xmltv-url") {
                errorMessage = DriftUILanguage.text("xmltvSaveFailed")
            }
            epgByChannelID = [:]
            epgRefreshError = nil
            persistCurrentPlaylist()
            if !playlistXMLTVURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                await loadPlaylistEPG()
            }
            resumeLastPlayedChannelIfNeeded()
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func resumeLastPlayedChannelIfNeeded() {
        guard playLastChannel, let last = recentlyWatchedChannels.first, last.streamURL != nil else { return }
        previewChannelID = last.id
        if let url = last.streamURL {
            previewPlayer.replaceCurrentItem(with: AVPlayerItem(url: url))
        }
    }
}

private enum PlaylistLoadError: LocalizedError {
    case invalidURL
    case invalidResponse
    case invalidEncoding
    case invalidFile
    case fileTooLarge
    case missingLocalFile
    case secureSaveFailed
    case emptyPlaylist

    var errorDescription: String? {
        switch self {
        case .invalidURL: return DriftUILanguage.text("invalidPlaylistUrl")
        case .invalidResponse: return DriftUILanguage.text("badResponse")
        case .invalidEncoding: return DriftUILanguage.text("invalidUtf8Playlist")
        case .invalidFile: return DriftUILanguage.text("invalidM3uFile")
        case .fileTooLarge: return DriftUILanguage.text("playlistTooLarge50")
        case .missingLocalFile: return DriftUILanguage.text("missingLocalFile")
        case .secureSaveFailed: return DriftUILanguage.text("securePlaylistRefFailed")
        case .emptyPlaylist: return DriftUILanguage.text("emptyPlaylist")
        }
    }
}

private struct SeriesEpisodesSheet: View {
    let series: XtreamSeriesItem
    let service: XtreamService?
    let watchProgress: [String: PlaybackProgress]
    let resumeEpisodeID: String?
    let onProgress: (PlaybackProgress) -> Void
    let onRecentWatch: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var episodes: [XtreamEpisode] = []
    @State private var selectedEpisode: XtreamEpisode?
    @State private var pendingContinueEpisode: XtreamEpisode?
    @State private var playEpisodeFromBeginning = false
    @State private var isLoading = true
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            Group {
                if let selectedEpisode {
                    PlayerSheet(
                        url: selectedEpisode.streamURL,
                        title: selectedEpisode.name,
                        id: selectedEpisode.id,
                        resumePosition: playEpisodeFromBeginning ? 0 : (watchProgress[selectedEpisode.id]?.position ?? 0),
                        onProgress: onProgress,
                        onStarted: { onRecentWatch(series.id) },
                        seriesID: series.id,
                        seriesTitle: series.name,
                        season: selectedEpisode.season,
                        episodeNumber: selectedEpisode.episodeNumber
                    )
                } else if isLoading {
                    ProgressView(DriftUILanguage.text("loadingEpisodes"))
                } else if let errorMessage {
                    ContentUnavailableView(DriftUILanguage.text("unableEpisodes"), systemImage: "exclamationmark.triangle", description: Text(errorMessage))
                } else {
                    List(episodes) { episode in
                        Button {
                            if let progress = watchProgress[episode.id], progress.position > 0, progress.duration > 0, progress.position < progress.duration - 60 {
                                pendingContinueEpisode = episode
                            } else {
                                playEpisodeFromBeginning = false
                                selectedEpisode = episode
                            }
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(episode.name)
                                Text(String(format: DriftUILanguage.text("seasonEpisode"), episode.season, episode.episodeNumber))
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                if let progress = watchProgress[episode.id], progress.duration > 0 {
                                    Text("\(DriftUILanguage.text("continue")) · \(String(format: DriftUILanguage.text("watchedPercent"), Int((progress.position / progress.duration * 100).rounded())))")
                                        .font(.caption2)
                                        .foregroundStyle(.orange)
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle(series.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(selectedEpisode == nil ? DriftUILanguage.text("done") : DriftUILanguage.text("episodes")) {
                        if selectedEpisode != nil { selectedEpisode = nil } else { dismiss() }
                    }
                }
            }
            .task {
                guard let service else {
                    errorMessage = DriftUILanguage.text("xtreamDetailsInvalid")
                    isLoading = false
                    return
                }
                do {
                    episodes = try await service.loadEpisodes(seriesID: series.id)
                    if let resumeEpisodeID {
                        selectedEpisode = episodes.first { $0.id == resumeEpisodeID }
                    }
                } catch {
                    errorMessage = error.localizedDescription
                }
                isLoading = false
            }
            .confirmationDialog(
                "Continue watching?",
                isPresented: Binding(
                    get: { pendingContinueEpisode != nil },
                    set: { if !$0 { pendingContinueEpisode = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Continue") {
                    playEpisodeFromBeginning = false
                    selectedEpisode = pendingContinueEpisode
                    pendingContinueEpisode = nil
                }
                Button("Play from beginning") {
                    playEpisodeFromBeginning = true
                    selectedEpisode = pendingContinueEpisode
                    pendingContinueEpisode = nil
                }
                Button(DriftUILanguage.text("cancel"), role: .cancel) {
                    pendingContinueEpisode = nil
                }
            }
        }
    }
}

private struct NativePlayerSurface: UIViewRepresentable {
    let player: AVPlayer
    let gravity: AVLayerVideoGravity
    @Binding var pictureInPictureController: AVPictureInPictureController?

    func makeUIView(context: Context) -> PlayerSurfaceView {
        let view = PlayerSurfaceView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = gravity
        configurePictureInPicture(for: view)
        return view
    }

    func updateUIView(_ uiView: PlayerSurfaceView, context: Context) {
        uiView.playerLayer.player = player
        uiView.playerLayer.videoGravity = gravity
        if pictureInPictureController?.playerLayer !== uiView.playerLayer {
            configurePictureInPicture(for: uiView)
        }
    }

    private func configurePictureInPicture(for view: PlayerSurfaceView) {
        guard AVPictureInPictureController.isPictureInPictureSupported() else {
            pictureInPictureController = nil
            return
        }
        let controller = AVPictureInPictureController(playerLayer: view.playerLayer)
        controller?.canStartPictureInPictureAutomaticallyFromInline = true
        pictureInPictureController = controller
    }
}

private final class PlayerSurfaceView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}

private struct PlayerSheet: View {
    let url: URL
    let title: String
    let id: String
    let resumePosition: Double
    let onProgress: (PlaybackProgress) -> Void
    let onStarted: () -> Void
    var seriesID: String? = nil
    var seriesTitle: String? = nil
    var season: String? = nil
    var episodeNumber: String? = nil
    var isFavorite: Bool = false
    var onToggleFavorite: () -> Void = {}
    var isLive: Bool = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var player: AVPlayer?
    @State private var playbackError: String?
    @State private var retryCount = 0
    @State private var retryPosition = 0.0
    @State private var retryTask: Task<Void, Never>?
    @State private var retryResetTask: Task<Void, Never>?
    @State private var timeObserver: Any?
    @State private var position = 0.0
    @State private var lastProgressSaveAt = Date.distantPast
    @State private var duration = 0.0
    @State private var isPlaying = false
    @State private var hasReportedPlaybackStart = false
    @State private var isSeeking = false
    @State private var playbackRate = 1.0
    @State private var videoGravity = AVLayerVideoGravity.resizeAspect
    @State private var audioOptions: [AVMediaSelectionOption] = []
    @State private var subtitleOptions: [AVMediaSelectionOption] = []
    @State private var selectedAudioIndex = 0
    @State private var selectedSubtitleIndex: Int?
    @State private var pictureInPictureController: AVPictureInPictureController?
    @State private var showSubtitleImporter = false
    @State private var externalSubtitleCues: [DriftSubtitleParser.Cue] = []
    @State private var externalSubtitleText: String?

    private var isSeekable: Bool { duration.isFinite && duration > 0 }

    var body: some View {
        NavigationStack {
            Group {
                if let player {
                    NativePlayerSurface(
                        player: player,
                        gravity: videoGravity,
                        pictureInPictureController: $pictureInPictureController
                    )
                        .background(.black)
                        .overlay(alignment: .bottom) {
                            if let externalSubtitleText, !externalSubtitleText.isEmpty {
                                Text(externalSubtitleText)
                                    .font(.headline)
                                    .multilineTextAlignment(.center)
                                    .padding(8)
                                    .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 8))
                                    .padding(.bottom, 88)
                            }
                        }
                        .overlay(alignment: .top) {
                            HStack {
                                Text(title).font(.headline)
                                Spacer()
                                Text("PLAYING")
                                    .font(.caption.bold())
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.green.opacity(0.3), in: Capsule())
                            }
                            .padding(.horizontal, 72)
                            .padding(.top, 12)
                            .foregroundStyle(.white)
                        }
                        .overlay(alignment: .leading) {
                            VStack(spacing: 10) {
                                playerRailButton("arrow.uturn.backward", "Return") {
                                    saveCurrentProgress()
                                    player.pause()
                                    dismiss()
                                }
                                if isLive {
                                    playerRailButton("list.bullet", "Channels") {
                                        saveCurrentProgress()
                                        player.pause()
                                        dismiss()
                                    }
                                }
                                playerRailButton("heart", isFavorite ? "Favourites" : "Favourites") {
                                    onToggleFavorite()
                                }
                                playerRailButton("rectangle.arrowtriangle.2.inward", "Video size") {
                                    if videoGravity == .resizeAspect {
                                        videoGravity = .resizeAspectFill
                                    } else if videoGravity == .resizeAspectFill {
                                        videoGravity = .resize
                                    } else {
                                        videoGravity = .resizeAspect
                                    }
                                }
                                playerRailButton("captions.bubble", "Subtitles") { showSubtitleImporter = true }
                                playerRailButton("gobackward", "Replay") {
                                    player.seek(to: .zero)
                                    player.play()
                                }
                            }
                            .padding(10)
                            .background(.black.opacity(0.45), in: Capsule())
                            .padding(.leading, 12)
                        }
                        .overlay(alignment: .bottom) {
                            VStack(spacing: 12) {
                                if let playbackError {
                                    VStack(spacing: 10) {
                                        Text(playbackError)
                                            .font(.footnote)
                                            .multilineTextAlignment(.center)
                                        Button(DriftUILanguage.text("retry"), action: retryPlayback)
                                            .buttonStyle(.borderedProminent)
                                    }
                                    .padding()
                                    .frame(maxWidth: .infinity)
                                    .background(.ultraThinMaterial)
                                }

                                if isSeekable {
                                    VStack(spacing: 8) {
                                        Slider(
                                            value: $position,
                                            in: 0...max(duration, 1),
                                            onEditingChanged: { editing in
                                                isSeeking = editing
                                                if !editing {
                                                    player.seek(to: CMTime(seconds: position, preferredTimescale: 600))
                                                }
                                            }
                                        )
                                        .accessibilityLabel(DriftUILanguage.text("playbackPosition"))
                                        .accessibilityValue(clock(position))
                                        HStack {
                                            Text(clock(position))
                                            Spacer()
                                            Text("-" + clock(max(duration - position, 0)))
                                        }
                                        .font(.caption.monospacedDigit())
                                        HStack(spacing: 34) {
                                            Button { seek(by: -10) } label: {
                                                Image(systemName: "gobackward.10").font(.title2)
                                                    .frame(width: 44, height: 44)
                                                    .contentShape(Rectangle())
                                            }
                                            .accessibilityLabel(DriftUILanguage.text("rewind10"))
                                            transportButton(player)
                                            Button { seek(by: 30) } label: {
                                                Image(systemName: "goforward.30").font(.title2)
                                                    .frame(width: 44, height: 44)
                                                    .contentShape(Rectangle())
                                            }
                                            .accessibilityLabel(DriftUILanguage.text("forward30"))
                                        }
                                        .buttonStyle(.plain)
                                        .foregroundStyle(.white)
                                    }
                                    .padding(.horizontal, 18)
                                    .padding(.top, 14)
                                    .padding(.bottom, 18)
                                    .background(controlsGradient)
                                } else {
                                    HStack {
                                        transportButton(player)
                                    }
                                    .padding(.horizontal, 18)
                                    .padding(.vertical, 14)
                                    .background(controlsGradient)
                                }
                            }
                        }
                } else {
                    ProgressView()
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItemGroup(placement: .topBarLeading) {
                    if !audioOptions.isEmpty {
                        Menu {
                            ForEach(Array(audioOptions.enumerated()), id: \.offset) { index, option in
                                Button {
                                    selectAudio(index)
                                } label: {
                                    if index == selectedAudioIndex {
                                        Label(option.displayName, systemImage: "checkmark")
                                    } else {
                                        Text(option.displayName)
                                    }
                                }
                            }
                        } label: {
                            Image(systemName: "speaker.wave.2")
                        }
                        .accessibilityLabel(DriftUILanguage.text("audio"))
                    }
                    Button {
                        showSubtitleImporter = true
                    } label: {
                        Image(systemName: "captions.bubble.fill")
                    }
                    .accessibilityLabel(DriftUILanguage.text("subtitle"))
                    if !subtitleOptions.isEmpty {
                        Menu {
                            Button {
                                selectSubtitle(nil)
                            } label: {
                                if selectedSubtitleIndex == nil {
                                    Label(DriftUILanguage.text("off"), systemImage: "checkmark")
                                } else {
                                    Text(DriftUILanguage.text("off"))
                                }
                            }
                            ForEach(Array(subtitleOptions.enumerated()), id: \.offset) { index, option in
                                Button {
                                    selectSubtitle(index)
                                } label: {
                                    if selectedSubtitleIndex == index {
                                        Label(option.displayName, systemImage: "checkmark")
                                    } else {
                                        Text(option.displayName)
                                    }
                                }
                            }
                        } label: {
                            Image(systemName: "captions.bubble")
                        }
                        .accessibilityLabel(DriftUILanguage.text("subtitles"))
                    }
                }
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Menu {
                        Button(DriftUILanguage.text("fit")) { videoGravity = .resizeAspect }
                        Button(DriftUILanguage.text("fill")) { videoGravity = .resizeAspectFill }
                        Button(DriftUILanguage.text("stretch")) { videoGravity = .resize }
                    } label: {
                        Image(systemName: "aspectratio")
                    }
                    .accessibilityLabel(DriftUILanguage.text("aspect"))
                    if pictureInPictureController != nil {
                        Button {
                            if pictureInPictureController?.isPictureInPictureActive == true {
                                pictureInPictureController?.stopPictureInPicture()
                            } else {
                                pictureInPictureController?.startPictureInPicture()
                            }
                        } label: {
                            Image(systemName: "pip")
                        }
                        .accessibilityLabel(DriftUILanguage.text("pip"))
                    }
                    if isSeekable {
                        Menu {
                            ForEach([0.5, 0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                                Button(rateLabel(rate)) { setPlaybackRate(rate) }
                            }
                        } label: {
                            Text(rateLabel(playbackRate))
                                .font(.caption.weight(.semibold))
                        }
                        .accessibilityLabel(DriftUILanguage.text("speed"))
                    }
                    Button(DriftUILanguage.text("restart")) {
                        player?.seek(to: .zero)
                        player?.playImmediately(atRate: Float(playbackRate))
                    }
                    .accessibilityLabel(DriftUILanguage.text("restartPlayback"))
                    Button("Back / Menu") {
                        saveCurrentProgress()
                        player?.pause()
                        dismiss()
                    }
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.failedToPlayToEndTimeNotification)) { notification in
            guard let item = notification.object as? AVPlayerItem,
                  item === player?.currentItem else { return }
            let error = item.error
            guard IOSPlaybackRetryPolicy.shouldRetry(error: error) else {
                playbackError = error?.localizedDescription ?? DriftUILanguage.text("playbackFailedCheck")
                return
            }
            scheduleAutoRetry(
                message: error?.localizedDescription ?? DriftUILanguage.text("playbackFailedCheck")
            )
        }
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.playbackStalledNotification)) { notification in
            guard let item = notification.object as? AVPlayerItem,
                  item === player?.currentItem else { return }
            scheduleAutoRetry(message: DriftUILanguage.text("streamStalled"))
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase != .active else { return }
            // Persist the latest position when iOS backgrounds or interrupts the app;
            // the sheet may remain presented, so onDisappear is not guaranteed here.
            saveCurrentProgress()
        }
        .fileImporter(isPresented: $showSubtitleImporter, allowedContentTypes: [.plainText, .data]) { result in
            if case .success(let url) = result {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                if let raw = try? String(contentsOf: url, encoding: .utf8) {
                    externalSubtitleCues = DriftSubtitleParser.parse(raw)
                }
            }
        }
        .onAppear { startPlayback(resetRetryBudget: true) }
        .onDisappear {
            retryTask?.cancel()
            retryTask = nil
            retryResetTask?.cancel()
            retryResetTask = nil
            saveCurrentProgress()
            pictureInPictureController?.stopPictureInPicture()
            pictureInPictureController = nil
            player?.pause()
            removeTimeObserver()
            player = nil
        }
    }

    private var controlsGradient: LinearGradient {
        LinearGradient(
            colors: [.clear, .black.opacity(0.86)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    @ViewBuilder
    private func playerRailButton(_ icon: String, _ tooltip: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title3)
                .frame(width: 44, height: 44)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .accessibilityLabel(tooltip)
    }

    private func transportButton(_ player: AVPlayer) -> some View {
        Button {
            if player.timeControlStatus == .playing {
                player.pause()
                isPlaying = false
            } else {
                player.playImmediately(atRate: Float(playbackRate))
                isPlaying = true
            }
        } label: {
            Image(systemName: isPlaying ? "pause.fill" : "play.fill")
                .font(.system(size: 30, weight: .semibold))
                .frame(width: 52, height: 52)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .foregroundStyle(.white)
        .accessibilityLabel(isPlaying ? "Pause" : "Play")
    }

    private func startPlayback(resetRetryBudget: Bool = false) {
        let configured = (Bundle.main.object(forInfoDictionaryKey: "DRIFT_SUPABASE_URL") as? String ?? "").hasPrefix("https://")
            && !((Bundle.main.object(forInfoDictionaryKey: "DRIFT_SUPABASE_URL") as? String ?? "").contains("YOUR_PROJECT_REF"))
            && !((Bundle.main.object(forInfoDictionaryKey: "DRIFT_SUPABASE_ANON_KEY") as? String ?? "").isEmpty)
        let storedActive: Bool? = UserDefaults.standard.object(forKey: "drift.entitlement.active") == nil
            ? nil
            : UserDefaults.standard.bool(forKey: "drift.entitlement.active")
        if !DriftEntitlementGate.playbackAllowed(
            licensingConfigured: configured,
            active: storedActive,
            expiresAt: DriftEntitlementGate.parseExpiry(UserDefaults.standard.string(forKey: "drift.entitlement.expiresAt"))
        ) {
            playbackError = "Your DRIFT trial or licence has ended. Activate Premium to play. Saved playlists stay on this device."
            isPlaying = false
            return
        }
        if resetRetryBudget {
            retryCount = 0
            retryTask?.cancel()
            retryTask = nil
            retryResetTask?.cancel()
            retryResetTask = nil
        }
        playbackError = nil
        removeTimeObserver()
        player?.pause()
        let instance = AVPlayer(url: url)
        player = instance
        duration = 0
        audioOptions = []
        subtitleOptions = []
        selectedAudioIndex = 0
        selectedSubtitleIndex = nil
        Task { await loadMediaOptions(for: instance.currentItem) }
        timeObserver = instance.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 1, preferredTimescale: 600),
            queue: .main
        ) { time in
            saveProgress(position: time.seconds)
            externalSubtitleText = DriftSubtitleParser.text(at: time.seconds, in: externalSubtitleCues)
            if isSeekable, time.seconds.isFinite, time.seconds >= 0 {
                retryPosition = time.seconds
                if !isSeeking { position = time.seconds }
            }
            let itemDuration = instance.currentItem?.duration.seconds ?? 0
            duration = itemDuration.isFinite && itemDuration > 0 ? itemDuration : 0
            isPlaying = instance.timeControlStatus == .playing
            if isPlaying {
                if !hasReportedPlaybackStart {
                    hasReportedPlaybackStart = true
                    onStarted()
                }
                retryTask?.cancel()
                retryTask = nil
                playbackError = nil
                // Do not reset the retry budget on the first brief playback tick:
                // a flaky stream can report "playing" just before stalling again.
                if retryCount > 0, retryResetTask == nil {
                    retryResetTask = Task { @MainActor in
                        do {
                            try await Task.sleep(nanoseconds: IOSPlaybackRetryPolicy.stablePlaybackResetNanoseconds)
                        } catch {
                            // A new stall, pause or player replacement cancelled this timer.
                            return
                        }
                        guard player === instance,
                              instance.timeControlStatus == .playing else {
                            retryResetTask = nil
                            return
                        }
                        retryCount = 0
                        retryResetTask = nil
                    }
                }
            } else if retryResetTask != nil {
                retryResetTask?.cancel()
                retryResetTask = nil
            }
        }
        let startPosition = retryPosition > 0 ? retryPosition : max(resumePosition, 0)
        position = startPosition
        if startPosition > 0 {
            instance.seek(to: CMTime(seconds: startPosition, preferredTimescale: 600)) { _ in
                instance.playImmediately(atRate: Float(playbackRate))
                isPlaying = true
            }
        } else {
            instance.playImmediately(atRate: Float(playbackRate))
            isPlaying = true
        }
    }

    @MainActor
    private func loadMediaOptions(for item: AVPlayerItem?) async {
        guard let item else { return }
        do {
            let audibleGroup = try await item.asset.loadMediaSelectionGroup(for: .audible)
            let legibleGroup = try await item.asset.loadMediaSelectionGroup(for: .legible)
            guard player?.currentItem === item else { return }
            if let group = audibleGroup {
                audioOptions = group.options
                if let selected = item.currentMediaSelection.selectedMediaOption(in: group),
                   let index = group.options.firstIndex(of: selected) {
                    selectedAudioIndex = index
                }
            }
            if let group = legibleGroup {
                subtitleOptions = group.options
                if let selected = item.currentMediaSelection.selectedMediaOption(in: group) {
                    selectedSubtitleIndex = group.options.firstIndex(of: selected)
                }
            }
        } catch {
            // Some live providers do not expose loadable media-selection metadata.
        }
    }

    private func selectAudio(_ index: Int) {
        guard let item = player?.currentItem,
              let group = item.asset.mediaSelectionGroup(forMediaCharacteristic: .audible),
              group.options.indices.contains(index) else { return }
        item.select(group.options[index], in: group)
        selectedAudioIndex = index
    }

    private func selectSubtitle(_ index: Int?) {
        guard let item = player?.currentItem,
              let group = item.asset.mediaSelectionGroup(forMediaCharacteristic: .legible) else { return }
        let option = index.flatMap { group.options.indices.contains($0) ? group.options[$0] : nil }
        item.select(option, in: group)
        selectedSubtitleIndex = index
    }

    private func setPlaybackRate(_ rate: Double) {
        playbackRate = rate
        if let player, player.timeControlStatus == .playing {
            player.rate = Float(rate)
        }
    }

    private func rateLabel(_ rate: Double) -> String {
        rate == 1 ? "1×" : String(format: "%.2g×", rate)
    }

    private func saveCurrentProgress() {
        guard let seconds = player?.currentTime().seconds else { return }
        saveProgress(position: seconds, force: true)
    }

    private func saveProgress(position: Double, force: Bool = false) {
        guard position.isFinite, position >= 0, isSeekable,
              let duration = player?.currentItem?.duration.seconds,
              duration.isFinite, duration > 0 else { return }
        let now = Date()
        // The player observer ticks every second. Persist periodically, but always
        // force a write when pausing or leaving playback to keep resume accurate.
        guard force || now.timeIntervalSince(lastProgressSaveAt) >= 10 else { return }
        lastProgressSaveAt = now
        let progress = PlaybackProgress(
            id: id,
            title: title,
            position: position,
            duration: duration,
            updatedAt: now,
            seriesID: seriesID,
            seriesTitle: seriesTitle,
            season: season,
            episodeNumber: episodeNumber
        )
        onProgress(progress)
    }

    private func removeTimeObserver() {
        if let timeObserver, let player {
            player.removeTimeObserver(timeObserver)
        }
        timeObserver = nil
    }

    private func seek(by seconds: Double) {
        guard let player, isSeekable else { return }
        let target = min(max(position + seconds, 0), duration)
        position = target
        player.seek(to: CMTime(seconds: target, preferredTimescale: 600))
    }

    private func clock(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "0:00" }
        let total = Int(seconds)
        return total >= 3600
            ? String(format: "%d:%02d:%02d", total / 3600, (total % 3600) / 60, total % 60)
            : String(format: "%d:%02d", total / 60, total % 60)
    }

    private func scheduleAutoRetry(message: String) {
        guard retryCount < IOSPlaybackRetryPolicy.maximumAttempts else {
            playbackError = message
            return
        }
        retryResetTask?.cancel()
        retryResetTask = nil
        retryCount += 1
        let attempt = retryCount
        let currentPosition = player?.currentTime().seconds ?? position
        if isSeekable, currentPosition.isFinite, currentPosition >= 0 {
            retryPosition = currentPosition
        } else {
            retryPosition = 0
        }
        playbackError = DriftUILanguage.format("retryingInterrupted", attempt, IOSPlaybackRetryPolicy.maximumAttempts)
        let currentPlayer = player
        retryTask?.cancel()
        retryTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: IOSPlaybackRetryPolicy.delayNanoseconds(forAttempt: attempt))
            guard !Task.isCancelled, player === currentPlayer else { return }
            startPlayback()
        }
    }

    private func retryPlayback() {
        let currentPosition = player?.currentTime().seconds ?? position
        if isSeekable, currentPosition.isFinite, currentPosition >= 0 {
            retryPosition = currentPosition
        }
        player?.pause()
        startPlayback(resetRetryBudget: true)
    }
}

private enum KidsPINPrompt {
    case setup
    case confirmCurrent
    case disable
    case leaveProfile
    case deleteProfile
}
