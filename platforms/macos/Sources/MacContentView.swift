import AppKit
import AVKit
import CoreImage
import CoreImage.CIFilterBuiltins
import CryptoKit
import Security
import DRIFTmacOSCore
import SwiftUI
import UniformTypeIdentifiers

private enum MacMediaKind {
    case live, movie, episode
}

private struct MacChannel: Identifiable {
    let id: String
    let name: String
    let group: String
    let url: URL
    let epgChannelID: String?
    let logoURL: URL?
    let kind: MacMediaKind
    let seriesID: String?
    var metadata: [String: String] = [:]
}

struct MacContentView: View {
    @State private var playlistAddress = ""
    @State private var epgAddress = ""
    @State private var sourceMode = "M3U"
    @State private var section = "Live"
    @State private var xtreamServer = ""
    @State private var xtreamUsername = ""
    @State private var xtreamPassword = ""
    @State private var savedSources: [MacSavedSource] = MacCredentialStore.loadAll()
    @State private var selectedSavedSourceID = MacCredentialStore.load()?.id ?? ""
    @State private var sourceName = MacCredentialStore.load()?.name ?? ""
    @State private var epgByChannel: [String: [MacEPGProgramme]] = [:]
    @State private var channels: [MacChannel] = []
    @State private var seriesCatalogue: [MacXtreamSeriesItem] = []
    @State private var openSeries: MacXtreamSeriesItem?
    @State private var selectedChannelID: String?
    @State private var searchText = ""
    @State private var category = "All"
    @State private var errorMessage: String?
    @State private var importNote: String?
    @State private var isLoading = false
    @State private var player = AVPlayer()
    @State private var audioSelectionGroup: AVMediaSelectionGroup?
    @State private var subtitleSelectionGroup: AVMediaSelectionGroup?
    @State private var aspectMode: ContentMode = .fit
    @State private var showImporter = false
    @State private var showPremiumActivation = false
    @State private var showHelp = false
    @State private var playbackRate = 1.0
    @State private var connectionStatus: String?
    @State private var isTestingConnection = false
    @State private var searchHistory = UserDefaults.standard.stringArray(forKey: "drift.macos.searchHistory") ?? []
    @State private var autoRefreshEnabled = UserDefaults.standard.bool(forKey: "drift.macos.autoRefresh")
    @State private var uiLanguage = DriftUILanguage.current()
    @State private var showGuide = false
    @State private var showSourceImporter = false
    @State private var exportedBackup = ""
    @State private var showSourceExporter = false
    @State private var showSubtitleImporter = false
    @State private var externalSubtitleCues: [DriftSubtitleParser.Cue] = []
    @State private var externalSubtitleText: String?
    @State private var subtitleTimer: Timer?
    @State private var profiles = UserDefaults.standard.stringArray(forKey: "drift.macos.profiles") ?? ["default"]
    @State private var activeProfileID = UserDefaults.standard.stringArray(forKey: "drift.macos.profiles")?.first ?? "default"
    @State private var newProfileName = ""
    @State private var kidsModeEnabled = UserDefaults.standard.bool(forKey: "drift.macos.kids.default")
    @State private var kidsPINAction: KidsPINAction?
    @State private var kidsPINValue = ""
    @State private var kidsPINConfirmation = ""
    @State private var kidsPINError: String?
    @State private var favouritesOnly = false
    @State private var continueOnly = false
    @State private var progressTimer: Timer?
    @State private var playbackRetryCount = 0
    @State private var playbackRetryTask: Task<Void, Never>?
    @State private var libraryRevision = 0
    @State private var showHome = true
    @State private var radiosOnly = false
    @State private var showUploadSheet = false
    @State private var showLanguageSheet = false
    @State private var showExitConfirm = false
    @State private var showSettingsModal = false
    @State private var showInfoModal = false
    @State private var showSearchModal = false
    @State private var showPlayerOverlay = false
    @State private var detailsChannel: MacChannel?
    @State private var continuePromptChannel: MacChannel?
    @State private var showChoosePlaylist = false
    @State private var uploadKind = "Link"
    @State private var libraryFilter = "All"
    @State private var playLastChannel = UserDefaults.standard.bool(forKey: "drift.macos.playLastChannel")
    @State private var sortCategoriesAZ = UserDefaults.standard.bool(forKey: "drift.macos.sortCategoriesAZ")
    @State private var sortContentAZ = UserDefaults.standard.bool(forKey: "drift.macos.sortContentAZ")
    @State private var searchWithinCategory = UserDefaults.standard.object(forKey: "drift.macos.searchWithinCategory") as? Bool ?? true
    @State private var lastRefreshAt = UserDefaults.standard.object(forKey: "drift.macos.lastRefresh") as? Date
    @StateObject private var licensing = AppleLicensingService(platform: "macos")
    private let library = MacLibraryStore()

    private let driftNavy = Color(red: 0.031, green: 0.043, blue: 0.094)
    private let driftCyan = Color(red: 0.349, green: 0.835, blue: 0.902)
    private let driftBlue = Color(red: 0.157, green: 0.392, blue: 0.941)
    private let driftPanel = Color(red: 0.08, green: 0.11, blue: 0.20)

    private var filteredChannels: [MacChannel] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let favourites = library.favouriteIDs(profileID: activeProfileID)
        let recent = Set(library.recentlyWatched(profileID: activeProfileID))
        let progress = library.watchProgress(profileID: activeProfileID)
        var result = channels.filter { channel in
            if kidsModeEnabled && isAdultContent(title: channel.name, category: channel.group) { return false }
            switch section {
            case "Movies": if channel.kind != .movie { return false }
            case "Series":
                if channel.kind != .episode { return false }
                if let openSeries, channel.seriesID != openSeries.id { return false }
            default:
                if channel.kind != .live { return false }
                if radiosOnly {
                    let haystack = "\(channel.name) \(channel.group)".lowercased()
                    if !(haystack.contains("radio") || haystack.contains("ραδι") || haystack.contains("radyo")) { return false }
                }
            }
            if libraryFilter == "Favourites" && !favourites.contains(channel.id) { return false }
            if libraryFilter == "Recently Watched" && !recent.contains(channel.id) { return false }
            if libraryFilter == "All", category != "All", category != "Recently Added", channel.group != category { return false }
            let applySearch = searchWithinCategory || category == "All" || libraryFilter != "All"
            let matchesSearch = !applySearch || query.isEmpty
                || channel.name.localizedCaseInsensitiveContains(query)
                || channel.group.localizedCaseInsensitiveContains(query)
            let matchesFavourite = !favouritesOnly || favourites.contains(channel.id)
            let matchesContinue = !continueOnly || (channel.kind != .live && progress[channel.id]?.isResumeCandidate == true)
            return matchesSearch && matchesFavourite && matchesContinue
        }
        if sortContentAZ {
            result.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        return result
    }

    private var filteredSeries: [MacXtreamSeriesItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let favourites = library.favouriteIDs(profileID: activeProfileID)
        let progress = library.watchProgress(profileID: activeProfileID)
        var result = seriesCatalogue.filter { series in
            if kidsModeEnabled && isAdultContent(title: series.name, category: series.group) { return false }
            if libraryFilter == "Favourites" && !favourites.contains("xtream-series-\(series.id)") { return false }
            if libraryFilter == "All", category != "All", category != "Recently Added", series.group != category { return false }
            let applySearch = searchWithinCategory || category == "All" || libraryFilter != "All"
            let matchesSearch = !applySearch || query.isEmpty
                || series.name.localizedCaseInsensitiveContains(query)
                || series.group.localizedCaseInsensitiveContains(query)
            let matchesFavourite = !favouritesOnly || favourites.contains("xtream-series-\(series.id)")
            let matchesContinue = !continueOnly || channels.contains {
                $0.seriesID == series.id && progress[$0.id]?.isResumeCandidate == true
            }
            return matchesSearch && matchesFavourite && matchesContinue
        }
        if sortContentAZ {
            result.sort { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
        }
        return result
    }

    private var showingSeriesCatalogue: Bool {
        section == "Series" && openSeries == nil && !seriesCatalogue.isEmpty
    }

    private var categories: [String] {
        let groups: [String]
        if showingSeriesCatalogue {
            groups = seriesCatalogue.map(\.group)
        } else {
            groups = channels.filter { channel in
                switch section {
                case "Movies": channel.kind == .movie
                case "Series": channel.kind == .episode
                default: channel.kind == .live
                }
            }.map(\.group)
        }
        let unique = Array(Set(groups.filter { !$0.isEmpty }))
        let ordered = sortCategoriesAZ ? unique.sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending } : unique
        return ["All"] + ordered
    }

    private var categoryRows: [(name: String, total: Int)] {
        var rows: [(String, Int)] = []
        if section == "Movies" || section == "Series" {
            rows.append(("Recently Added", sectionItemCount))
            rows.append(("Recently Watched", recentlyWatchedCount))
        } else {
            rows.append(("Favourites List", favouriteCount))
        }
        for name in categories where name != "All" {
            rows.append((name, countForCategory(name)))
        }
        return rows
    }

    private var sectionItemCount: Int {
        if showingSeriesCatalogue { return seriesCatalogue.count }
        return channels.filter { channel in
            switch section {
            case "Movies": channel.kind == .movie
            case "Series": channel.kind == .episode
            default: channel.kind == .live
            }
        }.count
    }

    private var recentlyWatchedCount: Int {
        let recent = Set(library.recentlyWatched(profileID: activeProfileID))
        if showingSeriesCatalogue {
            return seriesCatalogue.filter { recent.contains("xtream-series-\($0.id)") }.count
        }
        return channels.filter { recent.contains($0.id) && matchesSection($0) }.count
    }

    private var favouriteCount: Int {
        let favourites = library.favouriteIDs(profileID: activeProfileID)
        return channels.filter { favourites.contains($0.id) && matchesSection($0) }.count
    }

    private func matchesSection(_ channel: MacChannel) -> Bool {
        switch section {
        case "Movies": return channel.kind == .movie
        case "Series": return channel.kind == .episode
        default: return channel.kind == .live
        }
    }

    private func countForCategory(_ name: String) -> Int {
        if showingSeriesCatalogue {
            return seriesCatalogue.filter { $0.group == name }.count
        }
        return channels.filter { matchesSection($0) && $0.group == name }.count
    }

    private var selectedChannel: MacChannel? {
        channels.first { $0.id == selectedChannelID }
    }

