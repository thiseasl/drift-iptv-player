import AVFoundation
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import Foundation
import SwiftUI
import Security
import CryptoKit
import UIKit

private struct TVPlaylistEntry: Identifiable {
    let id: String
    let name: String
    let category: String
    let epgChannelId: String?
    let streamURL: URL?
    let seriesID: String?
    let logoURL: URL?
    var trailerURL: URL? = nil
}

private enum TVSourceMode: String, CaseIterable, Identifiable {
    case playlist = "M3U"
    case xtream = "Xtream"

    var id: String { rawValue }
}

private enum TVXtreamCatalogue: String, CaseIterable, Identifiable {
    case live = "Live TV"
    case movies = "Movies"
    case series = "Series"

    var id: String { rawValue }
}

private struct TVXtreamCredentials: Codable {
    let serverAddress: String
    let username: String
    let password: String
}

private struct TVSavedSource: Codable, Identifiable, Equatable {
    enum Kind: String, Codable {
        case playlist
        case xtream
    }

    let id: String
    var name: String
    var kind: Kind
    var playlistURL: String
    var xmltvURL: String
    var serverAddress: String
    var username: String
    var password: String

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        if kind == .playlist, let host = URL(string: playlistURL)?.host, !host.isEmpty { return host }
        if !username.isEmpty { return username }
        return kind == .playlist ? DriftUILanguage.text("playlistFallback") : DriftUILanguage.text("xtreamFallback")
    }
}

private struct TVProgramme: Sendable {
    let title: String
    let start: Date
    let stop: Date
    let description: String?
}

private struct TVProgrammeSchedule: Sendable {
    let now: TVProgramme?
    let next: TVProgramme?
    let programmes: [TVProgramme]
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
    @State private var sourceMode = TVSourceMode.playlist
    @State private var xtreamServer = TVPlaylistStore.loadXtreamCredentials()?.serverAddress ?? ""
    @State private var xtreamUsername = TVPlaylistStore.loadXtreamCredentials()?.username ?? ""
    @State private var xtreamPassword = TVPlaylistStore.loadXtreamCredentials()?.password ?? ""
    @State private var savedSources = TVPlaylistStore.loadSavedSources()
    @State private var selectedSavedSourceID = TVPlaylistStore.loadSavedSources().first?.id ?? ""
    @State private var sourceName = TVPlaylistStore.loadSavedSources().first?.name ?? ""
    @State private var activeXtreamCredentials: TVXtreamCredentials?
    @State private var selectedXtreamCatalogue = TVXtreamCatalogue.live
    @State private var searchText = ""
    @State private var searchHistory = UserDefaults.standard.stringArray(forKey: "drift.tvos.searchHistory") ?? []
    @State private var autoRefreshEnabled = UserDefaults.standard.bool(forKey: "drift.tvos.autoRefresh")
    @State private var selectedGuideEntry: TVPlaylistEntry?
    @State private var entries: [TVPlaylistEntry] = []
    @State private var seriesEntries: [TVPlaylistEntry] = []
    @State private var isShowingEpisodes = false
    @State private var selectedSeriesName = ""
    @State private var guideByChannel: [String: TVProgrammeSchedule] = [:]
    @State private var selectedEntry: TVPlaylistEntry?
    @State private var player: AVPlayer?
    @State private var audioSelectionGroup: AVMediaSelectionGroup?
    @State private var subtitleSelectionGroup: AVMediaSelectionGroup?
    @State private var mediaSelectionGeneration = 0
    @State private var isLoading = false
    @State private var loadGeneration = 0
    @State private var loadingDetail = "Downloading the list …"
    @State private var loadingFraction: Double?
    @State private var errorMessage: String?
    @State private var showHelp = false
    @State private var connectionStatus: String?
    @State private var backupText = ""
    @State private var uiLanguage = DriftUILanguage.current()
    @State private var showHome = true
    @State private var radiosOnly = false
    @State private var showSourceSetup = false
    @State private var showLanguageSheet = false
    @State private var showExitConfirm = false
    @State private var showSettingsModal = false
    @State private var previewEntryID: String?
    @State private var previewPlayer = AVPlayer()
    @State private var librarySection = "Live"
    @State private var showLibrarySearch = false
    @State private var detailsEntry: TVPlaylistEntry?
    @State private var detailsPlot: String?
    @State private var detailsTrailerURL: URL?
    @State private var continuePromptEntry: TVPlaylistEntry?
    @StateObject private var licensing = AppleLicensingService(platform: "tvos")
    @State private var subtitleURL = ""
    @State private var externalSubtitleCues: [DriftSubtitleParser.Cue] = []
    @State private var externalSubtitleText: String?
    @State private var playbackError: String?
    @State private var playbackRetryCount = 0
    @State private var playbackRetryTask: Task<Void, Never>?
    @State private var playingEntry: TVPlaylistEntry?
    @State private var videoGravity = AVLayerVideoGravity.resizeAspect
    @State private var profiles = TVProfileStore.loadProfiles()
    @State private var activeProfileID = TVProfileStore.loadActiveProfileID()
    @State private var kidsProfileIDs = TVProfileStore.loadKidsProfileIDs()
    @State private var newProfileName = ""
    @State private var showProfileEditor = false
    @State private var showKidsPINPrompt = false
    @State private var kidsPINMode = "setup"
    @State private var kidsPINValue = ""
    @State private var kidsPINConfirmation = ""
    @State private var pendingProfileID: String?
    @State private var favoriteIDs = TVProfileStore.loadFavoriteIDs(profileID: TVProfileStore.loadActiveProfileID())
    @State private var favoritesOnly = false
    @State private var recentlyWatchedIDs = TVProfileStore.loadRecentlyWatched(profileID: TVProfileStore.loadActiveProfileID())
    @State private var recentlyWatchedOnly = false
    @State private var playbackTimeObserver: Any?
    @State private var recordedPlaybackKey: String?
    @State private var activePlaybackKey: String?
    @State private var watchProgressSeconds = TVProfileStore.loadWatchProgress(profileID: TVProfileStore.loadActiveProfileID())
    @State private var continueWatchingOnly = false
    @State private var selectedCategory = "All"
    @State private var showPremiumActivation = false

    private var isKidsProfile: Bool {
        kidsProfileIDs.contains(activeProfileID)
    }

    private var activeProfileName: String {
        profiles.first(where: { $0.id == activeProfileID })?.name ?? TVProfileStore.defaultProfile.name
    }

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
            let matchesKidsMode = !isKidsProfile || !TVAdultContentPolicy.isAdultContent(title: entry.name, category: entry.category)
            let haystack = "\(entry.name) \(entry.category)".lowercased()
            let matchesRadio = !radiosOnly || haystack.contains("radio") || haystack.contains("ραδι") || haystack.contains("radyo")
            return matchesSearch && matchesCategory && matchesFavorites && matchesRecentlyWatched && matchesContinueWatching && matchesKidsMode && matchesRadio
        }
    }

    private var tvHomeDashboard: some View {
        VStack(spacing: 28) {
            if let image = UIImage(named: "drift-logo") {
                Image(uiImage: image).resizable().scaledToFit().frame(width: 180, height: 180)
            }
            Text("DRIFT Player").font(.largeTitle.bold())
            VStack(spacing: 8) {
                Text("YOUR PLAYLIST LINK STATUS").font(.caption.bold())
                Text("Playlist saved · \(licensing.status)").foregroundStyle(Color(red: 0.35, green: 0.84, blue: 0.90))
                Text("Licence status is for this Device ID. Playlist expiry is shown only when the provider supplies it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack(spacing: 24) {
                tvHomeTile("LIVE", "play.tv", local: entries.contains { entry in
                    let path = entry.streamURL?.path.lowercased() ?? ""
                    return entry.seriesID == nil && !path.contains("/movie/") && !path.contains("/series/")
                }) { openTVLibrary(section: "Live", radios: false) }
                tvHomeTile("MOVIES", "film", local: entries.contains { ($0.streamURL?.path.lowercased() ?? "").contains("/movie/") }) { openTVLibrary(section: "Movies", radios: false) }
                tvHomeTile("SERIES", "rectangle.stack", local: !seriesEntries.isEmpty || entries.contains { $0.seriesID != nil }) { openTVLibrary(section: "Series", radios: false) }
                tvHomeTile("RADIO", "dot.radiowaves.left.and.right", local: entries.contains { "\($0.name) \($0.category)".lowercased().contains("radio") }) { openTVLibrary(section: "Live", radios: true) }
            }
            HStack(spacing: 18) {
                Button("Reload / Try Again") { Task { await loadSelectedSource() } }
                Button("Change Playlist") { showHome = false; showSourceSetup = true }
                Button("Language (\(uiLanguage.uppercased()))") { showLanguageSheet = true }
                Button(DriftUILanguage.text("settings")) { showSettingsModal = true }
                Button("Information") { showHelp = true }
                Button("Power") { showExitConfirm = true }
            }
            Text("Local opens the list saved on this TV, faster and without downloading.")
                .foregroundStyle(.secondary)
            Text("Device ID \(licensing.deviceCode)  ·  MAC \(licensing.appMAC)  ·  Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")  ·  © DRIFT").foregroundStyle(.secondary)
            Text("DRIFT is a media player only. No channels are included.").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.02, green: 0.03, blue: 0.09))
        .task {
            await licensing.register()
            await licensing.refreshEntitlement()
        }
    }

    private func tvLibraryNavButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .frame(maxWidth: .infinity)
            .buttonStyle(TVFocusButtonStyle())
    }

    private func tvHomeTile(_ title: String, _ icon: String, local: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 10) {
                Image(systemName: icon)
                    .font(.title)
                    .frame(width: 64, height: 64)
                    .background(Color.white.opacity(0.08), in: Circle())
                Text(title).font(.title2.bold())
                if local {
                    Text("Local").font(.caption.bold())
                        .padding(.horizontal, 8).padding(.vertical, 3)
                        .background(Color.white.opacity(0.12), in: Capsule())
                }
            }
            .frame(width: 220, height: 188)
            .background(Color(red: 0.08, green: 0.11, blue: 0.20), in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.22)))
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }

    private var tvSetupScreen: some View {
        VStack(spacing: 22) {
            if let image = UIImage(named: "drift-logo") {
                Image(uiImage: image).resizable().scaledToFit().frame(width: 140, height: 140)
            }
            Text("DRIFT Player").font(.largeTitle.bold())
            Image(systemName: "exclamationmark.bubble.fill").font(.system(size: 54))
            Text("No playlist is associated with this Device ID").font(.title2.bold())
            Text("Add your playlist in DRIFT. Website upload does not sync into this app yet.")
                .foregroundStyle(.secondary)
            if let qr = tvQRImage(licensing.deviceCode) {
                Image(uiImage: qr)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 140, height: 140)
                    .background(.white)
            }
            Text("Your Device ID: \(licensing.deviceCode)")
                .foregroundStyle(Color(red: 0.35, green: 0.84, blue: 0.90))
                .fontWeight(.bold)
            Text("MAC: \(licensing.appMAC)")
                .foregroundStyle(.secondary)
            Text(DriftDeviceIdentity.hardwareUnavailableDetail)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("Your Device ID: \(licensing.deviceCode)  |  MAC: \(licensing.appMAC)  |  Date: \(Date.now.formatted(date: .numeric, time: .shortened))")
                .font(.caption)
                .foregroundStyle(.secondary)
            HStack(spacing: 18) {
                Button("Upload your playlist") { showSourceSetup = true }
                Button(DriftUILanguage.text("refresh")) { Task { await loadSelectedSource() } }
                Button("Language (\(uiLanguage.uppercased()))") { showLanguageSheet = true }
                Button(DriftUILanguage.text("settings")) { showPremiumActivation = true }
                Button("Information") { showHelp = true }
                Button("Power") { showExitConfirm = true }
            }
            if let errorMessage { Text(errorMessage).foregroundStyle(.red) }
            Text("DRIFT is a media player only, and does not include any channels")
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.02, green: 0.03, blue: 0.09))
        .task {
            await licensing.register()
            await licensing.refreshEntitlement()
        }
    }

    var body: some View {
        ZStack {
        NavigationStack {
            Group {
            if entries.isEmpty && !showSourceSetup {
                if savedSources.isEmpty { tvSetupScreen } else { tvChoosePlaylistScreen }
            } else if !entries.isEmpty && showHome {
                tvHomeDashboard
            } else if !entries.isEmpty && !showSourceSetup {
                tvLibraryChrome
            } else {
            VStack(alignment: .leading, spacing: 22) {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("DRIFT")
                            .font(.system(size: 44, weight: .black, design: .rounded))
                            .tracking(3)
                        Text(DriftUILanguage.text("tagline"))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if !entries.isEmpty {
                        Text("\(entries.count) items")
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                    Button(activeProfileName) { showProfileEditor = true }
                    Button(DriftUILanguage.text("premium")) { showPremiumActivation = true }
                    Button(DriftUILanguage.text("help")) { showHelp = true }
                }
                if !savedSources.isEmpty {
                    Picker(DriftUILanguage.text("savedSources"), selection: $selectedSavedSourceID) {
                        ForEach(savedSources) { source in
                            Text(source.displayName).tag(source.id)
                        }
                    }
                    .onChange(of: selectedSavedSourceID) {
                        applySavedSource(id: selectedSavedSourceID)
                    }
                    Button(DriftUILanguage.text("forgetSource"), role: .destructive) { forgetSelectedSavedSource() }
                }
                TextField(DriftUILanguage.text("sourceName"), text: $sourceName)
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()
                HStack(spacing: 16) {
                    Button(DriftUILanguage.text("test")) { Task { await testCurrentConnection() } }
                    Button(DriftUILanguage.text("export")) { exportSavedSources() }
                    Button(DriftUILanguage.text("import")) { importSavedSources() }
                }
                TextField(DriftUILanguage.text("pasteBackup"), text: $backupText)
                Toggle(DriftUILanguage.text("autoRefresh"), isOn: $autoRefreshEnabled)
                    .onChange(of: autoRefreshEnabled) { _, enabled in
                        UserDefaults.standard.set(enabled, forKey: "drift.tvos.autoRefresh")
                    }
                Picker(DriftUILanguage.text("language"), selection: $uiLanguage) {
                    ForEach(DriftUILanguage.choices, id: \.0) { choice in
                        Text(choice.1).tag(choice.0)
                    }
                }
                .onChange(of: uiLanguage) { _, code in DriftUILanguage.set(code) }
                if let connectionStatus {
                    Text(connectionStatus).foregroundStyle(.secondary)
                }
                Picker(DriftUILanguage.text("provider"), selection: $sourceMode) {
                    ForEach(TVSourceMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)
                .disabled(isLoading)
                if sourceMode == .playlist {
                    HStack(spacing: 16) {
                        TextField(DriftUILanguage.text("m3uUrl"), text: $playlistURL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        Button {
                            Task { await loadSelectedSource() }
                        } label: {
                            if isLoading { ProgressView() }
                            else { Label(DriftUILanguage.text("connect"), systemImage: "arrow.down.circle.fill") }
                        }
                        .disabled(isLoading || playlistURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    TextField(DriftUILanguage.text("xmltvUrl"), text: $xmltvURL)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                } else {
                    HStack(spacing: 16) {
                        TextField(DriftUILanguage.text("serverUrl"), text: $xtreamServer)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        TextField(DriftUILanguage.text("username"), text: $xtreamUsername)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                        SecureField(DriftUILanguage.text("password"), text: $xtreamPassword)
                    }
                    HStack(spacing: 16) {
                        Picker(DriftUILanguage.text("catalogue"), selection: $selectedXtreamCatalogue) {
                            ForEach(TVXtreamCatalogue.allCases) { catalogue in
                                Text(catalogue.rawValue).tag(catalogue)
                            }
                        }
                        .pickerStyle(.segmented)
                        .disabled(isLoading)
                        Button {
                            Task { await loadSelectedSource() }
                        } label: {
                            if isLoading { ProgressView() }
                            else { Label(DriftUILanguage.text("connect"), systemImage: "arrow.down.circle.fill") }
                        }
                        .disabled(isLoading || xtreamServer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || xtreamUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || xtreamPassword.isEmpty)
                    }
                }
                if !entries.isEmpty {
                    TextField(DriftUILanguage.text("search"), text: $searchText)
                        .onSubmit { rememberSearch(searchText) }
                    if searchText.isEmpty && !searchHistory.isEmpty {
                        HStack(spacing: 12) {
                            ForEach(searchHistory, id: \.self) { query in
                                Button(query) { searchText = query }
                            }
                        }
                    }
                    HStack(spacing: 18) {
                        if isShowingEpisodes {
                            Button("\(DriftUILanguage.text("backToSeriesNamed")): \(selectedSeriesName)") {
                                entries = seriesEntries
                                isShowingEpisodes = false
                                selectedCategory = "All"
                                searchText = ""
                            }
                        }
                        Menu("\(DriftUILanguage.text("categoryLabel")): \(selectedCategory)") {
                            Button(DriftUILanguage.text("all")) { selectedCategory = "All" }
                            ForEach(Array(Set(entries.map(\.category).filter { !$0.isEmpty })).sorted(), id: \.self) { category in
                                Button(category) { selectedCategory = category }
                            }
                        }
                        Button(favoritesOnly ? DriftUILanguage.text("favouritesOn") : DriftUILanguage.text("favouritesOff")) {
                            favoritesOnly.toggle()
                        }
                        Button(recentlyWatchedOnly ? DriftUILanguage.text("recentOn") : DriftUILanguage.text("recentOff")) {
                            recentlyWatchedOnly.toggle()
                            if recentlyWatchedOnly { favoritesOnly = false; continueWatchingOnly = false }
                        }
                        Button(continueWatchingOnly ? DriftUILanguage.text("continueOn") : DriftUILanguage.text("continueOff")) {
                            continueWatchingOnly.toggle()
                            if continueWatchingOnly { favoritesOnly = false; recentlyWatchedOnly = false }
                        }
                        Button(isKidsProfile ? DriftUILanguage.text("kidsOn") : DriftUILanguage.text("kidsOff")) {
                            requestKidsModeToggle()
                        }
                        Spacer()
                    }
                    List(filteredEntries) { entry in
                        HStack(spacing: 18) {
                            Button {
                                if isKidsProfile && TVAdultContentPolicy.isAdultContent(title: entry.name, category: entry.category) {
                                    errorMessage = DriftUILanguage.text("kidsHidden")
                                } else if let seriesID = entry.seriesID {
                                    Task { await loadEpisodes(seriesID: seriesID, seriesName: entry.name) }
                                } else {
                                    openTVItem(entry)
                                }
                            } label: {
                                HStack(spacing: 18) {
                                    if let logoURL = entry.logoURL {
                                        AsyncImage(url: logoURL) { image in
                                            image.resizable().scaledToFit()
                                        } placeholder: {
                                            Image(systemName: "play.rectangle.fill")
                                                .font(.title2)
                                                .foregroundStyle(.cyan)
                                        }
                                        .frame(width: 54, height: 54)
                                    } else {
                                        Image(systemName: "play.rectangle.fill")
                                            .font(.title2)
                                            .foregroundStyle(.cyan)
                                    }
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
                                                Text("\(DriftUILanguage.text("now")): \(current.title)")
                                                    .font(.caption)
                                                    .foregroundStyle(.cyan)
                                                if let description = current.description, !description.isEmpty {
                                                    Text(description)
                                                        .font(.caption2)
                                                        .foregroundStyle(.secondary)
                                                        .lineLimit(2)
                                                }
                                            }
                                            if let next = schedule.next {
                                                Text("\(DriftUILanguage.text("next")): \(next.title)")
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
                            if entry.epgChannelId != nil {
                                Button(DriftUILanguage.text("guide")) {
                                    selectedGuideEntry = entry
                                }
                            }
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
                        DriftUILanguage.text("connectSource"),
                        systemImage: "play.rectangle.on.rectangle",
                        description: Text(DriftUILanguage.text("playerOnlyTv"))
                    )
                    .frame(maxHeight: .infinity)
                }
                if let errorMessage {
                    Text(errorMessage).foregroundStyle(.red).font(.callout)
                }
            }
            }
            }
            .padding(44)
            .background(Color(red: 0.02, green: 0.03, blue: 0.09))
            .navigationTitle("")
            .navigationBarHidden(true)
            .fullScreenCover(item: $selectedEntry, onDismiss: stopPlayback) { entry in
                HStack(spacing: 0) {
                VStack(spacing: 14) {
                    TVPlayerRailButton(icon: "arrow.uturn.backward", tooltip: "Return", selected: true) { selectedEntry = nil }
                    if !isVOD(entry) {
                        TVPlayerRailButton(icon: "list.bullet", tooltip: "Channels") { selectedEntry = nil }
                    }
                    TVPlayerRailButton(icon: "heart", tooltip: "Favourites") { toggleFavorite(entry) }
                    TVPlayerRailButton(icon: "rectangle.arrowtriangle.2.inward", tooltip: "Video size") {
                        videoGravity = videoGravity == .resizeAspect ? .resizeAspectFill : .resizeAspect
                    }
                    if isVOD(entry) {
                        TVPlayerRailButton(icon: "captions.bubble", tooltip: "Subtitles") {
                            if let subtitleSelectionGroup, let option = subtitleSelectionGroup.options.first {
                                player?.currentItem?.select(option, in: subtitleSelectionGroup)
                            }
                        }
                    }
                    TVPlayerRailButton(icon: "gobackward", tooltip: "Replay") {
                        player?.seek(to: .zero)
                        player?.play()
                    }
                    Spacer()
                }
                .padding(.vertical, 24)
                .padding(.horizontal, 12)
                .background(Color.black.opacity(0.45), in: Capsule())
                .padding(.leading, 18)
                VStack(spacing: 18) {
                    HStack {
                        Text(entry.name).font(.headline)
                        Spacer()
                        Text("PLAYING")
                            .font(.caption.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.green.opacity(0.3), in: Capsule())
                        Button("Back / Menu") { selectedEntry = nil }
                    }
                    HStack(spacing: 20) {
                        if let audioSelectionGroup, !audioSelectionGroup.options.isEmpty {
                            Menu(DriftUILanguage.text("audio")) {
                                ForEach(audioSelectionGroup.options.indices, id: \.self) { index in
                                    Button(audioSelectionGroup.options[index].displayName) {
                                        player?.currentItem?.select(audioSelectionGroup.options[index], in: audioSelectionGroup)
                                    }
                                }
                            }
                        }
                        if let subtitleSelectionGroup, !subtitleSelectionGroup.options.isEmpty {
                            Menu(DriftUILanguage.text("subtitles")) {
                                Button(DriftUILanguage.text("off")) {
                                    player?.currentItem?.select(nil, in: subtitleSelectionGroup)
                                }
                                ForEach(subtitleSelectionGroup.options.indices, id: \.self) { index in
                                    Button(subtitleSelectionGroup.options[index].displayName) {
                                        player?.currentItem?.select(subtitleSelectionGroup.options[index], in: subtitleSelectionGroup)
                                    }
                                }
                            }
                        }
                        TextField(DriftUILanguage.text("subtitleUrl"), text: $subtitleURL)
                        Button(DriftUILanguage.text("subtitle")) { Task { await loadExternalSubtitle() } }
                        Button(DriftUILanguage.text("fit")) { videoGravity = .resizeAspect }
                        Button(DriftUILanguage.text("fill")) { videoGravity = .resizeAspectFill }
                        Button(DriftUILanguage.text("stretch")) { videoGravity = .resize }
                        Button(player?.rate == 0 ? DriftUILanguage.text("play") : DriftUILanguage.text("pause")) {
                            if player?.rate == 0 { player?.play() } else { player?.pause() }
                        }
                        Button("-15s") {
                            guard let player else { return }
                            player.seek(to: CMTime(seconds: max(0, player.currentTime().seconds - 15), preferredTimescale: 600))
                        }
                        Button("+15s") {
                            guard let player else { return }
                            player.seek(to: CMTime(seconds: player.currentTime().seconds + 15, preferredTimescale: 600))
                        }
                        Button(DriftUILanguage.text("restart")) {
                            player?.seek(to: .zero)
                            player?.play()
                        }
                        Menu(DriftUILanguage.text("speed")) {
                            ForEach([0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                                Button("\(rate, specifier: "%.2g")x") {
                                    player?.rate = Float(rate)
                                }
                            }
                        }
                        Spacer()
                    }
                    if let player {
                        TVPlayerSurface(player: player, gravity: videoGravity)
                            .background(.black)
                            .overlay(alignment: .bottom) {
                                if let externalSubtitleText, !externalSubtitleText.isEmpty {
                                    Text(externalSubtitleText)
                                        .padding(12)
                                        .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 8))
                                        .padding(.bottom, 24)
                                }
                            }
                    } else {
                        ContentUnavailableView(DriftUILanguage.text("unablePlay"), systemImage: "exclamationmark.triangle")
                    }
                    if let playbackError {
                        Text(playbackError).foregroundStyle(.orange).font(.callout)
                    }
                }
                .padding(28)
                .background(.black)
                .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.failedToPlayToEndTimeNotification)) { notification in
                    guard let item = notification.object as? AVPlayerItem,
                          item === player?.currentItem else { return }
                    let error = item.error
                    guard TVPlaybackRetryPolicy.shouldRetry(error: error) else {
                        playbackError = error?.localizedDescription ?? DriftUILanguage.text("playbackFailedCheck")
                        return
                    }
                    scheduleTVPlaybackRetry(message: error?.localizedDescription ?? DriftUILanguage.text("playbackFailed"))
                }
                .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.playbackStalledNotification)) { notification in
                    guard let item = notification.object as? AVPlayerItem,
                          item === player?.currentItem else { return }
                    scheduleTVPlaybackRetry(message: DriftUILanguage.text("streamStalled"))
                }
                }
                .onExitCommand { selectedEntry = nil }
                .onPlayPauseCommand {
                    if player?.rate == 0 { player?.play() } else { player?.pause() }
                }
            }
            .onChange(of: sourceMode) {
                entries = []
                seriesEntries = []
                isShowingEpisodes = false
                guideByChannel = [:]
                activeXtreamCredentials = nil
                errorMessage = nil
            }
            .onChange(of: selectedXtreamCatalogue) {
                entries = []
                seriesEntries = []
                isShowingEpisodes = false
                selectedCategory = "All"
                errorMessage = nil
            }
            .sheet(isPresented: $showPremiumActivation) {
                ApplePremiumActivationView(platform: "tvos")
            }
            .sheet(isPresented: $showHelp) {
                VStack(alignment: .leading, spacing: 18) {
                    Text(DriftUILanguage.text("help")).font(.title)
                    Text(DriftUILanguage.text("helpBody"))
                    Text("Device ID \(licensing.deviceCode)")
                    Text("MAC: \(licensing.appMAC)")
                    Text(DriftDeviceIdentity.hardwareUnavailableDetail).foregroundStyle(.secondary)
                    Button(DriftUILanguage.text("close")) { showHelp = false }
                }
                .padding(40)
            }
            .sheet(item: $selectedGuideEntry) { entry in
                VStack(alignment: .leading, spacing: 16) {
                    Text(entry.name).font(.title)
                    let programmes = entry.epgChannelId.flatMap { guideByChannel[$0]?.programmes } ?? []
                    if programmes.isEmpty {
                        Text(DriftUILanguage.text("noGuide"))
                    } else {
                        List(programmes.indices, id: \.self) { index in
                            let programme = programmes[index]
                            VStack(alignment: .leading, spacing: 6) {
                                Text(programme.title).font(.headline)
                                Text("\(programme.start.formatted(date: .omitted, time: .shortened)) – \(programme.stop.formatted(date: .omitted, time: .shortened))")
                                    .foregroundStyle(.secondary)
                                if let description = programme.description, !description.isEmpty {
                                    Text(description)
                                }
                            }
                        }
                    }
                    Button(DriftUILanguage.text("close")) { selectedGuideEntry = nil }
                }
                .padding(40)
            }
            .task(id: autoRefreshEnabled) {
                guard autoRefreshEnabled else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(for: .seconds(6 * 60 * 60))
                    if autoRefreshEnabled, !entries.isEmpty {
                        await loadSelectedSource()
                    }
                }
            }
            .sheet(isPresented: $showProfileEditor) {
                tvProfileEditor
            }
            .sheet(isPresented: $showKidsPINPrompt) {
                tvKidsPINPrompt
            }
        }
        if showLanguageSheet {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 12) {
                Text("Change the language").font(.title2.bold())
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    ForEach(DriftUILanguage.choices, id: \.0) { choice in
                        Button("\(choice.1)  \(choice.0.uppercased())") {
                            uiLanguage = choice.0
                            DriftUILanguage.set(choice.0)
                            showLanguageSheet = false
                        }
                    }
                }
                Button(DriftUILanguage.text("close")) { showLanguageSheet = false }
            }
            .padding(36)
            .background(Color(red: 0.10, green: 0.13, blue: 0.22), in: RoundedRectangle(cornerRadius: 18))
        }
        if showExitConfirm {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 18) {
                Text("Exit the application").font(.title2.bold())
                Text("Are you sure you want to close this application?")
                Text("Device ID \(licensing.deviceCode)").foregroundStyle(.secondary)
                Text("MAC: \(licensing.appMAC)").foregroundStyle(.secondary)
                HStack {
                    Button("Stay in the App") { showExitConfirm = false }
                    Button("Exit") {
                        stopPlayback()
                        selectedEntry = nil
                        showHome = true
                        showExitConfirm = false
                    }
                }
            }
            .padding(36)
            .background(Color(red: 0.10, green: 0.13, blue: 0.22), in: RoundedRectangle(cornerRadius: 18))
        }
        if let detailsEntry {
            TVMovieDetailsView(
                title: detailsEntry.name,
                category: detailsEntry.category,
                logoURL: detailsEntry.logoURL,
                plot: detailsPlot,
                trailerURL: detailsTrailerURL ?? detailsEntry.trailerURL,
                progressSeconds: watchProgressSeconds[favoriteKey(for: detailsEntry)],
                isFavorite: favoriteIDs.contains(favoriteKey(for: detailsEntry)),
                onContinue: {
                    let entry = detailsEntry
                    self.detailsEntry = nil
                    play(entry)
                },
                onPlayBeginning: {
                    let entry = detailsEntry
                    self.detailsEntry = nil
                    play(entry, fromBeginning: true)
                },
                onTrailer: {
                    if let url = detailsTrailerURL ?? detailsEntry.trailerURL {
                        UIApplication.shared.open(url)
                    }
                },
                onFavourite: { toggleFavorite(detailsEntry) },
                onBack: { self.detailsEntry = nil }
            )
            .task(id: detailsEntry.id) {
                await loadTVMovieDetails(detailsEntry)
            }
        }
        if let continuePromptEntry {
            TVContinueDialog(
                title: continuePromptEntry.name,
                progressSeconds: watchProgressSeconds[favoriteKey(for: continuePromptEntry)] ?? 0,
                onContinue: {
                    let entry = continuePromptEntry
                    self.continuePromptEntry = nil
                    play(entry)
                },
                onPlayBeginning: {
                    let entry = continuePromptEntry
                    self.continuePromptEntry = nil
                    play(entry, fromBeginning: true)
                },
                onClose: { self.continuePromptEntry = nil }
            )
        }
        if showLibrarySearch {
            TVSearchOverlay(
                searchText: $searchText,
                results: tvSearchResults,
                previewTitle: tvSearchResults.first?.title,
                onSelect: { id in
                    if let entry = entries.first(where: { $0.id == id }) {
                        showLibrarySearch = false
                        rememberSearch(searchText)
                        openTVItem(entry)
                    }
                },
                onClose: { showLibrarySearch = false }
            )
        }
        if showSettingsModal {
            TVSettingsModal(
                deviceCode: licensing.deviceCode,
                macAddress: licensing.appMAC,
                licenceStatus: licensing.status,
                qrImage: tvQRImage(licensing.deviceCode),
                autoRefreshEnabled: $autoRefreshEnabled,
                kidsModeOn: isKidsProfile,
                hasKidsPIN: TVKidsModePINStore.hasPIN,
                profileName: activeProfileName,
                onKidsMode: { requestKidsModeToggle() },
                onKidsPIN: { showKidsPINPrompt = true; kidsPINMode = "setup" },
                onProfiles: { showSettingsModal = false; showProfileEditor = true },
                onLanguage: { showSettingsModal = false; showLanguageSheet = true },
                onPremium: { showSettingsModal = false; showPremiumActivation = true },
                onChangePlaylist: { showSettingsModal = false; showHome = false; showSourceSetup = true },
                onClose: {
                    UserDefaults.standard.set(autoRefreshEnabled, forKey: "drift.tvos.autoRefresh")
                    showSettingsModal = false
                }
            )
        }
        if isLoading && showHome {
            TVLoadingOverlay(
                sectionTitle: "LIVE",
                detail: loadingDetail,
                fraction: loadingFraction,
                onCancel: cancelLoading
            )
        }
        }
        .onExitCommand {
            if selectedEntry != nil {
                selectedEntry = nil
            } else if detailsEntry != nil {
                detailsEntry = nil
            } else if continuePromptEntry != nil {
                continuePromptEntry = nil
            } else if showLibrarySearch {
                showLibrarySearch = false
            } else if showSettingsModal {
                showSettingsModal = false
            } else if showLanguageSheet {
                showLanguageSheet = false
            } else if showExitConfirm {
                showExitConfirm = false
            } else if isShowingEpisodes {
                entries = seriesEntries
                isShowingEpisodes = false
            } else if !showHome && !entries.isEmpty {
                previewPlayer.pause()
                showHome = true
            } else {
                showExitConfirm = true
            }
        }
    }

    private func openTVLibrary(section: String, radios: Bool) {
        librarySection = section
        radiosOnly = radios
        selectedCategory = "All"
        showHome = false
        if sourceMode == .xtream {
            selectedXtreamCatalogue = section == "Movies" ? .movies : section == "Series" ? .series : .live
            Task { await loadXtreamCatalogue() }
        }
    }

    private var tvChoosePlaylistScreen: some View {
        VStack(spacing: 24) {
            if let image = UIImage(named: "drift-logo") {
                Image(uiImage: image).resizable().scaledToFit().frame(width: 140, height: 140)
            }
            Text("DRIFT Player").font(.largeTitle.bold())
            Text("Choose Your Playlist").font(.title.bold())
            HStack(spacing: 28) {
                ForEach(savedSources) { source in
                    Button {
                        applySavedSource(id: source.id)
                        Task { await loadSelectedSource() }
                    } label: {
                        Text(source.displayName)
                            .font(.title3.bold())
                            .frame(width: 180, height: 180)
                            .background(Circle().fill(Color.white.opacity(0.001)))
                            .overlay(Circle().stroke(Color.white.opacity(0.55), lineWidth: 1.5))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
            HStack(spacing: 18) {
                Button(DriftUILanguage.text("refresh")) { Task { await loadSelectedSource() } }
                Button("Language (\(uiLanguage.uppercased()))") { showLanguageSheet = true }
                Button("Information") { showHelp = true }
                Button("Power") { showExitConfirm = true }
            }
            Text("Your Device ID: \(licensing.deviceCode)").foregroundStyle(.secondary)
            Text("MAC: \(licensing.appMAC)").foregroundStyle(.secondary)
            Text("DRIFT is a media player only, and does not include any channels").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color(red: 0.02, green: 0.03, blue: 0.09))
        .task {
            await licensing.register()
            await licensing.refreshEntitlement()
        }
    }

    private var tvLibraryEntries: [TVPlaylistEntry] {
        filteredEntries.filter { entry in
            let path = entry.streamURL?.path.lowercased() ?? ""
            switch librarySection {
            case "Movies": return path.contains("/movie/") || selectedXtreamCatalogue == .movies
            case "Series": return path.contains("/series/") || entry.seriesID != nil || selectedXtreamCatalogue == .series
            default: return selectedXtreamCatalogue == .live || (!path.contains("/movie/") && !path.contains("/series/") && entry.seriesID == nil)
            }
        }
    }

    private var tvLibraryChrome: some View {
        let cyan = Color(red: 0.35, green: 0.84, blue: 0.90)
        let preview = tvLibraryEntries.first(where: { $0.id == previewEntryID }) ?? tvLibraryEntries.first
        let categories = Array(Set(tvLibraryEntries.map(\.category).filter { !$0.isEmpty })).sorted()
        let continueEntries = tvLibraryEntries.filter { watchProgressSeconds[favoriteKey(for: $0)] != nil }
        return VStack(spacing: 12) {
            HStack {
                Text("DRIFT Player").font(.title2.bold())
                Spacer()
                Text(librarySection == "Live" ? (radiosOnly ? "Radios" : "Live TV") : librarySection)
                    .padding(.horizontal, 10).padding(.vertical, 4)
                    .background(cyan, in: RoundedRectangle(cornerRadius: 6)).foregroundStyle(.black)
                Spacer()
                Text(activeProfileName)
            }
            if showLibrarySearch {
                Text("Search is open").foregroundStyle(.secondary)
            }
            if isShowingEpisodes {
                Button("Back to series: \(selectedSeriesName)") {
                    entries = seriesEntries
                    isShowingEpisodes = false
                    selectedCategory = "All"
                    searchText = ""
                }
            }
            if !continueEntries.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(continueEntries.prefix(8)) { entry in
                            Button("Continue · \(entry.name)") { openTVItem(entry) }
                        }
                    }
                }
            }
            HStack(alignment: .top, spacing: 16) {
            VStack(spacing: 12) {
                TVPlayerRailButton(icon: "square.grid.2x2", tooltip: "Dashboard") { previewPlayer.pause(); showHome = true }
                TVPlayerRailButton(icon: "play.tv", tooltip: "Live TV") { openTVLibrary(section: "Live", radios: false) }
                TVPlayerRailButton(icon: "film", tooltip: "Movies") { openTVLibrary(section: "Movies", radios: false) }
                TVPlayerRailButton(icon: "rectangle.stack", tooltip: "Series") { openTVLibrary(section: "Series", radios: false) }
                TVPlayerRailButton(icon: "dot.radiowaves.left.and.right", tooltip: "Radio") { openTVLibrary(section: "Live", radios: true) }
                TVPlayerRailButton(icon: "heart", tooltip: "Favourites") { favoritesOnly.toggle() }
                TVPlayerRailButton(icon: "magnifyingglass", tooltip: "Search") { showLibrarySearch.toggle() }
                TVPlayerRailButton(icon: "gearshape", tooltip: "Settings") { showSettingsModal = true }
                TVPlayerRailButton(icon: "info.circle", tooltip: "Information") { showHelp = true }
                Spacer()
                TVPlayerRailButton(icon: "power", tooltip: "Exit") { showExitConfirm = true }
            }
            .frame(width: 108)
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    tvLibraryNavButton("All  Total: \(tvLibraryEntries.count)") { selectedCategory = "All" }
                    ForEach(categories, id: \.self) { category in
                        tvLibraryNavButton("\(category)  Total: \(tvLibraryEntries.filter { $0.category == category }.count)") {
                            selectedCategory = category
                        }
                    }
                }
            }
            .frame(width: 280)
            if librarySection == "Live" {
                ScrollView {
                    VStack(spacing: 8) {
                        ForEach(Array(tvLibraryEntries.enumerated()), id: \.element.id) { index, entry in
                            Button {
                                startPreview(entry)
                            } label: {
                                HStack {
                                    if let logoURL = entry.logoURL {
                                        AsyncImage(url: logoURL) { image in
                                            image.resizable().scaledToFit()
                                        } placeholder: { Color.clear }
                                        .frame(width: 36, height: 36)
                                    }
                                    Text(entry.name).lineLimit(1)
                                    Spacer()
                                    Text(favoriteIDs.contains(favoriteKey(for: entry)) ? "★" : "☆")
                                    Text("\(index + 1)")
                                        .padding(.horizontal, 10)
                                        .padding(.vertical, 4)
                                        .background(Color(red: 0.16, green: 0.39, blue: 0.94), in: Capsule())
                                }
                                .padding(10)
                                .background(preview?.id == entry.id ? cyan : Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                                .foregroundStyle(preview?.id == entry.id ? Color.black : Color.white)
                                .contentShape(RoundedRectangle(cornerRadius: 10))
                            }
                            .buttonStyle(TVFocusButtonStyle())
                        }
                    }
                }
                VStack(alignment: .leading, spacing: 12) {
                    if let preview {
                        TVPlayerSurface(player: previewPlayer, gravity: .resizeAspect)
                            .frame(height: 280)
                            .clipShape(RoundedRectangle(cornerRadius: 12))
                        HStack {
                            Text(preview.name).font(.title2.bold())
                            Spacer()
                            Text("PLAYING")
                                .font(.caption.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Color.green.opacity(0.3), in: Capsule())
                        }
                        Text(preview.category).foregroundStyle(.secondary)
                        if let schedule = guideByChannel[preview.epgChannelId ?? ""] {
                            if let now = schedule.now { Text(now.title).padding(12).background(cyan, in: RoundedRectangle(cornerRadius: 10)).foregroundStyle(.black) }
                            if let next = schedule.next { Text(next.title).foregroundStyle(.secondary) }
                        }
                        HStack {
                            Button("Mini player") { startPreview(preview) }
                            Button("Favourite") { toggleFavorite(preview) }
                            Button("Back / Menu") {
                                previewPlayer.pause()
                                showHome = true
                            }
                            Button("Enlarge") {
                                previewPlayer.pause()
                                play(preview)
                            }
                        }
                    } else {
                        Text("Select a channel")
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                ScrollView {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 16)], spacing: 16) {
                        ForEach(tvLibraryEntries) { entry in
                            Button {
                                if let seriesID = entry.seriesID {
                                    Task { await loadEpisodes(seriesID: seriesID, seriesName: entry.name) }
                                } else {
                                    openTVItem(entry)
                                }
                            } label: {
                                VStack(alignment: .leading) {
                                    AsyncImage(url: entry.logoURL) { image in
                                        image.resizable().scaledToFill()
                                    } placeholder: { Color.white.opacity(0.08) }
                                    .frame(height: 220).clipped()
                                    Text(entry.name).lineLimit(2)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(TVFocusButtonStyle())
                        }
                    }
                }
            }
            }
        }
        .padding(24)
        .background(Color(red: 0.02, green: 0.03, blue: 0.09))
        .foregroundStyle(.white)
        .overlay {
            if isLoading {
                TVLoadingOverlay(
                    sectionTitle: librarySection.uppercased(),
                    detail: loadingDetail,
                    fraction: loadingFraction,
                    onCancel: cancelLoading
                )
            }
        }
    }

    private func startPreview(_ entry: TVPlaylistEntry) {
        previewEntryID = entry.id
        guard licensing.playbackAllowed else {
            showPremiumActivation = true
            errorMessage = "Your DRIFT trial or licence has ended. Activate Premium to play. Saved playlists stay on this Apple TV."
            return
        }
        guard let url = entry.streamURL else { return }
        previewPlayer.replaceCurrentItem(with: AVPlayerItem(url: url))
        previewPlayer.play()
    }

    private func tvQRImage(_ value: String) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(value.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }

    private func applySavedSource(id: String) {
        guard let source = savedSources.first(where: { $0.id == id }) else { return }
        selectedSavedSourceID = source.id
        sourceName = source.name
        xmltvURL = source.xmltvURL
        if source.kind == .playlist {
            sourceMode = .playlist
            playlistURL = source.playlistURL
        } else {
            sourceMode = .xtream
            xtreamServer = source.serverAddress
            xtreamUsername = source.username
            xtreamPassword = source.password
        }
    }

    private func rememberSavedSource(
        kind: TVSavedSource.Kind,
        playlistURL: String,
        xmltvURL: String,
        serverAddress: String,
        username: String,
        password: String
    ) {
        let existing = savedSources.first { source in
            if kind == .playlist { return source.kind == .playlist && source.playlistURL == playlistURL }
            return source.kind == .xtream
                && source.serverAddress.caseInsensitiveCompare(serverAddress) == .orderedSame
                && source.username == username
        }
        let trimmedName = String(sourceName.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24))
        let record = TVSavedSource(
            id: existing?.id ?? UUID().uuidString,
            name: trimmedName,
            kind: kind,
            playlistURL: playlistURL,
            xmltvURL: xmltvURL,
            serverAddress: serverAddress,
            username: username,
            password: password
        )
        savedSources = TVPlaylistStore.saveSavedSource(record)
        selectedSavedSourceID = record.id
        sourceName = record.displayName
    }

    private func forgetSelectedSavedSource() {
        guard !selectedSavedSourceID.isEmpty else { return }
        savedSources = TVPlaylistStore.deleteSavedSource(id: selectedSavedSourceID)
        if let next = savedSources.first {
            applySavedSource(id: next.id)
        } else {
            selectedSavedSourceID = ""
            sourceName = ""
            playlistURL = ""
            xmltvURL = ""
            xtreamServer = ""
            xtreamUsername = ""
            xtreamPassword = ""
        }
    }

    @MainActor
    private func rememberSearch(_ raw: String) {
        let query = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        searchHistory = [query] + searchHistory.filter { $0.caseInsensitiveCompare(query) != .orderedSame }
        searchHistory = Array(searchHistory.prefix(8))
        UserDefaults.standard.set(searchHistory, forKey: "drift.tvos.searchHistory")
    }

    private func loadSelectedSource() async {
        switch sourceMode {
        case .playlist:
            await loadPlaylist()
        case .xtream:
            await loadXtreamCatalogue()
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
    private func loadXtreamCatalogue() async {
        let serverAddress = xtreamServer.trimmingCharacters(in: .whitespacesAndNewlines)
        guard TVPlaylistStore.isSafeHTTPSURL(serverAddress) else {
            errorMessage = DriftUILanguage.text("httpsXtreamOnly")
            return
        }
        let generation = beginLoad(detail: "Downloading the list …")
        errorMessage = nil
        defer { finishLoad(generation) }
        do {
            let username = xtreamUsername.trimmingCharacters(in: .whitespacesAndNewlines)
            let sourceScope = TVPlaylistStore.xtreamSourceScope(
                serverAddress: serverAddress,
                username: username
            )
            let service = try XtreamService(
                serverAddress: serverAddress,
                username: username,
                password: xtreamPassword
            )
            let loadedEntries: [TVPlaylistEntry]
            var loadedGuide: [String: TVProgrammeSchedule] = [:]
            var guideError: String?
            loadingDetail = "Reading the list …"
            switch selectedXtreamCatalogue {
            case .live:
                let channels = try await service.loadLiveCatalogue()
                guard generation == loadGeneration else { return }
                loadingDetail = "Organising the list…"
                loadedEntries = channels.map {
                    TVPlaylistEntry(
                        id: "xtream:\(sourceScope):live:\($0.id)",
                        name: $0.name,
                        category: $0.groupTitle ?? "",
                        epgChannelId: $0.epgChannelId,
                        streamURL: $0.streamURL,
                        seriesID: nil,
                        logoURL: $0.logoURL
                    )
                }
                let channelIDs = Set(channels.compactMap(\.epgChannelId))
                if !channelIDs.isEmpty {
                    do {
                        let programmes = try await service.loadXmltv(for: channelIDs)
                        loadedGuide = TVGuideParser.schedules(from: programmes, now: Date())
                        if loadedGuide.isEmpty {
                            guideError = DriftUILanguage.text("noMatchingGuide")
                        }
                    } catch {
                        guideError = DriftUILanguage.format("guideLoadFailed", error.localizedDescription)
                    }
                }
            case .movies:
                let movies = try await service.loadVodCatalogue()
                guard generation == loadGeneration else { return }
                loadingDetail = "Organising the list…"
                loadedEntries = movies.map {
                    TVPlaylistEntry(
                        id: "xtream:\(sourceScope):movie:\($0.id)",
                        name: $0.name,
                        category: $0.groupTitle ?? "",
                        epgChannelId: nil,
                        streamURL: $0.streamURL,
                        seriesID: nil,
                        logoURL: $0.logoURL
                    )
                }
            case .series:
                let series = try await service.loadSeriesCatalogue()
                guard generation == loadGeneration else { return }
                loadingDetail = "Organising the list…"
                loadedEntries = series.map {
                    TVPlaylistEntry(
                        id: "xtream:\(sourceScope):series:\($0.id)",
                        name: $0.name,
                        category: $0.groupTitle ?? "",
                        epgChannelId: nil,
                        streamURL: nil,
                        seriesID: $0.id,
                        logoURL: $0.logoURL
                    )
                }
            }
            try TVPlaylistStore.saveXtreamCredentials(
                TVXtreamCredentials(
                    serverAddress: serverAddress,
                    username: username,
                    password: xtreamPassword
                )
            )
            rememberSavedSource(
                kind: .xtream,
                playlistURL: "",
                xmltvURL: xmltvURL,
                serverAddress: serverAddress,
                username: username,
                password: xtreamPassword
            )
            activeXtreamCredentials = TVXtreamCredentials(
                serverAddress: serverAddress,
                username: username,
                password: xtreamPassword
            )
            entries = loadedEntries
            seriesEntries = []
            isShowingEpisodes = false
            guideByChannel = loadedGuide
            selectedCategory = "All"
            searchText = ""
            errorMessage = guideError
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadEpisodes(seriesID: String, seriesName: String) async {
        guard !isLoading else { return }
        let generation = beginLoad(detail: "Downloading the list …")
        errorMessage = nil
        defer { finishLoad(generation) }
        do {
            let credentials = activeXtreamCredentials ?? TVXtreamCredentials(
                serverAddress: xtreamServer,
                username: xtreamUsername,
                password: xtreamPassword
            )
            let service = try XtreamService(
                serverAddress: credentials.serverAddress,
                username: credentials.username,
                password: credentials.password
            )
            loadingDetail = "Reading the list …"
            let loaded = try await service.loadEpisodes(seriesID: seriesID)
            guard generation == loadGeneration else { return }
            loadingDetail = "Organising the list…"
            let sourceScope = TVPlaylistStore.xtreamSourceScope(
                serverAddress: credentials.serverAddress,
                username: credentials.username
            )
            seriesEntries = entries
            entries = loaded.map {
                TVPlaylistEntry(
                    id: "xtream:\(sourceScope):series:\(seriesID):episode:\($0.id)",
                    name: $0.name,
                    category: DriftUILanguage.format("seasonLabel", $0.season),
                    epgChannelId: nil,
                    streamURL: $0.streamURL,
                    seriesID: nil,
                    logoURL: nil
                )
            }
            isShowingEpisodes = true
            selectedSeriesName = seriesName
            selectedCategory = "All"
            searchText = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadPlaylist() async {
        let value = playlistURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard TVPlaylistStore.isSafeHTTPSURL(value),
              let url = URL(string: value) else {
            errorMessage = DriftUILanguage.text("httpsPlaylistOnly")
            return
        }
        let generation = beginLoad(detail: "Downloading the list …")
        errorMessage = nil
        defer { finishLoad(generation) }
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
            let expected = response.expectedContentLength
            for try await byte in bytes {
                try Task.checkCancellation()
                data.append(byte)
                if data.count > 25 * 1024 * 1024 { throw TVPlaylistError.tooLarge }
                if data.count == 1 || data.count % 65_536 == 0 {
                    if expected > 0 {
                        loadingFraction = min(0.99, Double(data.count) / Double(expected))
                        loadingDetail = "Downloading the list … \(Int((loadingFraction ?? 0) * 100))%"
                    } else {
                        loadingFraction = nil
                        loadingDetail = "Downloading the list … \(data.count / 1024) KB"
                    }
                }
            }
            guard generation == loadGeneration else { return }
            loadingDetail = "Reading the list …"
            loadingFraction = nil
            guard let text = String(data: data, encoding: .utf8) else {
                throw TVPlaylistError.invalidEncoding
            }
            let parsed = parseM3U(text)
            guard generation == loadGeneration else { return }
            guard !parsed.isEmpty else { throw TVPlaylistError.empty }
            loadingDetail = "Organising the list…"
            entries = parsed
            TVPlaylistStore.save(value)
            rememberSavedSource(
                kind: .playlist,
                playlistURL: value,
                xmltvURL: xmltvURL,
                serverAddress: "",
                username: "",
                password: ""
            )
            guideByChannel = [:]
            activeXtreamCredentials = nil
            let guideValue = xmltvURL.trimmingCharacters(in: .whitespacesAndNewlines)
            if guideValue.isEmpty {
                TVPlaylistStore.saveGuideURL("")
            } else if TVPlaylistStore.isSafeHTTPSURL(guideValue) {
                TVPlaylistStore.saveGuideURL(guideValue)
                await loadGuide(from: guideValue)
            } else {
                errorMessage = DriftUILanguage.text("httpsXmltvRequired")
            }
            searchText = ""
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadGuide(from value: String) async {
        guard TVPlaylistStore.isSafeHTTPSURL(value), let url = URL(string: value) else {
            errorMessage = DriftUILanguage.text("httpsXmltvOnly")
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
            let channelIDs = Set(entries.compactMap(\.epgChannelId))
            let parsed = try await Task.detached(priority: .utility) {
                try TVGuideParser.parse(data: data, channelIDs: channelIDs, now: Date())
            }.value
            guideByChannel = parsed
            if parsed.isEmpty {
                errorMessage = DriftUILanguage.text("xmltvNoProgrammes")
            }
        } catch {
            guideByChannel = [:]
            errorMessage = DriftUILanguage.format("guideLoadFailed", error.localizedDescription)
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
                    name: name.isEmpty ? DriftUILanguage.format("unnamedChannel", result.count + 1) : name,
                    category: pendingCategory,
                    epgChannelId: Self.attribute("tvg-id", in: pendingLine),
                    streamURL: url,
                    seriesID: nil,
                    logoURL: Self.attribute("tvg-logo", in: pendingLine).flatMap(URL.init(string:)),
                    trailerURL: DriftTrailerURL.normalized(
                        Self.attribute("tvg-trailer", in: pendingLine)
                            ?? Self.attribute("trailer", in: pendingLine)
                    )
                ))
                pendingName = nil
                pendingCategory = ""
                pendingLine = ""
            }
        }
        return result
    }

    @MainActor
    private func testCurrentConnection() async {
        connectionStatus = nil
        do {
            if sourceMode == .xtream {
                let service = try XtreamService(serverAddress: xtreamServer, username: xtreamUsername, password: xtreamPassword)
                let live = try await service.loadLiveCatalogue()
                connectionStatus = DriftUILanguage.format("connectionLive", live.count)
            } else {
                guard TVPlaylistStore.isSafeHTTPSURL(playlistURL), let url = URL(string: playlistURL) else {
                    connectionStatus = DriftUILanguage.text("httpsPlaylistInvalid")
                    return
                }
                let (data, response) = try await URLSession.shared.data(from: url)
                guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode),
                      let text = String(data: data, encoding: .utf8) else {
                    connectionStatus = DriftUILanguage.text("badResponse")
                    return
                }
                let count = parseM3U(text).count
                connectionStatus = count == 0 ? DriftUILanguage.text("playlistEmptyDownload") : DriftUILanguage.format("connectionChannels", count)
            }
        } catch {
            connectionStatus = error.localizedDescription
        }
    }

    private func exportSavedSources() {
        backupText = DriftSourceBackup.serialize(savedSources.map { source in
            DriftBackupSource(
                name: source.displayName,
                type: source.kind == .xtream ? "xtream" : "m3u",
                playlistUrl: source.playlistURL,
                host: source.serverAddress,
                username: source.username,
                xmltvUrl: source.xmltvURL
            )
        })
        connectionStatus = DriftUILanguage.text("backupShown")
    }

    private func importSavedSources() {
        let imported = DriftSourceBackup.parse(backupText)
        guard !imported.isEmpty else {
            connectionStatus = DriftUILanguage.text("pasteBackupFirst")
            return
        }
        for source in imported {
            savedSources = TVPlaylistStore.saveSavedSource(TVSavedSource(
                id: UUID().uuidString,
                name: source.name,
                kind: source.type == "xtream" ? .xtream : .playlist,
                playlistURL: source.playlistUrl ?? "",
                xmltvURL: source.xmltvUrl ?? "",
                serverAddress: source.host ?? "",
                username: source.username ?? "",
                password: ""
            ))
        }
        connectionStatus = DriftUILanguage.format("importedSources", imported.count)
    }

    @MainActor
    private func loadExternalSubtitle() async {
        guard TVPlaylistStore.isSafeHTTPSURL(subtitleURL), let url = URL(string: subtitleURL) else {
            playbackError = DriftUILanguage.text("httpsSubtitleOnly")
            return
        }
        do {
            let (data, _) = try await URLSession.shared.data(from: url)
            guard let text = String(data: data, encoding: .utf8) else {
                playbackError = DriftUILanguage.text("subtitleUtf8")
                return
            }
            externalSubtitleCues = DriftSubtitleParser.parse(text)
            playbackError = nil
        } catch {
            playbackError = error.localizedDescription
        }
    }

    private static func attribute(_ name: String, in line: String) -> String? {
        guard let keyRange = line.range(of: name + "=\"") else { return nil }
        let valueStart = keyRange.upperBound
        guard let valueEnd = line[valueStart...].firstIndex(of: "\"") else { return nil }
        return String(line[valueStart..<valueEnd])
    }

    /// Hash catalogue IDs before persisting them because stream URLs can contain credentials.
    private func favoriteKey(for entry: TVPlaylistEntry) -> String {
        SHA256.hash(data: Data(entry.id.utf8))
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
        TVProfileStore.saveFavoriteIDs(favoriteIDs, profileID: activeProfileID)
    }

    private func isVOD(_ entry: TVPlaylistEntry) -> Bool {
        let path = entry.streamURL?.path.lowercased() ?? ""
        return path.contains("/movie/") || path.contains("/series/") || isShowingEpisodes || librarySection == "Movies" || librarySection == "Series"
    }

    private func openTVItem(_ entry: TVPlaylistEntry) {
        if let seriesID = entry.seriesID {
            Task { await loadEpisodes(seriesID: seriesID, seriesName: entry.name) }
            return
        }
        if isVOD(entry) {
            let progress = watchProgressSeconds[favoriteKey(for: entry)] ?? 0
            if isShowingEpisodes, progress > 30 {
                continuePromptEntry = entry
                return
            }
            detailsPlot = nil
            detailsTrailerURL = entry.trailerURL
            detailsEntry = entry
            return
        }
        play(entry)
    }

    private var tvSearchResults: [(id: String, title: String)] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard query.count >= 3 else { return [] }
        return tvLibraryEntries
            .filter { $0.name.localizedCaseInsensitiveContains(query) || $0.category.localizedCaseInsensitiveContains(query) }
            .prefix(24)
            .map { (id: $0.id, title: $0.name) }
    }

    @MainActor
    private func loadTVMovieDetails(_ entry: TVPlaylistEntry) async {
        detailsPlot = nil
        detailsTrailerURL = entry.trailerURL
        guard entry.id.contains(":movie:"),
              let credentials = activeXtreamCredentials ?? TVPlaylistStore.loadXtreamCredentials() else { return }
        let streamID = entry.id.split(separator: ":").last.map(String.init) ?? ""
        guard !streamID.isEmpty else { return }
        do {
            let service = try XtreamService(
                serverAddress: credentials.serverAddress,
                username: credentials.username,
                password: credentials.password
            )
            let info = try await service.loadVodInfo(streamID: streamID)
            guard detailsEntry?.id == entry.id else { return }
            detailsPlot = info.plot
            detailsTrailerURL = info.trailerURL ?? entry.trailerURL
        } catch {
            detailsTrailerURL = entry.trailerURL
        }
    }

    private func play(_ entry: TVPlaylistEntry, fromBeginning: Bool = false) {
        guard licensing.playbackAllowed else {
            showPremiumActivation = true
            errorMessage = "Your DRIFT trial or licence has ended. Activate Premium to play. Saved playlists stay on this Apple TV."
            return
        }
        guard let streamURL = entry.streamURL else { return }
        previewPlayer.pause()
        if isKidsProfile && TVAdultContentPolicy.isAdultContent(title: entry.name, category: entry.category) {
            errorMessage = DriftUILanguage.text("kidsHidden")
            return
        }
        stopPlayback()
        selectedEntry = entry
        playingEntry = entry
        playbackError = nil
        playbackRetryCount = 0
        playbackRetryTask?.cancel()
        playbackRetryTask = nil
        let next = AVPlayer(url: streamURL)
        next.automaticallyWaitsToMinimizeStalling = true
        player = next
        mediaSelectionGeneration += 1
        let generation = mediaSelectionGeneration
        audioSelectionGroup = nil
        subtitleSelectionGroup = nil
        Task { await loadMediaSelectionGroups(for: next.currentItem, generation: generation) }
        let key = favoriteKey(for: entry)
        recordedPlaybackKey = nil
        activePlaybackKey = key
        if !fromBeginning, let resumeSeconds = watchProgressSeconds[key], resumeSeconds > 30 {
            next.seek(to: CMTime(seconds: resumeSeconds, preferredTimescale: 600))
        } else if fromBeginning {
            watchProgressSeconds.removeValue(forKey: key)
            TVProfileStore.saveWatchProgress(watchProgressSeconds, profileID: activeProfileID)
        }
        _ = next.addPeriodicTimeObserver(
            forInterval: CMTime(seconds: 0.25, preferredTimescale: 600),
            queue: .main
        ) { time in
            externalSubtitleText = DriftSubtitleParser.text(at: time.seconds, in: externalSubtitleCues)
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
                TVProfileStore.saveWatchProgress(watchProgressSeconds, profileID: activeProfileID)
            }
        }
        playbackTimeObserver = observer
        next.play()
    }

    @MainActor
    private func loadMediaSelectionGroups(
        for item: AVPlayerItem?,
        generation: Int
    ) async {
        guard let item else { return }
        do {
            let group = try await item.asset.loadMediaSelectionGroup(for: .audible)
            guard generation == mediaSelectionGeneration else { return }
            audioSelectionGroup = group
        } catch {
            guard generation == mediaSelectionGeneration else { return }
            audioSelectionGroup = nil
        }
        do {
            let group = try await item.asset.loadMediaSelectionGroup(for: .legible)
            guard generation == mediaSelectionGeneration else { return }
            subtitleSelectionGroup = group
        } catch {
            guard generation == mediaSelectionGeneration else { return }
            subtitleSelectionGroup = nil
        }
    }

    private func recordRecentlyWatched(_ entry: TVPlaylistEntry) {
        let key = favoriteKey(for: entry)
        recentlyWatchedIDs.removeAll { $0 == key }
        recentlyWatchedIDs.insert(key, at: 0)
        if recentlyWatchedIDs.count > 50 {
            recentlyWatchedIDs = Array(recentlyWatchedIDs.prefix(50))
        }
        TVProfileStore.saveRecentlyWatched(recentlyWatchedIDs, profileID: activeProfileID)
    }

    private func stopPlayback() {
        mediaSelectionGeneration += 1
        if let key = activePlaybackKey, let player {
            let position = player.currentTime().seconds
            let duration = player.currentItem?.duration.seconds ?? .nan
            if position.isFinite, position > 0, duration.isFinite, duration > 0 {
                if duration - position <= 60 {
                    watchProgressSeconds.removeValue(forKey: key)
                } else {
                    watchProgressSeconds[key] = position
                }
                TVProfileStore.saveWatchProgress(watchProgressSeconds, profileID: activeProfileID)
            }
        }
        if let token = playbackTimeObserver, let player {
            player.removeTimeObserver(token)
            playbackTimeObserver = nil
        }
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        player = nil
        audioSelectionGroup = nil
        subtitleSelectionGroup = nil
        activePlaybackKey = nil
        playbackRetryTask?.cancel()
        playbackRetryTask = nil
        playingEntry = nil
        playbackError = nil
        playbackRetryCount = 0
    }

    private func scheduleTVPlaybackRetry(message: String) {
        guard playbackRetryCount < TVPlaybackRetryPolicy.maximumAttempts else {
            playbackError = message
            return
        }
        playbackRetryCount += 1
        let attempt = playbackRetryCount
        playbackError = DriftUILanguage.format("retryingInterrupted", attempt, TVPlaybackRetryPolicy.maximumAttempts)
        let entry = playingEntry
        playbackRetryTask?.cancel()
        playbackRetryTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: TVPlaybackRetryPolicy.delayNanoseconds(forAttempt: attempt))
            guard !Task.isCancelled, let entry else { return }
            restartTVPlayback(entry)
        }
    }

    private func restartTVPlayback(_ entry: TVPlaylistEntry) {
        guard licensing.playbackAllowed else {
            stopPlayback()
            showPremiumActivation = true
            return
        }
        guard let streamURL = entry.streamURL else { return }
        if let token = playbackTimeObserver, let player {
            player.removeTimeObserver(token)
            playbackTimeObserver = nil
        }
        player?.pause()
        player?.replaceCurrentItem(with: nil)
        let next = AVPlayer(url: streamURL)
        next.automaticallyWaitsToMinimizeStalling = true
        player = next
        mediaSelectionGeneration += 1
        let generation = mediaSelectionGeneration
        Task { await loadMediaSelectionGroups(for: next.currentItem, generation: generation) }
        let key = favoriteKey(for: entry)
        if let resumeSeconds = watchProgressSeconds[key], resumeSeconds > 30 {
            next.seek(to: CMTime(seconds: resumeSeconds, preferredTimescale: 600))
        }
        next.play()
    }

    private var tvProfileEditor: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(DriftUILanguage.text("profiles")).font(.title.bold())
            Text(DriftUILanguage.text("profilesBody"))
                .foregroundStyle(.secondary)
            ForEach(profiles) { profile in
                Button {
                    requestProfileSwitch(profile.id)
                } label: {
                    HStack {
                        Text(profile.name)
                        Spacer()
                        if profile.id == activeProfileID {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            }
            TextField(DriftUILanguage.text("newProfile"), text: $newProfileName)
            Button(DriftUILanguage.text("addProfile")) { addProfile() }
                .disabled(profiles.count >= TVProfileStore.maximumProfiles)
            Button(DriftUILanguage.text("renameProfile")) { renameActiveProfile() }
            Button(isKidsProfile ? DriftUILanguage.text("disableKids") : DriftUILanguage.text("enableKids")) { requestKidsModeToggle() }
            Button(TVKidsModePINStore.hasPIN ? DriftUILanguage.text("changeKidsPin") : DriftUILanguage.text("setKidsPin")) {
                beginKidsPINPrompt("setup")
            }
            if activeProfileID != TVProfileStore.defaultProfile.id {
                Button(DriftUILanguage.text("deleteProfile"), role: .destructive) { requestDeleteProfile() }
            }
            Button(DriftUILanguage.text("close")) { showProfileEditor = false }
        }
        .padding(48)
    }

    private var tvKidsPINPrompt: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(kidsPINMode == "setup" ? DriftUILanguage.text("setKidsPin") : DriftUILanguage.text("enterKidsPin")).font(.title.bold())
            Text(kidsPINMode == "setup"
                 ? DriftUILanguage.text("pinKeychainTv")
                 : DriftUILanguage.text("kidsStayOn"))
                .foregroundStyle(.secondary)
            SecureField("PIN", text: $kidsPINValue)
            if kidsPINMode == "setup" {
                SecureField(DriftUILanguage.text("confirmPin"), text: $kidsPINConfirmation)
            }
            HStack {
                Button(DriftUILanguage.text("cancel")) {
                    showKidsPINPrompt = false
                    kidsPINValue = ""
                    kidsPINConfirmation = ""
                    pendingProfileID = nil
                }
                Button(kidsPINMode == "setup" ? DriftUILanguage.text("savePin") : DriftUILanguage.text("unlock")) { submitKidsPIN() }
            }
        }
        .padding(48)
    }

    private func requestProfileSwitch(_ profileID: String) {
        guard profiles.contains(where: { $0.id == profileID }), profileID != activeProfileID else { return }
        if isKidsProfile {
            pendingProfileID = profileID
            beginKidsPINPrompt("leave")
            return
        }
        activateProfile(profileID)
    }

    private func activateProfile(_ profileID: String) {
        guard profiles.contains(where: { $0.id == profileID }) else { return }
        stopPlayback()
        selectedEntry = nil
        activeProfileID = profileID
        TVProfileStore.saveActiveProfileID(profileID)
        favoriteIDs = TVProfileStore.loadFavoriteIDs(profileID: profileID)
        recentlyWatchedIDs = TVProfileStore.loadRecentlyWatched(profileID: profileID)
        watchProgressSeconds = TVProfileStore.loadWatchProgress(profileID: profileID)
        favoritesOnly = false
        recentlyWatchedOnly = false
        continueWatchingOnly = false
        selectedCategory = "All"
        searchText = ""
        showProfileEditor = false
    }

    private func addProfile() {
        guard let name = TVProfileStore.validatedName(newProfileName) else {
            errorMessage = DriftUILanguage.text("profileNameRange")
            return
        }
        guard profiles.count < TVProfileStore.maximumProfiles else {
            errorMessage = DriftUILanguage.text("profileLimitDevice")
            return
        }
        guard !profiles.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else {
            errorMessage = DriftUILanguage.text("profileNameExists")
            return
        }
        let profile = TVProfile(id: UUID().uuidString, name: name)
        profiles.append(profile)
        TVProfileStore.saveProfiles(profiles)
        newProfileName = ""
        activateProfile(profile.id)
    }

    private func renameActiveProfile() {
        guard let name = TVProfileStore.validatedName(newProfileName),
              let index = profiles.firstIndex(where: { $0.id == activeProfileID }) else {
            errorMessage = DriftUILanguage.text("profileNameRange")
            return
        }
        guard !profiles.contains(where: {
            $0.id != activeProfileID && $0.name.caseInsensitiveCompare(name) == .orderedSame
        }) else {
            errorMessage = DriftUILanguage.text("profileNameExists")
            return
        }
        profiles[index].name = name
        TVProfileStore.saveProfiles(profiles)
        newProfileName = ""
    }

    private func requestDeleteProfile() {
        guard activeProfileID != TVProfileStore.defaultProfile.id else { return }
        if isKidsProfile {
            beginKidsPINPrompt("delete")
            return
        }
        deleteActiveProfile()
    }

    private func deleteActiveProfile() {
        guard activeProfileID != TVProfileStore.defaultProfile.id else { return }
        let deletedID = activeProfileID
        profiles.removeAll { $0.id == deletedID }
        TVProfileStore.saveProfiles(profiles)
        TVProfileStore.deleteProfileData(profileID: deletedID)
        kidsProfileIDs = TVProfileStore.loadKidsProfileIDs()
        activateProfile(TVProfileStore.defaultProfile.id)
    }

    private func requestKidsModeToggle() {
        if isKidsProfile {
            beginKidsPINPrompt("disable")
            return
        }
        toggleKidsMode()
    }

    private func beginKidsPINPrompt(_ mode: String) {
        kidsPINValue = ""
        kidsPINConfirmation = ""
        if mode == "setup", TVKidsModePINStore.hasPIN {
            kidsPINMode = "confirm"
            showKidsPINPrompt = true
            return
        }
        if mode != "setup", !TVKidsModePINStore.hasPIN {
            kidsPINMode = "setup"
            showKidsPINPrompt = true
            errorMessage = DriftUILanguage.text("kidsPinRequiredOff")
            return
        }
        kidsPINMode = mode
        showKidsPINPrompt = true
    }

    private func submitKidsPIN() {
        if kidsPINMode == "setup" {
            guard kidsPINValue == kidsPINConfirmation, TVKidsModePINStore.save(kidsPINValue) else {
                errorMessage = DriftUILanguage.text("pinInvalid")
                return
            }
            showKidsPINPrompt = false
            kidsPINValue = ""
            kidsPINConfirmation = ""
            return
        }
        guard TVKidsModePINStore.verify(kidsPINValue) else {
            errorMessage = DriftUILanguage.text("pinIncorrectKids")
            return
        }
        if kidsPINMode == "confirm" {
            kidsPINValue = ""
            kidsPINConfirmation = ""
            kidsPINMode = "setup"
            return
        }
        showKidsPINPrompt = false
        kidsPINValue = ""
        switch kidsPINMode {
        case "disable":
            toggleKidsMode()
        case "leave":
            if let pendingProfileID { activateProfile(pendingProfileID) }
        case "delete":
            deleteActiveProfile()
        default:
            break
        }
        pendingProfileID = nil
    }

    private func toggleKidsMode() {
        let enabled = !isKidsProfile
        TVProfileStore.setKidsMode(enabled, profileID: activeProfileID)
        kidsProfileIDs = TVProfileStore.loadKidsProfileIDs()
        if enabled {
            if let selectedEntry,
               TVAdultContentPolicy.isAdultContent(title: selectedEntry.name, category: selectedEntry.category) {
                self.selectedEntry = nil
            }
            if isShowingEpisodes {
                entries = seriesEntries.filter {
                    !TVAdultContentPolicy.isAdultContent(title: $0.name, category: $0.category)
                }
            }
        }
        selectedCategory = "All"
    }
}