    var body: some View {
        ZStack {
            Group {
                if channels.isEmpty {
                    if !savedSources.isEmpty && !showUploadSheet {
                        macChoosePlaylistScreen
                    } else {
                        macSetupScreen
                    }
                } else if showHome {
                    macHomeDashboard
                } else {
                    macLibraryChrome
                }
            }
            if showLanguageSheet { macLanguageModal }
            if showExitConfirm { macExitModal }
            if showUploadSheet { macUploadModal }
            if showSettingsModal { macSettingsModal }
            if showInfoModal { macInfoModal }
            if showSearchModal { macSearchModal }
            if showPlayerOverlay { macPlayerOverlay }
            if let detailsChannel { macDetailsModal(detailsChannel) }
            if let continuePromptChannel { macContinueModal(continuePromptChannel) }
            if isLoading { macLoadingOverlay }
        }
        .background(driftNavy)
        .onAppear {
            restoreSavedSource()
            Task { await licensing.register() }
        }
        .sheet(isPresented: $showPremiumActivation) {
            ApplePremiumActivationView(platform: "macos")
        }
        .sheet(isPresented: $showHelp) {
            VStack(alignment: .leading, spacing: 12) {
                Text(DriftUILanguage.text("help")).font(.title2.bold())
                Text(DriftUILanguage.text("helpBody"))
                Button(DriftUILanguage.text("close")) { showHelp = false }
            }
            .padding(24)
            .frame(minWidth: 420)
        }
        .sheet(isPresented: $showGuide) {
            VStack(alignment: .leading, spacing: 12) {
                Text(selectedChannel?.name ?? DriftUILanguage.text("guide")).font(.title2.bold())
                List(selectedChannel.flatMap { channel in channel.epgChannelID.flatMap { epgByChannel[$0] } } ?? []) { programme in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(programme.title).font(.headline)
                        Text("\(programme.start.formatted(date: .omitted, time: .shortened)) – \(programme.stop.formatted(date: .omitted, time: .shortened))")
                            .font(.caption).foregroundStyle(.secondary)
                        if !programme.summary.isEmpty { Text(programme.summary) }
                    }
                }
                Button(DriftUILanguage.text("close")) { showGuide = false }
            }
            .padding(24)
            .frame(minWidth: 480, minHeight: 420)
        }
        .sheet(isPresented: $showSourceExporter) {
            VStack(alignment: .leading, spacing: 12) {
                Text(DriftUILanguage.text("backupTitle")).font(.title2.bold())
                TextEditor(text: .constant(exportedBackup)).font(.system(.footnote, design: .monospaced))
                Button(DriftUILanguage.text("close")) { showSourceExporter = false }
            }
            .padding(24)
            .frame(minWidth: 480, minHeight: 360)
        }
        .fileImporter(isPresented: $showSourceImporter, allowedContentTypes: [.json]) { result in
            if case .success(let url) = result { importSavedSources(from: url) }
        }
        .fileImporter(isPresented: $showSubtitleImporter, allowedContentTypes: [.plainText, .data]) { result in
            if case .success(let url) = result,
               let raw = try? String(contentsOf: url, encoding: .utf8) {
                externalSubtitleCues = DriftSubtitleParser.parse(raw)
            }
        }
        .task(id: autoRefreshEnabled) {
            guard autoRefreshEnabled else { return }
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 6 * 60 * 60 * 1_000_000_000)
                if autoRefreshEnabled { await refreshCatalogue() }
            }
        }
        .sheet(item: $kidsPINAction, onDismiss: {
            kidsPINValue = ""
            kidsPINConfirmation = ""
            kidsPINError = nil
        }) { action in
            VStack(alignment: .leading, spacing: 14) {
                Text(action == .setup ? DriftUILanguage.text("setKidsPin") : DriftUILanguage.text("disableKids"))
                    .font(.title2.bold())
                Text(action == .setup
                     ? DriftUILanguage.text("pinHintSetup")
                     : DriftUILanguage.text("pinHintUnlock"))
                    .foregroundStyle(.secondary)
                SecureField("PIN", text: $kidsPINValue)
                    .textFieldStyle(.roundedBorder)
                    .onChange(of: kidsPINValue) { _, value in
                        kidsPINValue = String(value.filter(\.isNumber).prefix(12))
                    }
                if action == .setup {
                    SecureField(DriftUILanguage.text("confirmPin"), text: $kidsPINConfirmation)
                        .textFieldStyle(.roundedBorder)
                        .onChange(of: kidsPINConfirmation) { _, value in
                            kidsPINConfirmation = String(value.filter(\.isNumber).prefix(12))
                        }
                }
                if let kidsPINError {
                    Text(kidsPINError).font(.caption).foregroundStyle(.red)
                }
                HStack {
                    Button(DriftUILanguage.text("cancel"), role: .cancel) { kidsPINAction = nil }
                    Spacer()
                    Button(action == .setup ? DriftUILanguage.text("savePin") : DriftUILanguage.text("unlock")) {
                        if action == .setup {
                            guard (6...12).contains(kidsPINValue.count),
                                  kidsPINValue == kidsPINConfirmation else {
                                kidsPINError = DriftUILanguage.text("pinInvalid")
                                return
                            }
                            do {
                                try KidsModePINStore.save(kidsPINValue)
                                kidsPINAction = nil
                            } catch {
                                kidsPINError = DriftUILanguage.text("pinSaveFailed")
                            }
                        } else {
                            guard KidsModePINStore.verify(kidsPINValue) else {
                                kidsPINError = DriftUILanguage.text("pinIncorrect")
                                return
                            }
                            toggleKidsMode()
                            kidsPINAction = nil
                        }
                    }
                    .keyboardShortcut(.defaultAction)
                    .disabled(kidsPINValue.isEmpty || (action == .setup && kidsPINConfirmation.isEmpty))
                }
            }
            .padding(24)
            .frame(width: 360)
        }
        .fileImporter(isPresented: $showImporter, allowedContentTypes: [.plainText, UTType(filenameExtension: "m3u") ?? .plainText, .data]) { result in
            do {
                let url = try result.get()
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                guard data.count <= playlistByteLimit else { throw PlaylistError.tooLarge }
                let playlistText = String(decoding: data, as: UTF8.self)
                let installed = try installPlaylist(playlistText)
                let bookmark = try url.bookmarkData(options: [.withSecurityScope],
                                                    includingResourceValuesForKeys: nil,
                                                    relativeTo: nil)
                UserDefaults.standard.set(bookmark, forKey: "drift.macos.localPlaylistBookmark")
                if epgAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let guide = installed.epgURL {
                    epgAddress = guide.absoluteString
                }
                Task { await loadGuide(from: epgAddress) }
            } catch {
                errorMessage = localizedMacError(error)
            }
        }
        .alert(DriftUILanguage.text("loadFailed"), isPresented: Binding(
            get: { errorMessage != nil },
            set: { if !$0 { errorMessage = nil } }
        )) {
            Button(DriftUILanguage.text("ok"), role: .cancel) { errorMessage = nil }
        } message: {
            Text(errorMessage ?? DriftUILanguage.text("unknownError"))
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemPlaybackStalled)) { notification in
            retryPlaybackIfNeeded(notification, stalled: true)
        }
        .onReceive(NotificationCenter.default.publisher(for: .AVPlayerItemFailedToPlayToEndTime)) { notification in
            retryPlaybackIfNeeded(notification, stalled: false)
        }
        .onDisappear {
            saveProgress()
            progressTimer?.invalidate()
            progressTimer = nil
            playbackRetryTask?.cancel()
            playbackRetryTask = nil
            player.pause()
        }
        .onChange(of: activeProfileID) { _, profile in
            kidsModeEnabled = UserDefaults.standard.bool(forKey: kidsModeKey(profile))
            favouritesOnly = false
            continueOnly = false
            category = "All"
            libraryFilter = "All"
        }
        .onChange(of: section) { _, _ in
            if !categories.contains(category) { category = "All" }
            libraryFilter = "All"
        }
    }

    private var macSetupScreen: some View {
        VStack(spacing: 16) {
            macBrandHeader
            Image(systemName: "exclamationmark.bubble.fill")
                .font(.system(size: 54))
                .foregroundStyle(.white)
            Text("No playlist is associated with this Device ID")
                .font(.title2.bold())
            Text("Add your playlist in DRIFT. Website upload does not sync into this app yet.")
                .foregroundStyle(.secondary)
            HStack(alignment: .center, spacing: 22) {
                if let qr = macQRImage(licensing.deviceCode) {
                    Image(nsImage: qr)
                        .interpolation(.none)
                        .resizable()
                        .frame(width: 132, height: 132)
                        .background(.white)
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Use this Device ID when adding a playlist")
                        .foregroundStyle(driftBlue)
                    Text("Your Device ID: \(licensing.deviceCode)")
                        .foregroundStyle(driftCyan)
                        .fontWeight(.bold)
                }
            }
            HStack(spacing: 10) {
                macActionButton("Upload your playlist") { showUploadSheet = true }
                macActionButton(DriftUILanguage.text("refresh")) { Task { await refreshCatalogue() } }
                macActionButton("Language (\(uiLanguage.uppercased()))") { showLanguageSheet = true }
                macPowerButton
            }
            if isLoading { ProgressView().controlSize(.small) }
            Spacer()
            macFooter
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(.white)
    }

    private var macChoosePlaylistScreen: some View {
        VStack(spacing: 22) {
            macBrandHeader
            Text("Choose Your Playlist")
                .font(.title.bold())
            HStack(spacing: 28) {
                ForEach(savedSources) { source in
                    Button {
                        applySavedSource(source)
                        Task { await refreshCatalogue() }
                    } label: {
                        Text(localizedSavedSourceName(source))
                            .font(.title3.bold())
                            .multilineTextAlignment(.center)
                            .frame(width: 180, height: 180)
                            .background(Circle().fill(Color.white.opacity(0.001)))
                            .overlay(Circle().stroke(Color.white.opacity(0.55), lineWidth: 1.5))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .frame(maxWidth: .infinity)
            HStack(spacing: 10) {
                macActionButton("Upload your playlist") { showUploadSheet = true }
                macActionButton(DriftUILanguage.text("refresh")) { Task { await refreshCatalogue() } }
                macActionButton("Language (\(uiLanguage.uppercased()))") { showLanguageSheet = true }
                macActionButton("Information") { showInfoModal = true }
                macPowerButton
            }
            if isLoading { ProgressView().controlSize(.small) }
            Spacer()
            macFooter
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(.white)
    }

    private var macBrandHeader: some View {
        HStack(spacing: 12) {
            macLogo(size: 72)
            Text("DRIFT Player").font(.system(size: 40, weight: .bold))
        }
    }

    private func macLogo(size: CGFloat) -> some View {
        Group {
            if let logo = NSImage(named: "drift-logo") ?? NSImage(contentsOfFile: Bundle.main.path(forResource: "drift-logo", ofType: "png") ?? "") {
                Image(nsImage: logo).resizable().scaledToFit().frame(width: size, height: size)
            } else {
                Text("DRIFT").font(.system(size: size * 0.28, weight: .black))
            }
        }
    }

    private var macFooter: some View {
        VStack(spacing: 4) {
            Text("Device ID \(licensing.deviceCode)  ·  Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")  ·  © DRIFT")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text("DRIFT is a media player only, and does not include any channels")
                .font(.caption)
                .foregroundStyle(driftCyan)
        }
    }

    private var macPlaylistStatusCard: some View {
        VStack(spacing: 8) {
            Text("YOUR PLAYLIST LINK STATUS")
                .font(.caption.bold())
                .tracking(1.2)
            HStack(spacing: 10) {
                Text(channels.isEmpty ? "No playlist" : "Playlist saved")
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background((channels.isEmpty ? Color.orange : Color.green).opacity(0.25), in: Capsule())
                Text(licensing.status)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.08), in: Capsule())
            }
            Text("Licence status is for this Device ID. Playlist expiry is shown only when the provider supplies it.")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 28)
        .padding(.vertical, 14)
        .background(Color.black.opacity(0.35), in: RoundedRectangle(cornerRadius: 14))
    }

    private var macLoadingOverlay: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 14) {
                macLogo(size: 72)
                ProgressView()
                    .controlSize(.large)
                Text(section == "Movies" ? "MOVIES" : section == "Series" ? "SERIES" : radiosOnly ? "RADIO" : "LIVE")
                    .font(.title2.bold())
                Text(channels.isEmpty ? "Downloading the list …" : "Reading the list …")
                    .foregroundStyle(.secondary)
                Button("Press BACK to cancel") { isLoading = false }
                    .buttonStyle(.plain)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Color.white.opacity(0.1), in: Capsule())
                    .contentShape(Capsule())
            }
            .padding(28)
            .background(Color(red: 0.08, green: 0.11, blue: 0.20), in: RoundedRectangle(cornerRadius: 18))
            .foregroundStyle(.white)
        }
    }

    private func macActionButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private var macPowerButton: some View {
        Button { showExitConfirm = true } label: {
            Image(systemName: "power")
                .frame(width: 42, height: 36)
                .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 10))
                .contentShape(RoundedRectangle(cornerRadius: 10))
        }
        .buttonStyle(.plain)
    }

    private func macFilledButton(
        _ title: String,
        fill: Color = Color.white.opacity(0.08),
        foreground: Color = .white,
        expands: Bool = true,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Text(title)
                .frame(maxWidth: expands ? .infinity : nil)
                .padding(.horizontal, expands ? 0 : 16)
                .padding(.vertical, expands ? 10 : 8)
                .background(fill, in: RoundedRectangle(cornerRadius: 8))
                .foregroundStyle(foreground)
                .contentShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }

    private var macLanguageModal: some View {
        macModal(title: "Language", wide: true) {
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                ForEach(DriftUILanguage.choices, id: \.0) { choice in
                    macFilledButton(
                        "\(choice.1)  \(choice.0.uppercased())",
                        fill: uiLanguage == choice.0 ? driftCyan : Color.white.opacity(0.08),
                        foreground: uiLanguage == choice.0 ? Color.black : Color.white
                    ) {
                        uiLanguage = choice.0
                        DriftUILanguage.set(choice.0)
                        showLanguageSheet = false
                    }
                }
            }
            macFilledButton(DriftUILanguage.text("close")) { showLanguageSheet = false }
        }
    }

    private var macExitModal: some View {
        macModal(title: "Exit the application") {
            Text("Are you sure you want to close this application?")
                .frame(maxWidth: .infinity)
            HStack {
                macFilledButton("Stay in the App", fill: driftCyan, foreground: .black) { showExitConfirm = false }
                macFilledButton("Exit") { NSApplication.shared.terminate(nil) }
            }
        }
    }

    private var macUploadModal: some View {
        macModal(title: "Upload your playlist") {
            Text("DRIFT supports M3U playlists and Xtream Codes servers.")
                .foregroundStyle(.secondary)
            Text("Your Device ID: \(licensing.deviceCode)")
                .font(.caption)
            Picker("Type", selection: $uploadKind) {
                Text("Link").tag("Link")
                Text("File").tag("File")
                Text("Xtream Code").tag("Xtream")
            }
            .pickerStyle(.segmented)
            TextField(DriftUILanguage.text("sourceName"), text: $sourceName)
            if uploadKind == "Link" {
                TextField(DriftUILanguage.text("playlistUrlMac"), text: $playlistAddress)
            } else if uploadKind == "File" {
                Button(DriftUILanguage.text("importFile")) { showImporter = true }
            } else {
                TextField(DriftUILanguage.text("serverUrl"), text: $xtreamServer)
                TextField(DriftUILanguage.text("username"), text: $xtreamUsername)
                SecureField(DriftUILanguage.text("password"), text: $xtreamPassword)
            }
            HStack {
                Button(DriftUILanguage.text("close")) { showUploadSheet = false }
                Spacer()
                Button("Save") {
                    Task {
                        if uploadKind == "Xtream" {
                            sourceMode = "Xtream"
                            await loadXtream()
                        } else if uploadKind == "Link" {
                            sourceMode = "M3U"
                            await loadRemotePlaylist()
                        }
                        if !channels.isEmpty { showUploadSheet = false }
                    }
                }
                .disabled(isLoading)
            }
        }
    }

    private var macSettingsModal: some View {
        macModal(title: "Settings", wide: true) {
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Play last played channel on startup", isOn: $playLastChannel)
                        .onChange(of: playLastChannel) { _, value in
                            UserDefaults.standard.set(value, forKey: "drift.macos.playLastChannel")
                        }
                    HStack {
                        Text("Sort categories")
                        Spacer()
                        Picker("", selection: $sortCategoriesAZ) {
                            Text("Default").tag(false)
                            Text("A-Z").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 160)
                        .onChange(of: sortCategoriesAZ) { _, value in
                            UserDefaults.standard.set(value, forKey: "drift.macos.sortCategoriesAZ")
                        }
                    }
                    HStack {
                        Text("Sort content list")
                        Spacer()
                        Picker("", selection: $sortContentAZ) {
                            Text("Default").tag(false)
                            Text("A-Z").tag(true)
                        }
                        .pickerStyle(.segmented)
                        .frame(width: 160)
                        .onChange(of: sortContentAZ) { _, value in
                            UserDefaults.standard.set(value, forKey: "drift.macos.sortContentAZ")
                        }
                    }
                    Toggle("Search within the selected category", isOn: $searchWithinCategory)
                        .onChange(of: searchWithinCategory) { _, value in
                            UserDefaults.standard.set(value, forKey: "drift.macos.searchWithinCategory")
                        }
                    Toggle(DriftUILanguage.text("autoRefresh"), isOn: $autoRefreshEnabled)
                        .onChange(of: autoRefreshEnabled) { _, enabled in
                            UserDefaults.standard.set(enabled, forKey: "drift.macos.autoRefresh")
                        }
                    HStack {
                        Button(kidsModeEnabled ? DriftUILanguage.text("kidsOn") : DriftUILanguage.text("kidsOff")) {
                            requestKidsModeToggle()
                        }
                        if !KidsModePINStore.hasPIN {
                            Button(DriftUILanguage.text("setKidsPin")) { kidsPINAction = .setup }
                        }
                    }
                    Picker(DriftUILanguage.text("profile"), selection: $activeProfileID) {
                        ForEach(profiles, id: \.self) { Text($0.capitalized).tag($0) }
                    }
                }
                VStack(spacing: 12) {
                    Image(systemName: "key.fill")
                        .font(.system(size: 42))
                        .foregroundStyle(.white)
                    macFilledButton("Change your PIN", expands: false) {
                        kidsPINAction = KidsModePINStore.hasPIN ? .disable : .setup
                    }
                    Text("Kids Mode uses a 6–12 digit PIN stored on this Mac.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
                .frame(width: 180)
            }
            HStack(spacing: 18) {
                VStack(spacing: 8) {
                    if let qr = macQRImage(licensing.deviceCode) {
                        Image(nsImage: qr).interpolation(.none).resizable().frame(width: 110, height: 110).background(.white)
                    }
                    Text("Add or update playlists").font(.caption)
                    Text("Device ID \(licensing.deviceCode)").font(.caption2).foregroundStyle(driftCyan)
                }
                VStack(spacing: 8) {
                    Image(systemName: "lock.fill").font(.title)
                    macFilledButton("Change your PIN", expands: false) {
                        kidsPINAction = KidsModePINStore.hasPIN ? .disable : .setup
                    }
                    Text("Kids PIN lock. Hardware MAC lock is not used.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
            macFilledButton(DriftUILanguage.text("close")) { showSettingsModal = false }
        }
    }

    private var macInfoModal: some View {
        macModal(title: "Information", wide: true) {
            HStack(alignment: .top, spacing: 0) {
                VStack(alignment: .leading, spacing: 8) {
                    Label("About App", systemImage: "info.circle")
                        .font(.headline)
                    infoRow("Your Device ID", licensing.deviceCode)
                    infoRow("Plan", licensing.status)
                    infoRow("Version", Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Divider().background(Color.white.opacity(0.2)).padding(.horizontal, 12)
                VStack(alignment: .leading, spacing: 8) {
                    Label("About your List", systemImage: "play.rectangle")
                        .font(.headline)
                    infoRow("Playlist name", sourceName.isEmpty ? "DRIFT" : sourceName)
                    if let lastRefreshAt {
                        infoRow("Last refresh", lastRefreshAt.formatted(date: .numeric, time: .shortened))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Divider().background(Color.white.opacity(0.2)).padding(.horizontal, 12)
                VStack(spacing: 8) {
                    if let qr = macQRImage(licensing.deviceCode) {
                        Image(nsImage: qr)
                            .interpolation(.none)
                            .resizable()
                            .frame(width: 140, height: 140)
                            .background(.white)
                    }
                    Text("Add or refresh a playlist in DRIFT with this Device ID")
                        .font(.caption)
                        .multilineTextAlignment(.center)
                }
                .frame(width: 180)
            }
            macFilledButton(DriftUILanguage.text("close")) { showInfoModal = false }
        }
    }

    private func infoRow(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).foregroundStyle(driftCyan).font(.caption.bold())
            Text(value).font(.callout)
        }
    }

    private var macSearchModal: some View {
        macModal(title: "Search", wide: true) {
            TextField(DriftUILanguage.text("search"), text: $searchText)
                .textFieldStyle(.roundedBorder)
                .onSubmit { rememberSearch(); showSearchModal = false }
            let keys = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
            LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 9), spacing: 6) {
                ForEach(keys, id: \.self) { key in
                    Button(String(key)) { searchText.append(key) }
                        .buttonStyle(.plain)
                        .frame(maxWidth: .infinity, minHeight: 32)
                        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(RoundedRectangle(cornerRadius: 6))
                }
                Button("⌫") { if !searchText.isEmpty { searchText.removeLast() } }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 6))
                Button("Search") { rememberSearch(); showSearchModal = false }
                    .buttonStyle(.plain)
                    .frame(maxWidth: .infinity, minHeight: 32)
                    .background(driftCyan, in: RoundedRectangle(cornerRadius: 6))
                    .foregroundStyle(.black)
            }
            if searchText.trimmingCharacters(in: .whitespacesAndNewlines).count < 3 {
                Text("The minimum length is 3 characters").font(.caption).foregroundStyle(.secondary)
            } else if filteredChannels.isEmpty {
                Text("No results.").foregroundStyle(.secondary)
            } else {
                Text("\(filteredChannels.count) results").font(.caption).foregroundStyle(driftCyan)
            }
            macFilledButton(DriftUILanguage.text("close")) { showSearchModal = false }
        }
    }

    private func macModal<Content: View>(title: String, wide: Bool = false, @ViewBuilder content: () -> Content) -> some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 12) {
                Text(title).font(.title3.bold())
                Divider()
                content()
            }
            .padding(22)
            .frame(width: wide ? 760 : 460)
            .fixedSize(horizontal: false, vertical: true)
            .background(Color(red: 0.10, green: 0.13, blue: 0.22), in: RoundedRectangle(cornerRadius: 18))
            .foregroundStyle(.white)
        }
    }

    private func macQRImage(_ value: String) -> NSImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(value.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 8, y: 8)),
              let cgImage = CIContext().createCGImage(output, from: output.extent) else { return nil }
        return NSImage(cgImage: cgImage, size: NSSize(width: cgImage.width, height: cgImage.height))
    }

    private var macHomeDashboard: some View {
        VStack(spacing: 16) {
            macLogo(size: 92)
            macPlaylistStatusCard
            HStack(spacing: 16) {
                macHomeTile("LIVE", "play.tv", local: !channels.isEmpty) { openLibrary(section: "Live", radios: false) }
                macHomeTile("MOVIES", "film", local: channels.contains { $0.kind == .movie }) { openLibrary(section: "Movies", radios: false) }
                macHomeTile("SERIES", "rectangle.stack", local: !seriesCatalogue.isEmpty || channels.contains { $0.kind == .episode }) { openLibrary(section: "Series", radios: false) }
                macHomeTile("RADIO", "dot.radiowaves.left.and.right", local: channels.contains { channel in
                    let haystack = "\(channel.name) \(channel.group)".lowercased()
                    return haystack.contains("radio") || haystack.contains("ραδι") || haystack.contains("radyo")
                }) { openLibrary(section: "Live", radios: true) }
            }
            .frame(maxWidth: 920)
            HStack(spacing: 10) {
                macActionButton("Reload / Try Again") { Task { await refreshCatalogue() } }
                macActionButton(DriftUILanguage.text("settings")) { showSettingsModal = true }
                macActionButton("Language (\(uiLanguage.uppercased()))") { showLanguageSheet = true }
                macPowerButton
            }
            Text("Local opens the list saved on this Mac, faster and without downloading. Open the card to get the latest list.")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
            macFooter
        }
        .padding(36)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .foregroundStyle(.white)
    }

    private func openLibrary(section next: String, radios: Bool) {
        section = next
        radiosOnly = radios
        category = "All"
        libraryFilter = "All"
        searchText = ""
        showHome = false
        if selectedChannelID == nil {
            selectedChannelID = filteredChannels.first?.id
        }
    }

    private func macHomeTile(_ title: String, _ icon: String, local: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 12) {
                Image(systemName: icon).font(.system(size: 36))
                Text(title).font(.headline)
                if local {
                    Text("Local · \(lastRefreshAt?.formatted(date: .abbreviated, time: .omitted) ?? "saved")")
                        .font(.caption2.bold())
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.white.opacity(0.12), in: Capsule())
                }
            }
            .frame(maxWidth: .infinity, minHeight: 168)
            .background(driftPanel, in: RoundedRectangle(cornerRadius: 18))
            .overlay(RoundedRectangle(cornerRadius: 18).stroke(Color.white.opacity(0.22)))
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
    }

    private var macLibraryChrome: some View {
        HStack(spacing: 0) {
            macIconRail
            VStack(spacing: 0) {
                macLibraryTopBar
                HStack(spacing: 10) {
                    macCategoryColumn
                    if section == "Live" {
                        macChannelColumn
                        macPreviewPane
                    } else {
                        macPosterGrid
                    }
                }
                .padding(10)
            }
        }
        .foregroundStyle(.white)
        .background(driftNavy)
    }

    private var macIconRail: some View {
        VStack(spacing: 10) {
            macRailButton("square.grid.2x2", selected: false, tooltip: "Dashboard") { showHome = true }
            macRailButton("list.bullet", selected: libraryFilter == "Favourites", tooltip: "Favourites list") {
                libraryFilter = libraryFilter == "Favourites" ? "All" : "Favourites"
            }
            macRailButton("arrow.up.left.and.arrow.down.right", selected: showPlayerOverlay, tooltip: "Full screen") {
                if selectedChannel != nil { showPlayerOverlay = true }
            }
            macRailButton("lock", selected: kidsModeEnabled, tooltip: "Lock / Unlock") { requestKidsModeToggle() }
            macRailButton("heart", selected: false, tooltip: "Add to favorites") {
                if let id = selectedChannelID {
                    let favoured = library.favouriteIDs(profileID: activeProfileID).contains(id)
                    library.setFavourite(!favoured, id: id, profileID: activeProfileID)
                    libraryRevision += 1
                }
            }
            macRailButton("magnifyingglass", selected: showSearchModal, tooltip: "Search") { showSearchModal = true }
            macRailButton("arrow.clockwise", selected: false, tooltip: "Reload") { Task { await refreshCatalogue() } }
            macRailButton("gearshape", selected: showSettingsModal, tooltip: "Settings") { showSettingsModal = true }
            macRailButton("info.circle", selected: showInfoModal, tooltip: "Information") { showInfoModal = true }
            Spacer()
            macRailButton("power", selected: false, tooltip: "Exit the application") { showExitConfirm = true }
        }
        .padding(.vertical, 12)
        .frame(width: 64)
        .background(Color.black.opacity(0.28))
    }

    private func macRailButton(_ icon: String, selected: Bool, tooltip: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 40, height: 40)
                .background(selected ? driftCyan.opacity(0.25) : Color.white.opacity(0.08), in: Circle())
                .overlay(Circle().stroke(selected ? driftCyan : Color.white.opacity(0.18)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(tooltip)
    }

    private var macLibraryTopBar: some View {
        HStack {
            TimelineView(.periodic(from: .now, by: 30)) { context in
                Text(context.date.formatted(date: .omitted, time: .shortened))
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.08), in: Capsule())
            }
            macLogo(size: 36)
            Text("DRIFT Player").font(.headline)
            Spacer()
            VStack(alignment: .leading, spacing: 2) {
                Text(section == "Live" ? (radiosOnly ? "RADIO" : "LIVE") : section.uppercased())
                    .font(.caption.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(Color.yellow, in: RoundedRectangle(cornerRadius: 6))
                    .foregroundStyle(.black)
                Text(category == "All" ? (libraryFilter == "All" ? "ALL" : libraryFilter.uppercased()) : category)
                    .font(.title3.bold())
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text("Current playlist: \(sourceName.isEmpty ? "DRIFT" : sourceName)")
                    .font(.caption)
                Text(licensing.status)
                    .font(.caption)
                    .foregroundStyle(driftCyan)
            }
            Button { showInfoModal = true } label: {
                Label("About App", systemImage: "checkmark.shield")
                    .font(.caption)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
        .background(Color.black.opacity(0.25))
    }

    private var macCategoryColumn: some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(categoryRows, id: \.name) { row in
                    let selected = (row.name == "Favourites List" && libraryFilter == "Favourites")
                        || (row.name == "Recently Watched" && libraryFilter == "Recently Watched")
                        || (row.name == "Recently Added" && libraryFilter == "All" && category == "All")
                        || (libraryFilter == "All" && category == row.name)
                    Button {
                        if row.name == "Favourites List" {
                            libraryFilter = "Favourites"
                            category = "All"
                        } else if row.name == "Recently Watched" {
                            libraryFilter = "Recently Watched"
                            category = "All"
                        } else if row.name == "Recently Added" {
                            libraryFilter = "All"
                            category = "All"
                        } else {
                            libraryFilter = "All"
                            category = row.name
                        }
                    } label: {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(row.name).font(.headline).lineLimit(1)
                            Text("Total: \(row.total)").font(.caption)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(12)
                        .background(selected ? driftCyan : driftPanel, in: RoundedRectangle(cornerRadius: 10))
                        .foregroundStyle(selected ? Color.black : Color.white)
                        .contentShape(RoundedRectangle(cornerRadius: 10))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .frame(width: 230)
    }

    private var macChannelColumn: some View {
        ScrollView {
            LazyVStack(spacing: 6) {
                if filteredChannels.isEmpty {
                    Text(searchText.isEmpty ? DriftUILanguage.text("emptyCatalogue") : DriftUILanguage.text("noResults"))
                        .foregroundStyle(.secondary)
                        .padding()
                }
                ForEach(Array(filteredChannels.enumerated()), id: \.element.id) { index, channel in
                    let selected = selectedChannelID == channel.id
                    Button {
                        selectedChannelID = channel.id
                        play(channel)
                    } label: {
                        HStack(spacing: 10) {
                            macArtwork(channel.logoURL, fallback: channel.name)
                                .frame(width: 36, height: 36)
                            Text(channel.name).lineLimit(1)
                            Spacer()
                            favouriteButton(id: channel.id)
                            Text("\(index + 1)")
                                .font(.caption.bold())
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(driftBlue, in: Capsule())
                        }
                        .padding(8)
                        .background(selected ? driftCyan : driftPanel, in: RoundedRectangle(cornerRadius: 8))
                        .foregroundStyle(selected ? Color.black : Color.white)
                        .contentShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                    .simultaneousGesture(TapGesture(count: 2).onEnded {
                        play(channel)
                        showPlayerOverlay = true
                    })
                }
            }
        }
        .frame(minWidth: 280)
    }

    private var macPreviewPane: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack {
                Color.black
                if let channel = selectedChannel {
                    if player.currentItem != nil, selectedChannelID == channel.id {
                        MacPlayerSurface(player: player, fill: aspectMode == .fill)
                    } else {
                        macArtwork(channel.logoURL, fallback: channel.name)
                            .frame(maxWidth: 180, maxHeight: 180)
                    }
                } else {
                    Image(systemName: "play.tv").font(.system(size: 48)).foregroundStyle(.white.opacity(0.35))
                }
            }
            .frame(maxWidth: .infinity, minHeight: 240)
            .clipShape(RoundedRectangle(cornerRadius: 12))
            if let channel = selectedChannel {
                Text(channel.name).font(.title3.bold())
                Text(channel.group).foregroundStyle(.secondary)
                if let now = currentProgramme(for: channel) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(now.title).font(.headline)
                        if !now.summary.isEmpty { Text(now.summary).font(.caption).lineLimit(3) }
                        Text("\(now.start.formatted(date: .omitted, time: .shortened))  \(now.stop.formatted(date: .omitted, time: .shortened))")
                            .font(.caption)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(driftCyan, in: RoundedRectangle(cornerRadius: 10))
                    .foregroundStyle(.black)
                }
                if let next = nextProgramme(for: channel) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(next.title).font(.headline)
                        Text("\(next.start.formatted(date: .omitted, time: .shortened))  \(next.stop.formatted(date: .omitted, time: .shortened))")
                            .font(.caption)
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(driftPanel, in: RoundedRectangle(cornerRadius: 10))
                }
                HStack(spacing: 8) {
                    Button {
                        play(channel)
                    } label: {
                        Text("Mini player")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(driftBlue, in: RoundedRectangle(cornerRadius: 8))
                            .contentShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                    Button {
                        play(channel)
                        showPlayerOverlay = true
                    } label: {
                        Text("Enlarge")
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 10)
                            .background(driftCyan, in: RoundedRectangle(cornerRadius: 8))
                            .foregroundStyle(.black)
                            .contentShape(RoundedRectangle(cornerRadius: 8))
                    }
                    .buttonStyle(.plain)
                }
            } else {
                Text("TV Programs").font(.title3.bold())
                Text("Select a channel").foregroundStyle(.secondary)
            }
            Spacer()
        }
        .padding(12)
        .frame(minWidth: 320)
        .background(driftPanel.opacity(0.7), in: RoundedRectangle(cornerRadius: 12))
    }

    private var macPosterGrid: some View {
        ScrollView {
            if showingSeriesCatalogue {
                if category == "All" && libraryFilter == "All" && searchText.isEmpty {
                    macGroupedSeriesRows
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                        ForEach(filteredSeries) { series in
                            Button {
                                Task { await loadEpisodes(for: series) }
                            } label: {
                                macPosterCard(title: series.name, logo: nil, favouriteID: "xtream-series-\(series.id)")
                                    .contentShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            } else {
                if let openSeries {
                    HStack {
                        Button(DriftUILanguage.text("backToSeries")) { self.openSeries = nil }
                        Text(openSeries.name).font(.headline)
                        Spacer()
                    }
                    .padding(.bottom, 8)
                }
                if section == "Movies" && category == "All" && libraryFilter == "All" && searchText.isEmpty && openSeries == nil {
                    macGroupedMovieRows
                } else {
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 12)], spacing: 12) {
                        ForEach(filteredChannels) { channel in
                            Button {
                                openVODItem(channel)
                            } label: {
                                macPosterCard(title: channel.name, logo: channel.logoURL, favouriteID: channel.id)
                                    .contentShape(RoundedRectangle(cornerRadius: 12))
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity)
    }

    private var macGroupedMovieRows: some View {
        VStack(alignment: .leading, spacing: 18) {
            macMovieRow(title: "RECENTLY ADDED", items: Array(filteredChannels.prefix(12)))
            ForEach(categories.filter { $0 != "All" }.prefix(8), id: \.self) { group in
                macMovieRow(title: group, items: Array(filteredChannels.filter { $0.group == group }.prefix(12)))
            }
        }
    }

    private var macGroupedSeriesRows: some View {
        VStack(alignment: .leading, spacing: 18) {
            macSeriesRow(title: "RECENTLY ADDED", items: Array(filteredSeries.prefix(12)))
            ForEach(categories.filter { $0 != "All" }.prefix(8), id: \.self) { group in
                macSeriesRow(title: group, items: Array(filteredSeries.filter { $0.group == group }.prefix(12)))
            }
        }
    }

    private func macMovieRow(title: String, items: [MacChannel]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(items) { channel in
                        Button { openVODItem(channel) } label: {
                            macPosterCard(title: channel.name, logo: channel.logoURL, favouriteID: channel.id)
                                .frame(width: 150)
                                .contentShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func macSeriesRow(title: String, items: [MacXtreamSeriesItem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 12) {
                    ForEach(items) { series in
                        Button { Task { await loadEpisodes(for: series) } } label: {
                            macPosterCard(title: series.name, logo: nil, favouriteID: "xtream-series-\(series.id)")
                                .frame(width: 150)
                                .contentShape(RoundedRectangle(cornerRadius: 12))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func openVODItem(_ channel: MacChannel) {
        selectedChannelID = channel.id
        if channel.kind == .movie {
            detailsChannel = channel
            return
        }
        if channel.kind == .episode,
           library.watchProgress(profileID: activeProfileID)[channel.id]?.isResumeCandidate == true {
            continuePromptChannel = channel
            return
        }
        play(channel)
        showPlayerOverlay = true
    }

    private func macDetailsModal(_ channel: MacChannel) -> some View {
        let progress = library.watchProgress(profileID: activeProfileID)[channel.id]
        return macModal(title: channel.name, wide: true) {
            HStack(alignment: .top, spacing: 18) {
                macArtwork(channel.logoURL, fallback: channel.name)
                    .frame(width: 180, height: 250)
                    .background(Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 10) {
                    Text(channel.group).foregroundStyle(.secondary)
                    if let progress, progress.isResumeCandidate {
                        Text("Watched \(Int(progress.seconds))s of \(Int(progress.duration))s")
                            .font(.caption)
                            .foregroundStyle(driftCyan)
                    }
                    HStack {
                        if progress?.isResumeCandidate == true {
                            macFilledButton("Continue", fill: driftCyan, foreground: .black, expands: false) {
                                detailsChannel = nil
                                play(channel)
                                showPlayerOverlay = true
                            }
                        }
                        macFilledButton("Play from beginning", expands: false) {
                            detailsChannel = nil
                            play(channel, fromBeginning: true)
                            showPlayerOverlay = true
                        }
                        macFilledButton("Favourite", expands: false) {
                            let favoured = library.favouriteIDs(profileID: activeProfileID).contains(channel.id)
                            library.setFavourite(!favoured, id: channel.id, profileID: activeProfileID)
                            libraryRevision += 1
                        }
                        macFilledButton("Back", expands: false) { detailsChannel = nil }
                    }
                }
            }
        }
    }

    private func macContinueModal(_ channel: MacChannel) -> some View {
        let progress = library.watchProgress(profileID: activeProfileID)[channel.id]
        return macModal(title: "Do you want to continue from where you left off?") {
            Text(channel.name).font(.headline)
            if let progress {
                Text("Watched \(Int(progress.seconds))s of \(Int(progress.duration))s")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            HStack {
                macFilledButton("Continue", fill: driftCyan, foreground: .black) {
                    continuePromptChannel = nil
                    play(channel)
                    showPlayerOverlay = true
                }
                macFilledButton("Play from beginning") {
                    continuePromptChannel = nil
                    play(channel, fromBeginning: true)
                    showPlayerOverlay = true
                }
            }
            macFilledButton("Close") { continuePromptChannel = nil }
        }
    }

    private func macPosterCard(title: String, logo: URL?, favouriteID: String) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ZStack(alignment: .topTrailing) {
                macArtwork(logo, fallback: title)
                    .frame(height: 190)
                    .frame(maxWidth: .infinity)
                    .background(Color.black)
                    .clipShape(RoundedRectangle(cornerRadius: 10))
                favouriteButton(id: favouriteID)
                    .padding(6)
            }
            Text(title).font(.caption).lineLimit(2).frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(6)
        .background(driftPanel, in: RoundedRectangle(cornerRadius: 12))
    }

    private func macArtwork(_ url: URL?, fallback: String) -> some View {
        Group {
            if let url {
                AsyncImage(url: url) { image in
                    image.resizable().scaledToFit()
                } placeholder: {
                    Text(String(fallback.prefix(1))).font(.title.bold())
                }
            } else {
                Text(String(fallback.prefix(1))).font(.title.bold())
            }
        }
    }

    private var macPlayerOverlay: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            HStack(spacing: 0) {
                VStack(spacing: 12) {
                    macRailButton("arrow.uturn.backward", selected: true, tooltip: "Return") {
                        showPlayerOverlay = false
                    }
                    macRailButton("list.bullet", selected: false, tooltip: "Channels") {
                        showPlayerOverlay = false
                    }
                    macRailButton("heart", selected: false, tooltip: "Add to favorites") {
                        if let id = selectedChannelID {
                    let favoured = library.favouriteIDs(profileID: activeProfileID).contains(id)
                    library.setFavourite(!favoured, id: id, profileID: activeProfileID)
                    libraryRevision += 1
                }
                    }
                    macRailButton("rectangle.arrowtriangle.2.inward", selected: aspectMode == .fill, tooltip: "Video size") {
                        aspectMode = aspectMode == .fit ? .fill : .fit
                    }
                    if selectedChannel?.kind != .live {
                        macRailButton("captions.bubble", selected: subtitleSelectionGroup != nil, tooltip: "Subtitles") {
                            if let subtitleSelectionGroup, let option = subtitleSelectionGroup.options.first {
                                player.currentItem?.select(option, in: subtitleSelectionGroup)
                            }
                        }
                    }
                    macRailButton("gobackward", selected: false, tooltip: "Replay") {
                        player.seek(to: .zero)
                        player.play()
                    }
                    Spacer()
                }
                .padding(.vertical, 18)
                .frame(width: 72)
                .background(Color.black.opacity(0.45))
                VStack(spacing: 0) {
                    HStack {
                        Button {
                            showPlayerOverlay = false
                        } label: {
                            Text("Back / Menu")
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        Text(selectedChannel?.name ?? DriftUILanguage.text("player")).font(.headline)
                        Spacer()
                        Text("PLAYING")
                            .font(.caption.bold())
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(Color.green.opacity(0.3), in: Capsule())
                    }
                    .padding()
                    MacPlayerSurface(player: player, fill: aspectMode == .fill)
                        .background(.black)
                        .overlay(alignment: .bottom) {
                            if let externalSubtitleText, !externalSubtitleText.isEmpty {
                                Text(externalSubtitleText)
                                    .padding(8)
                                    .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 8))
                                    .padding(.bottom, 24)
                            }
                        }
                    macPlayerControls
                }
            }
            .foregroundStyle(.white)
        }
    }

    private var macPlayerControls: some View {
        HStack {
            Picker(DriftUILanguage.text("aspect"), selection: $aspectMode) {
                Text(DriftUILanguage.text("fit")).tag(ContentMode.fit)
                Text(DriftUILanguage.text("fill")).tag(ContentMode.fill)
            }
            .frame(width: 125)
            if selectedChannel?.kind == .live {
                Button(DriftUILanguage.text("previous")) { stepChannel(by: -1) }
                Button(DriftUILanguage.text("next")) { stepChannel(by: 1) }
            }
            Button { player.seek(to: CMTime(seconds: max(0, player.currentTime().seconds - 15), preferredTimescale: 600)) } label: {
                Image(systemName: "gobackward.15")
            }
            Button { player.rate == 0 ? player.playImmediately(atRate: Float(playbackRate)) : player.pause() } label: {
                Image(systemName: player.rate == 0 ? "play.fill" : "pause.fill")
            }
            Button(DriftUILanguage.text("restart")) {
                player.seek(to: .zero)
                player.playImmediately(atRate: Float(playbackRate))
            }
            Menu("\(DriftUILanguage.text("speed")) \(playbackRate, specifier: "%.2g")x") {
                ForEach([0.75, 1.0, 1.25, 1.5, 2.0], id: \.self) { rate in
                    Button("\(rate, specifier: "%.2g")x") {
                        playbackRate = rate
                        if player.rate != 0 { player.rate = Float(rate) }
                    }
                }
            }
            Button { player.seek(to: CMTime(seconds: player.currentTime().seconds + 15, preferredTimescale: 600)) } label: {
                Image(systemName: "goforward.15")
            }
            if selectedChannel?.kind == .episode {
                Button(DriftUILanguage.text("nextEpisode")) { stepChannel(by: 1) }
            }
            Button(DriftUILanguage.text("fullscreen")) {
                NSApp.keyWindow?.toggleFullScreen(nil)
            }
            if let audioSelectionGroup, !audioSelectionGroup.options.isEmpty {
                Menu(DriftUILanguage.text("audio")) {
                    ForEach(Array(audioSelectionGroup.options.enumerated()), id: \.offset) { entry in
                        Button(entry.element.displayName) {
                            player.currentItem?.select(entry.element, in: audioSelectionGroup)
                        }
                    }
                }
            }
            if let subtitleSelectionGroup {
                Menu(DriftUILanguage.text("subtitles")) {
                    Button(DriftUILanguage.text("off")) { player.currentItem?.select(nil, in: subtitleSelectionGroup) }
                    ForEach(Array(subtitleSelectionGroup.options.enumerated()), id: \.offset) { entry in
                        Button(entry.element.displayName) {
                            player.currentItem?.select(entry.element, in: subtitleSelectionGroup)
                        }
                    }
                }
            }
            Button(DriftUILanguage.text("subtitle")) { showSubtitleImporter = true }
            Spacer()
        }
        .buttonStyle(.bordered)
        .padding()
    }

    private func rememberSearch() {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        searchHistory = [query] + searchHistory.filter { $0.caseInsensitiveCompare(query) != .orderedSame }
        searchHistory = Array(searchHistory.prefix(8))
        UserDefaults.standard.set(searchHistory, forKey: "drift.macos.searchHistory")
    }

    @MainActor
    private func refreshCatalogue() async {
        if sourceMode == "Xtream" { await loadXtream() }
        else if !playlistAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { await loadRemotePlaylist() }
    }

    @MainActor
    private func testCurrentConnection() async {
        isTestingConnection = true
        connectionStatus = nil
        defer { isTestingConnection = false }
        do {
            if sourceMode == "Xtream" {
                let service = try MacXtreamService(serverAddress: xtreamServer, username: xtreamUsername, password: xtreamPassword)
                let live = try await service.loadLiveCatalogue()
                connectionStatus = DriftUILanguage.format("connectionLive", live.count)
            } else {
                guard let url = URL(string: playlistAddress.trimmingCharacters(in: .whitespacesAndNewlines)) else {
                    throw PlaylistError.invalidURL
                }
                let data = try await download(url, limit: 25 * 1024 * 1024)
                guard let text = String(data: data, encoding: .utf8) else {
                    throw PlaylistError.invalidURL
                }
                let parsed = try MacPlaylistParser.parse(text)
                connectionStatus = DriftUILanguage.format("connectionChannels", parsed.entries.count)
            }
        } catch {
            connectionStatus = localizedMacError(error)
        }
    }

    private func exportSavedSources() {
        exportedBackup = DriftSourceBackup.serialize(savedSources.map { source in
            DriftBackupSource(
                name: localizedSavedSourceName(source),
                type: source.kind == .xtream ? "xtream" : "m3u",
                playlistUrl: source.playlistURL,
                host: source.server,
                username: source.username,
                xmltvUrl: source.epgURL
            )
        })
        showSourceExporter = true
    }

    private func importSavedSources(from url: URL) {
        guard let raw = try? String(contentsOf: url, encoding: .utf8) else {
            errorMessage = DriftUILanguage.text("backupUnreadable")
            return
        }
        let imported = DriftSourceBackup.parse(raw)
        guard !imported.isEmpty else {
            errorMessage = DriftUILanguage.text("backupInvalid")
            return
        }
        for source in imported {
            let saved = MacSavedSource(
                name: source.name,
                kind: source.type == "xtream" ? .xtream : .m3u,
                playlistURL: source.playlistUrl ?? "",
                epgURL: source.xmltvUrl ?? "",
                server: source.host ?? "",
                username: source.username ?? "",
                password: ""
            )
            try? MacCredentialStore.save(saved)
        }
        savedSources = MacCredentialStore.loadAll()
        connectionStatus = DriftUILanguage.format("importedSources", imported.count)
    }

    private func restoreSavedSource() {
        savedSources = MacCredentialStore.loadAll()
        if let saved = savedSources.first {
            applySavedSource(saved)
        }
        restoreBookmarkedPlaylist()
    }

    private func applySavedSource(id: String) {
        guard let saved = savedSources.first(where: { $0.id == id }) else { return }
        applySavedSource(saved)
    }

    private func applySavedSource(_ saved: MacSavedSource) {
        selectedSavedSourceID = saved.id
        sourceName = saved.name
        sourceMode = saved.kind == .m3u ? "M3U" : "Xtream"
        playlistAddress = saved.playlistURL
        epgAddress = saved.epgURL
        xtreamServer = saved.server
        xtreamUsername = saved.username
        xtreamPassword = saved.password
    }

    private func restoreBookmarkedPlaylist() {
        guard let bookmark = UserDefaults.standard.data(forKey: "drift.macos.localPlaylistBookmark") else { return }
        do {
            var stale = false
            let url = try URL(resolvingBookmarkData: bookmark,
                              options: [.withSecurityScope],
                              relativeTo: nil,
                              bookmarkDataIsStale: &stale)
            guard url.startAccessingSecurityScopedResource() else {
                importNote = DriftUILanguage.text("localUnavailable")
                return
            }
            defer { url.stopAccessingSecurityScopedResource() }
            let data = try Data(contentsOf: url)
            guard data.count <= playlistByteLimit else { throw PlaylistError.tooLarge }
            let installed = try installPlaylist(String(decoding: data, as: UTF8.self))
            if stale {
                let refreshed = try url.bookmarkData(options: [.withSecurityScope],
                                                     includingResourceValuesForKeys: nil,
                                                     relativeTo: nil)
                UserDefaults.standard.set(refreshed, forKey: "drift.macos.localPlaylistBookmark")
            }
            sourceMode = "M3U"
            if epgAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
               let guide = installed.epgURL {
                epgAddress = guide.absoluteString
            }
            importNote = DriftUILanguage.text("localRestored")
            Task { await loadGuide(from: epgAddress) }
        } catch {
            importNote = "\(DriftUILanguage.text("localRestoreFailed")): \(localizedMacError(error))"
        }
    }

    private func persistSavedSource(kind: MacSavedSource.Kind) {
        let existing = savedSources.first { candidate in
            candidate.matches(MacSavedSource(
                kind: kind,
                playlistURL: playlistAddress,
                server: xtreamServer,
                username: xtreamUsername
            ))
        }
        let trimmedName = sourceName.trimmingCharacters(in: .whitespacesAndNewlines)
        let saved = MacSavedSource(
            id: existing?.id ?? UUID().uuidString,
            name: String(trimmedName.prefix(24)),
            kind: kind,
            playlistURL: playlistAddress,
            epgURL: epgAddress,
            server: xtreamServer,
            username: xtreamUsername,
            password: xtreamPassword
        )
        do {
            try MacCredentialStore.save(saved)
            savedSources = MacCredentialStore.loadAll()
            selectedSavedSourceID = saved.id
            sourceName = localizedSavedSourceName(saved)
        } catch {
            importNote = DriftUILanguage.text("keychainSaveFailed")
        }
    }

    private func forgetSavedSource() {
        do {
            try MacCredentialStore.delete()
            savedSources = MacCredentialStore.loadAll()
            playlistAddress = ""
            epgAddress = ""
            xtreamServer = ""
            xtreamUsername = ""
            xtreamPassword = ""
            sourceName = ""
            selectedSavedSourceID = ""
            if let next = savedSources.first {
                applySavedSource(next)
                importNote = DriftUILanguage.text("sourceRemovedNext")
            } else {
                importNote = DriftUILanguage.text("sourceRemoved")
            }
        } catch {
            errorMessage = "\(DriftUILanguage.text("sourceRemoveFailed")): \(localizedMacError(error))"
        }
    }

    private func kidsModeKey(_ profileID: String) -> String {
        "drift.macos.kids.\(profileID)"
    }

    private func isAdultContent(title: String?, category: String?) -> Bool {
        let labels = ["adult", "xxx", "porn", "pornography", "erotic", "18+", "18plus"]
        return [title, category].compactMap { $0 }.contains { value in
            let normalized = value.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
            let tokens = normalized.split { !$0.isLetter && !$0.isNumber }.map(String.init)
            return labels.contains { normalized.contains($0) || tokens.contains($0) }
        }
    }

    private func requestKidsModeToggle() {
        if kidsModeEnabled {
            guard KidsModePINStore.hasPIN else {
                kidsPINError = DriftUILanguage.text("kidsPinRequired")
                kidsPINAction = .setup
                return
            }
            kidsPINAction = .disable
        } else {
            toggleKidsMode()
        }
    }

    private func toggleKidsMode() {
        kidsModeEnabled.toggle()
        UserDefaults.standard.set(kidsModeEnabled, forKey: kidsModeKey(activeProfileID))
        if kidsModeEnabled, let selectedChannel,
           isAdultContent(title: selectedChannel.name, category: selectedChannel.group) {
            player.pause()
            player.replaceCurrentItem(with: nil)
            selectedChannelID = nil
        }
        category = "All"
    }

    private func renameActiveProfile() {
        let name = newProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 24,
              !profiles.contains(where: { $0 != activeProfileID && $0.caseInsensitiveCompare(name) == .orderedSame }) else { return }
        let oldID = activeProfileID
        guard oldID != name else { newProfileName = ""; return }
        library.renameProfile(from: oldID, to: name)
        let wasKidsMode = kidsModeEnabled
        UserDefaults.standard.removeObject(forKey: kidsModeKey(oldID))
        UserDefaults.standard.set(wasKidsMode, forKey: kidsModeKey(name))
        profiles = profiles.map { $0 == oldID ? name : $0 }
        profiles.sort { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        UserDefaults.standard.set(profiles, forKey: "drift.macos.profiles")
        activeProfileID = name
        newProfileName = ""
    }

    private func deleteActiveProfile() {
        guard profiles.count > 1 else { return }
        let removed = activeProfileID
        library.deleteProfile(removed)
        UserDefaults.standard.removeObject(forKey: kidsModeKey(removed))
        profiles.removeAll { $0 == removed }
        UserDefaults.standard.set(profiles, forKey: "drift.macos.profiles")
        activeProfileID = profiles[0]
    }

    private func addProfile() {
        let name = newProfileName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 24, profiles.count < 8,
              !profiles.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) else { return }
        profiles.append(name)
        profiles.sort { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        UserDefaults.standard.set(profiles, forKey: "drift.macos.profiles")
        activeProfileID = name
        newProfileName = ""
    }

    private var librarySummary: String {
        let live = channels.filter { $0.kind == .live }.count
        let movies = channels.filter { $0.kind == .movie }.count
        let series = seriesCatalogue.isEmpty ? channels.filter { $0.kind == .episode }.count : seriesCatalogue.count
        return "\(live) live · \(movies) movies · \(series) series"
    }

    private func favouriteButton(id: String) -> some View {
        Button {
            let key = library.favouriteIDs(profileID: activeProfileID)
            library.setFavourite(!key.contains(id), id: id, profileID: activeProfileID)
            libraryRevision &+= 1
        } label: {
            Image(systemName: library.favouriteIDs(profileID: activeProfileID).contains(id) ? "star.fill" : "star")
                .frame(width: 28, height: 28)
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }

    @MainActor
    private func loadRemotePlaylist() async {
        isLoading = true
        defer { isLoading = false }
        do {
            guard let url = validatedURL(playlistAddress, allowQuery: true) else { throw PlaylistError.invalidURL }
            let data = try await download(url, limit: playlistByteLimit)
            let installed = try installPlaylist(String(decoding: data, as: UTF8.self))
            if epgAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, let guide = installed.epgURL {
                epgAddress = guide.absoluteString
            }
            persistSavedSource(kind: .m3u)
            await loadGuide(from: epgAddress)
        } catch {
            errorMessage = localizedMacError(error)
        }
    }

    @MainActor
    private func loadGuide(from address: String) async {
        let trimmed = address.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard let url = validatedURL(trimmed, allowQuery: true) else {
            errorMessage = PlaylistError.invalidURL.localizedDescription
            return
        }
        let ids = Set(channels.compactMap(\.epgChannelID))
        guard !ids.isEmpty else { return }
        isLoading = true
        defer { isLoading = false }
        do {
            let data = try await download(url, limit: guideByteLimit)
            epgByChannel = try MacXtreamService.parseXMLTV(data, channelIDs: ids)
        } catch {
            errorMessage = DriftUILanguage.format("guideLoadFailedMac", localizedMacError(error))
        }
    }

    @MainActor
    private func loadXtream() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let service = try MacXtreamService(serverAddress: xtreamServer, username: xtreamUsername, password: xtreamPassword)
            async let liveResult = loadSection({ try await service.loadLiveCatalogue() }, empty: .emptyCatalogue)
            async let movieResult = loadSection({ try await service.loadVodCatalogue() }, empty: .emptyVodCatalogue)
            async let seriesResult = loadSection({ try await service.loadSeriesCatalogue() }, empty: .emptySeriesCatalogue)
            let liveLoaded = await liveResult
            let moviesLoaded = await movieResult
            let seriesLoaded = await seriesResult
            for result in [liveLoaded.map { _ in () }, moviesLoaded.map { _ in () }, seriesLoaded.map { _ in () }] {
                if case .failure(let error) = result, Self.isUnauthorized(error) { throw error }
            }
            let live = (try? liveLoaded.get()) ?? []
            let movies = (try? moviesLoaded.get()) ?? []
            let series = (try? seriesLoaded.get()) ?? []
            guard !live.isEmpty || !movies.isEmpty || !series.isEmpty else {
                throw (try? liveLoaded.getError()) ?? (try? moviesLoaded.getError()) ?? (try? seriesLoaded.getError()) ?? MacXtreamError.emptyCatalogue
            }
            channels = live.map {
                MacChannel(id: "xtream-\($0.id)", name: $0.name, group: $0.group, url: $0.streamURL,
                    epgChannelID: $0.epgChannelID, logoURL: $0.logoURL, kind: .live, seriesID: nil)
            } + movies.map {
                MacChannel(id: "xtream-movie-\($0.id)", name: $0.name, group: $0.group, url: $0.streamURL,
                    epgChannelID: nil, logoURL: $0.logoURL, kind: .movie, seriesID: nil)
            }
            persistSavedSource(kind: .xtream)
            seriesCatalogue = series
            openSeries = nil
            selectedChannelID = nil
            category = "All"
            showHome = true
            radiosOnly = false
            importNote = nil
            epgByChannel = [:]
            player.pause()
            player.replaceCurrentItem(with: nil)
            markCatalogueRefreshed()
            let ids = Set(live.compactMap(\.epgChannelID))
            if !ids.isEmpty {
                do { epgByChannel = try await service.loadXMLTV(channelIDs: ids) }
                catch { errorMessage = DriftUILanguage.format("channelsGuideFailed", localizedMacError(error)) }
            }
        } catch {
            errorMessage = localizedMacError(error)
        }
    }

    @MainActor
    private func loadEpisodes(for series: MacXtreamSeriesItem) async {
        isLoading = true
        defer { isLoading = false }
        do {
            let service = try MacXtreamService(serverAddress: xtreamServer, username: xtreamUsername, password: xtreamPassword)
            let episodes = try await service.loadEpisodes(seriesID: series.id)
            channels.removeAll { $0.seriesID != nil }
            channels.append(contentsOf: episodes.map {
                MacChannel(
                    id: "xtream-episode-\($0.id)",
                    name: DriftUILanguage.format("seasonEpisodeName", $0.season, $0.episodeNumber, $0.name),
                    group: series.group,
                    url: $0.streamURL,
                    epgChannelID: nil,
                    logoURL: nil,
                    kind: .episode,
                    seriesID: series.id
                )
            })
            openSeries = series
            section = "Series"
        } catch {
            errorMessage = localizedMacError(error)
        }
    }

    private func loadSection<T>(_ operation: () async throws -> [T], empty: MacXtreamError) async -> Result<[T], Error> {
        do { return .success(try await operation()) }
        catch let error as MacXtreamError where error == empty { return .success([]) }
        catch { return .failure(error) }
    }

    private static func isUnauthorized(_ error: Error) -> Bool {
        guard let error = error as? MacXtreamError else { return false }
        return error == .unauthorized
    }

    private func metadataSummary(for channel: MacChannel) -> String? {
        let labels = [
            ("tvg-name", DriftUILanguage.text("epgName")),
            ("tvg-language", DriftUILanguage.text("languageLabel")),
            ("tvg-country", DriftUILanguage.text("country")),
            ("tvg-url", DriftUILanguage.text("guide"))
        ]
        let values = labels.compactMap { key, label -> String? in
            guard let value = channel.metadata[key], !value.isEmpty else { return nil }
            return "\(label): \(value)"
        }
        return values.isEmpty ? nil : values.joined(separator: " · ")
    }

    private func epgSummary(for channel: MacChannel) -> String? {
        guard let programme = currentProgramme(for: channel) else {
            guard let id = channel.epgChannelID, let programmes = epgByChannel[id] else { return nil }
            let now = Date()
            if let next = programmes.first(where: { $0.start > now }) { return "\(DriftUILanguage.text("nextPrefix")): \(next.title)" }
            return nil
        }
        return "\(DriftUILanguage.text("nowPrefix")): \(programme.title)"
    }

    private func currentProgramme(for channel: MacChannel) -> MacEPGProgramme? {
        guard let id = channel.epgChannelID, let programmes = epgByChannel[id] else { return nil }
        let now = Date()
        return programmes.first { $0.start <= now && $0.stop > now }
    }

    private func nextProgramme(for channel: MacChannel) -> MacEPGProgramme? {
        guard let id = channel.epgChannelID, let programmes = epgByChannel[id] else { return nil }
        let now = Date()
        return programmes.first { $0.start > now }
    }

    private func markCatalogueRefreshed() {
        lastRefreshAt = Date()
        UserDefaults.standard.set(lastRefreshAt, forKey: "drift.macos.lastRefresh")
        savedSources = MacCredentialStore.loadAll()
        if playLastChannel,
           let lastID = UserDefaults.standard.string(forKey: "drift.macos.lastChannelID"),
           let channel = channels.first(where: { $0.id == lastID }) {
            section = channel.kind == .movie ? "Movies" : channel.kind == .episode ? "Series" : "Live"
            radiosOnly = false
            showHome = false
            play(channel)
            showPlayerOverlay = true
        }
    }

    private func installPlaylist(_ text: String) throws -> MacPlaylistParseResult {
        let parsed = try MacPlaylistParser.parse(text)
        channels = parsed.entries.map {
            MacChannel(
                id: $0.id,
                name: $0.name,
                group: $0.group,
                url: $0.streamURL,
                epgChannelID: $0.epgChannelID,
                logoURL: $0.logoURL,
                kind: $0.kind == .movie ? .movie : $0.kind == .episode ? .episode : .live,
                seriesID: nil,
                metadata: $0.metadata
            )
        }
        seriesCatalogue = []
        openSeries = nil
        selectedChannelID = nil
        category = "All"
        epgByChannel = [:]
        player.pause()
        player.replaceCurrentItem(with: nil)
        var notes: [String] = []
        if parsed.skippedInvalid > 0 { notes.append(DriftUILanguage.format("skippedInvalid", parsed.skippedInvalid)) }
        if parsed.skippedDuplicates > 0 { notes.append(DriftUILanguage.format("skippedDuplicates", parsed.skippedDuplicates)) }
        importNote = notes.isEmpty ? nil : notes.joined(separator: " ")
        showHome = true
        radiosOnly = false
        markCatalogueRefreshed()
        return parsed
    }

    private func play(_ channel: MacChannel, fromBeginning: Bool = false) {
        playbackRetryTask?.cancel()
        playbackRetryTask = nil
        playbackRetryCount = 0
        saveProgress()
        selectedChannelID = channel.id
        UserDefaults.standard.set(channel.id, forKey: "drift.macos.lastChannelID")
        library.recordRecentlyWatched(id: channel.id, profileID: activeProfileID)
        let asset = AVURLAsset(url: channel.url)
        let item = AVPlayerItem(asset: asset)
        audioSelectionGroup = nil
        subtitleSelectionGroup = nil
        player.replaceCurrentItem(with: item)
        Task {
            audioSelectionGroup = try? await asset.loadMediaSelectionGroup(for: .audible)
            subtitleSelectionGroup = try? await asset.loadMediaSelectionGroup(for: .legible)
        }
        player.play()
        subtitleTimer?.invalidate()
        subtitleTimer = Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { _ in
            externalSubtitleText = DriftSubtitleParser.text(at: player.currentTime().seconds, in: externalSubtitleCues)
        }
        if channel.kind != .live, !fromBeginning,
           let progress = library.watchProgress(profileID: activeProfileID)[channel.id],
           progress.isResumeCandidate {
            item.seek(to: CMTime(seconds: progress.seconds, preferredTimescale: 600)) { _ in }
        }
        progressTimer?.invalidate()
        progressTimer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { _ in
            saveProgress()
        }
    }

    private func retryPlaybackIfNeeded(_ notification: Notification, stalled: Bool) {
        guard let item = notification.object as? AVPlayerItem,
              item === player.currentItem,
              let channel = selectedChannel,
              playbackRetryCount < 3 else { return }

        if !stalled {
            let error = notification.userInfo?[AVPlayerItemFailedToPlayToEndTimeErrorKey] as? NSError
            guard let error, error.domain == NSURLErrorDomain,
                  [
                    NSURLErrorTimedOut,
                    NSURLErrorCannotFindHost,
                    NSURLErrorCannotConnectToHost,
                    NSURLErrorNetworkConnectionLost,
                    NSURLErrorNotConnectedToInternet,
                    NSURLErrorDNSLookupFailed
                  ].contains(error.code) else {
                errorMessage = DriftUILanguage.text("playbackFailed")
                return
            }
        }

        let resumeSeconds = player.currentTime().seconds
        let delays: [UInt64] = [1_500_000_000, 3_000_000_000, 4_500_000_000]
        let delay = delays[playbackRetryCount]
        playbackRetryCount += 1
        playbackRetryTask?.cancel()
        playbackRetryTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: delay)
            guard !Task.isCancelled, selectedChannelID == channel.id else { return }
            let replacement = AVPlayerItem(url: channel.url)
            player.replaceCurrentItem(with: replacement)
            if channel.kind != .live, resumeSeconds.isFinite, resumeSeconds >= 15 {
                player.seek(to: CMTime(seconds: resumeSeconds, preferredTimescale: 600)) { _ in
                    self.player.play()
                }
            } else {
                player.play()
            }
        }
    }

    private func stepChannel(by delta: Int) {
        guard let current = selectedChannelID,
              let index = filteredChannels.firstIndex(where: { $0.id == current }) else { return }
        let next = index + delta
        guard filteredChannels.indices.contains(next) else { return }
        play(filteredChannels[next])
    }

    private func saveProgress() {
        guard let channel = selectedChannel, channel.kind != .live else { return }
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

    private func validatedURL(_ raw: String, allowQuery: Bool) -> URL? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let components = URLComponents(string: value),
              let scheme = components.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              allowQuery || components.query == nil,
              let url = components.url else { return nil }
        return url
    }

    private func download(_ url: URL, limit: Int) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 120
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        let (bytes, response) = try await session.bytes(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw PlaylistError.badResponse
        }
        if response.expectedContentLength > limit { throw PlaylistError.tooLarge }
        var data = Data()
        for try await byte in bytes {
            if data.count >= limit { throw PlaylistError.tooLarge }
            data.append(byte)
        }
        return data
    }
}

private let playlistByteLimit = 25 * 1024 * 1024
private let guideByteLimit = 100 * 1024 * 1024

private enum PlaylistError: LocalizedError {
    case invalidURL, badResponse, tooLarge

    var errorDescription: String? {
        switch self {
        case .invalidURL: DriftUILanguage.text("invalidUrl")
        case .badResponse: DriftUILanguage.text("badResponse")
        case .tooLarge: DriftUILanguage.text("tooLarge")
        }
    }
}

private func localizedSavedSourceName(_ source: MacSavedSource) -> String {
    switch source.displayName {
    case "Playlist": return DriftUILanguage.text("playlistFallback")
    case "Xtream": return DriftUILanguage.text("xtreamFallback")
    default: return source.displayName
    }
}

private func localizedMacError(_ error: Error) -> String {
    if let playlist = error as? MacPlaylistError {
        switch playlist {
        case .invalidPlaylist: return DriftUILanguage.text("invalidM3uMac")
        case .emptyPlaylist: return DriftUILanguage.text("emptyPlaylist")
        case .tooManyEntries(let limit): return DriftUILanguage.format("playlistEntryLimit", limit)
        }
    }
    if let xtream = error as? MacXtreamError {
        switch xtream {
        case .invalidServer: return DriftUILanguage.text("xtreamInvalidServer")
        case .invalidCredentials: return DriftUILanguage.text("xtreamNeedCreds")
        case .unauthorized: return DriftUILanguage.text("xtreamUnauthorized")
        case .invalidResponse: return DriftUILanguage.text("xtreamBadResponse")
        case .emptyCatalogue: return DriftUILanguage.text("xtreamEmptyLive")
        case .emptyVodCatalogue: return DriftUILanguage.text("xtreamEmptyMovies")
        case .emptySeriesCatalogue: return DriftUILanguage.text("xtreamEmptySeries")
        case .emptyEpisodes: return DriftUILanguage.text("xtreamEmptyEpisodes")
        case .programmeLimitExceeded: return DriftUILanguage.text("programmeLimit")
        }
    }
    return error.localizedDescription
}

private extension Result where Failure == Error {
    func getError() throws -> Failure {
        if case .failure(let error) = self { return error }
        throw MacXtreamError.emptyCatalogue
    }
}


private enum KidsPINAction: String, Identifiable {
    case setup
    case disable
    var id: String { rawValue }
}

private enum KidsModePINStore {
    private static let service = "com.drift.iptvplayer.macos.parental"
    private static let account = "kids-mode-pin"

    static var hasPIN: Bool {
        load() != nil
    }

    static func verify(_ pin: String) -> Bool {
        guard let stored = load() else { return false }
        if stored.hasPrefix("v1:") {
            return stored == hashed(pin)
        }
        // Migrate the earlier plaintext Keychain PIN after a successful check.
        guard stored == pin else { return false }
        try? save(pin)
        return true
    }

    static func save(_ pin: String) throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        let data = Data(hashed(pin).utf8)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        ]
        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            var insertion = query
            attributes.forEach { insertion[$0.key] = $0.value }
            let addStatus = SecItemAdd(insertion as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw PINError.keychain(addStatus) }
        } else if status != errSecSuccess {
            throw PINError.keychain(status)
        }
    }

    private static func hashed(_ pin: String) -> String {
        let digest = SHA256.hash(data: Data("drift.macos.kids.\(pin)".utf8))
        return "v1:" + digest.map { String(format: "%02x", $0) }.joined()
    }

    private static func load() -> String? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess,
              let data = result as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    private enum PINError: Error {
        case keychain(OSStatus)
    }
}

private struct MacPlayerSurface: NSViewRepresentable {
    let player: AVPlayer
    let fill: Bool

    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.player = player
        view.controlsStyle = .inline
        view.videoGravity = fill ? .resizeAspectFill : .resizeAspect
        return view
    }

    func updateNSView(_ view: AVPlayerView, context: Context) {
        if view.player !== player {
            view.player = player
        }
        view.videoGravity = fill ? .resizeAspectFill : .resizeAspect
    }
}