/// Stores provider addresses and credentials in the device-only Keychain.
private enum TVPlaylistStore {
    private static let service = "com.drift.iptvplayer.tvOS"
    private static let account = "active-playlist-url"
    private static let xtreamAccount = "active-xtream-credentials"

    static func xtreamSourceScope(serverAddress: String, username: String) -> String {
        SHA256.hash(data: Data("\(serverAddress)\n\(username)".utf8))
            .map { String(format: "%02x", $0) }
            .joined()
    }

    static func loadXtreamCredentials() -> TVXtreamCredentials? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: xtreamAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data,
              let credentials = try? JSONDecoder().decode(TVXtreamCredentials.self, from: data),
              isSafeHTTPSURL(credentials.serverAddress),
              !credentials.username.isEmpty,
              !credentials.password.isEmpty else { return nil }
        return credentials
    }

    static func saveXtreamCredentials(_ credentials: TVXtreamCredentials) throws {
        guard isSafeHTTPSURL(credentials.serverAddress),
              !credentials.username.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !credentials.password.isEmpty else {
            throw TVCredentialStoreError.invalidCredentials
        }
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: xtreamAccount
        ]
        SecItemDelete(query as CFDictionary)
        var item = query
        item[kSecValueData as String] = try JSONEncoder().encode(credentials)
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(item as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw TVCredentialStoreError.saveFailed(status)
        }
    }

    static func isSafeHTTPSURL(_ value: String) -> Bool {
        guard let components = URLComponents(string: value),
              let scheme = components.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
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

    static let maximumSavedSources = 8
    private static let savedSourcesAccount = "saved-sources-v1"

    static func loadSavedSources() -> [TVSavedSource] {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: savedSourcesAccount,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        if SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
           let data = result as? Data,
           let sources = try? JSONDecoder().decode([TVSavedSource].self, from: data) {
            return Array(sources.prefix(maximumSavedSources))
        }
        var migrated: [TVSavedSource] = []
        let playlist = load()
        if !playlist.isEmpty {
            migrated.append(TVSavedSource(
                id: UUID().uuidString,
                name: "",
                kind: .playlist,
                playlistURL: playlist,
                xmltvURL: loadGuideURL(),
                serverAddress: "",
                username: "",
                password: ""
            ))
        }
        if let credentials = loadXtreamCredentials() {
            migrated.append(TVSavedSource(
                id: UUID().uuidString,
                name: "",
                kind: .xtream,
                playlistURL: "",
                xmltvURL: loadGuideURL(),
                serverAddress: credentials.serverAddress,
                username: credentials.username,
                password: credentials.password
            ))
        }
        return migrated
    }

    static func saveSavedSource(_ source: TVSavedSource) -> [TVSavedSource] {
        var sources = loadSavedSources().filter { existing in
            if existing.id == source.id { return false }
            if source.kind == .playlist {
                return !(existing.kind == .playlist && existing.playlistURL == source.playlistURL)
            }
            return !(existing.kind == .xtream
                && existing.serverAddress.caseInsensitiveCompare(source.serverAddress) == .orderedSame
                && existing.username == source.username)
        }
        sources.insert(source, at: 0)
        sources = Array(sources.prefix(maximumSavedSources))
        persistSavedSources(sources)
        return sources
    }

    static func deleteSavedSource(id: String) -> [TVSavedSource] {
        let sources = loadSavedSources().filter { $0.id != id }
        persistSavedSources(sources)
        return sources
    }

    private static func persistSavedSources(_ sources: [TVSavedSource]) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: savedSourcesAccount
        ]
        SecItemDelete(query as CFDictionary)
        guard let data = try? JSONEncoder().encode(sources) else { return }
        var item = query
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(item as CFDictionary, nil)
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

private enum TVCredentialStoreError: LocalizedError {
    case invalidCredentials
    case saveFailed(OSStatus)

    var errorDescription: String? {
        switch self {
        case .invalidCredentials:
            return DriftUILanguage.text("xtreamCredsInvalid")
        case .saveFailed:
            return DriftUILanguage.text("xtreamKeychainFailed")
        }
    }
}

private enum TVGuideParser {
    static func parse(
        data: Data,
        channelIDs: Set<String>,
        now: Date
    ) throws -> [String: TVProgrammeSchedule] {
        let xmlParser = XMLParser(data: data)
        let delegate = XMLTVParserDelegate(channelIDs: channelIDs)
        xmlParser.delegate = delegate
        xmlParser.shouldResolveExternalEntities = false
        guard xmlParser.parse() else { throw TVGuideError.invalidXML }

        return schedules(from: Dictionary(grouping: delegate.programmes, by: \.channelID), now: now)
    }

    static func schedules(
        from programmesByChannel: [String: [EPGProgramme]],
        now: Date
    ) -> [String: TVProgrammeSchedule] {
        programmesByChannel.mapValues { programmes in
            let sorted = programmes.sorted { $0.start < $1.start }
            let currentIndex = sorted.firstIndex { $0.start <= now && now < $0.stop }
            let current = currentIndex.map { sorted[$0] }
            let next: EPGProgramme?
            if let current {
                next = sorted.first { $0.start >= current.stop }
            } else {
                next = sorted.first { $0.start > now }
            }
            return TVProgrammeSchedule(
                now: current.map { TVProgramme(title: $0.title, start: $0.start, stop: $0.stop, description: $0.description) },
                next: next.map { TVProgramme(title: $0.title, start: $0.start, stop: $0.stop, description: $0.description) },
                programmes: sorted.map { TVProgramme(title: $0.title, start: $0.start, stop: $0.stop, description: $0.description) }
            )
        }
    }
}

private enum TVGuideError: LocalizedError {
    case invalidResponse
    case tooLarge
    case invalidXML

    var errorDescription: String? {
        switch self {
        case .invalidResponse: return DriftUILanguage.text("guideBadResponse")
        case .tooLarge: return DriftUILanguage.text("xmltvLimit25")
        case .invalidXML: return DriftUILanguage.text("xmltvMalformed")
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
        case .invalidResponse: return DriftUILanguage.text("badResponse")
        case .tooLarge: return DriftUILanguage.text("playlistLimit25")
        case .invalidEncoding: return DriftUILanguage.text("playlistUtf8")
        case .empty: return DriftUILanguage.text("httpsPlayableEmpty")
        }
    }
}

private struct TVPlayerSurface: UIViewRepresentable {
    let player: AVPlayer
    let gravity: AVLayerVideoGravity

    func makeUIView(context: Context) -> TVPlayerSurfaceView {
        let view = TVPlayerSurfaceView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = gravity
        return view
    }

    func updateUIView(_ uiView: TVPlayerSurfaceView, context: Context) {
        uiView.playerLayer.player = player
        uiView.playerLayer.videoGravity = gravity
    }
}

private final class TVPlayerSurfaceView: UIView {
    override class var layerClass: AnyClass { AVPlayerLayer.self }
    var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
}
