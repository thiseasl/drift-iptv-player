import AppKit
import AVKit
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
    private let library = MacLibraryStore()

    private var filteredChannels: [MacChannel] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let favourites = library.favouriteIDs(profileID: activeProfileID)
        let progress = library.watchProgress(profileID: activeProfileID)
        return channels.filter { channel in
            if kidsModeEnabled && isAdultContent(title: channel.name, category: channel.group) { return false }
            switch section {
            case "Movies": if channel.kind != .movie { return false }
            case "Series":
                if channel.kind != .episode { return false }
                if let openSeries, channel.seriesID != openSeries.id { return false }
            default:
                if channel.kind != .live { return false }
            }
            if category != "All" && channel.group != category { return false }
            let matchesSearch = query.isEmpty
                || channel.name.localizedCaseInsensitiveContains(query)
                || channel.group.localizedCaseInsensitiveContains(query)
            let matchesFavourite = !favouritesOnly || favourites.contains(channel.id)
            let matchesContinue = !continueOnly || (channel.kind != .live && progress[channel.id]?.isResumeCandidate == true)
            return matchesSearch && matchesFavourite && matchesContinue
        }
    }

    private var filteredSeries: [MacXtreamSeriesItem] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let favourites = library.favouriteIDs(profileID: activeProfileID)
        let progress = library.watchProgress(profileID: activeProfileID)
        return seriesCatalogue.filter { series in
            if kidsModeEnabled && isAdultContent(title: series.name, category: series.group) { return false }
            if category != "All" && series.group != category { return false }
            let matchesSearch = query.isEmpty
                || series.name.localizedCaseInsensitiveContains(query)
                || series.group.localizedCaseInsensitiveContains(query)
            let matchesFavourite = !favouritesOnly || favourites.contains("xtream-series-\(series.id)")
            let matchesContinue = !continueOnly || channels.contains {
                $0.seriesID == series.id && progress[$0.id]?.isResumeCandidate == true
            }
            return matchesSearch && matchesFavourite && matchesContinue
        }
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
        return ["All"] + Set(groups.filter { !$0.isEmpty }).sorted()
    }

    private var selectedChannel: MacChannel? {
        channels.first { $0.id == selectedChannelID }
    }

    var body: some View {
        NavigationSplitView {
            VStack(spacing: 12) {
                Picker(DriftUILanguage.text("library"), selection: $section) {
                    Text(DriftUILanguage.text("live")).tag("Live")
                    Text(DriftUILanguage.text("movies")).tag("Movies")
                    Text(DriftUILanguage.text("series")).tag("Series")
                }
                .pickerStyle(.segmented)
                Picker(DriftUILanguage.text("source"), selection: $sourceMode) {
                    Text("M3U").tag("M3U")
                    Text("Xtream").tag("Xtream")
                }
                .pickerStyle(.segmented)
                if !savedSources.isEmpty {
                    Picker(DriftUILanguage.text("savedSources"), selection: $selectedSavedSourceID) {
                        ForEach(savedSources) { source in
                            Text(localizedSavedSourceName(source)).tag(source.id)
                        }
                    }
                    .onChange(of: selectedSavedSourceID) { _, sourceID in
                        applySavedSource(id: sourceID)
                    }
                }
                TextField(DriftUILanguage.text("sourceName"), text: $sourceName)
                    .textFieldStyle(.roundedBorder)
                Button(DriftUILanguage.text("forgetSource"), role: .destructive) { forgetSavedSource() }
                    .frame(maxWidth: .infinity, alignment: .trailing)
                Picker(DriftUILanguage.text("profile"), selection: $activeProfileID) {
                    ForEach(profiles, id: \.self) { profile in
                        Text(profile.capitalized).tag(profile)
                    }
                }
                HStack {
                    TextField(DriftUILanguage.text("newProfile"), text: $newProfileName)
                        .textFieldStyle(.roundedBorder)
                    Button(DriftUILanguage.text("add")) { addProfile() }
                        .disabled(profiles.count >= 8 || newProfileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    if profiles.count >= 8 {
                        Text(DriftUILanguage.text("profileLimit"))
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                HStack {
                    Button(DriftUILanguage.text("rename")) { renameActiveProfile() }
                        .disabled(newProfileName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    Button(DriftUILanguage.text("remove"), role: .destructive) { deleteActiveProfile() }
                        .disabled(profiles.count <= 1)
                }
                if sourceMode == "M3U" {
                    HStack {
                        TextField(DriftUILanguage.text("playlistUrlMac"), text: $playlistAddress)
                            .textFieldStyle(.roundedBorder)
                        Button(DriftUILanguage.text("load")) { Task { await loadRemotePlaylist() } }
                            .disabled(isLoading || playlistAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    Button(DriftUILanguage.text("importFile")) { showImporter = true }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    if UserDefaults.standard.data(forKey: "drift.macos.localPlaylistBookmark") != nil {
                        Button(DriftUILanguage.text("forgetLocal"), role: .destructive) {
                            UserDefaults.standard.removeObject(forKey: "drift.macos.localPlaylistBookmark")
                            importNote = DriftUILanguage.text("localRemoved")
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    HStack {
                        TextField(DriftUILanguage.text("guideUrl"), text: $epgAddress)
                            .textFieldStyle(.roundedBorder)
                        Button(DriftUILanguage.text("guide")) { Task { await loadGuide(from: epgAddress) } }
                            .disabled(isLoading || epgAddress.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                } else {
                    TextField(DriftUILanguage.text("serverUrl"), text: $xtreamServer)
                        .textFieldStyle(.roundedBorder)
                    TextField(DriftUILanguage.text("username"), text: $xtreamUsername)
                        .textFieldStyle(.roundedBorder)
                    SecureField(DriftUILanguage.text("password"), text: $xtreamPassword)
                        .textFieldStyle(.roundedBorder)
                    Button(DriftUILanguage.text("connectXtream")) { Task { await loadXtream() } }
                        .disabled(isLoading || xtreamServer.isEmpty || xtreamUsername.isEmpty || xtreamPassword.isEmpty)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                HStack {
                    Button(isTestingConnection ? DriftUILanguage.text("testing") : DriftUILanguage.text("test")) {
                        Task { await testCurrentConnection() }
                    }
                    .disabled(isTestingConnection || isLoading)
                    Button(DriftUILanguage.text("export")) { exportSavedSources() }
                    Button(DriftUILanguage.text("import")) { showSourceImporter = true }
                    Button(DriftUILanguage.text("refresh")) { Task { await refreshCatalogue() } }
                        .disabled(isLoading || channels.isEmpty)
                    Button(DriftUILanguage.text("guide")) { showGuide = true }
                        .disabled(selectedChannel == nil)
                }
                Toggle(DriftUILanguage.text("autoRefresh"), isOn: $autoRefreshEnabled)
                    .onChange(of: autoRefreshEnabled) { _, enabled in
                        UserDefaults.standard.set(enabled, forKey: "drift.macos.autoRefresh")
                    }
                Picker(DriftUILanguage.text("language"), selection: $uiLanguage) {
                    ForEach(DriftUILanguage.choices, id: \.0) { choice in
                        Text(choice.1).tag(choice.0)
                    }
                }
                .onChange(of: uiLanguage) { _, code in DriftUILanguage.set(code) }
                if let connectionStatus {
                    Text(connectionStatus).font(.caption).foregroundStyle(.secondary)
                }
                TextField(DriftUILanguage.text("search"), text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit { rememberSearch() }
                if !searchHistory.isEmpty {
                    Picker(DriftUILanguage.text("recentSearches"), selection: $searchText) {
                        Text(DriftUILanguage.text("recentSearches")).tag("")
                        ForEach(searchHistory, id: \.self) { query in
                            Text(query).tag(query)
                        }
                    }
                }
                if categories.count > 1 {
                    Picker(DriftUILanguage.text("category"), selection: $category) {
                        ForEach(categories, id: \.self) { Text($0).tag($0) }
                    }
                }
                HStack(spacing: 8) {
                    Button(favouritesOnly ? DriftUILanguage.text("favourites") + ": On" : DriftUILanguage.text("favourites") + ": Off") {
                        favouritesOnly.toggle()
                        if favouritesOnly { continueOnly = false }
                    }
                    Button(continueOnly ? DriftUILanguage.text("continue") + ": On" : DriftUILanguage.text("continue") + ": Off") {
                        continueOnly.toggle()
                        if continueOnly { favouritesOnly = false }
                    }
                    Button(kidsModeEnabled ? DriftUILanguage.text("kidsOn") : DriftUILanguage.text("kidsOff")) {
                        requestKidsModeToggle()
                    }
                    if !KidsModePINStore.hasPIN {
                        Button(DriftUILanguage.text("setKidsPin")) { kidsPINAction = .setup }
                    }
                }
                .buttonStyle(.bordered)
                if isLoading { ProgressView().controlSize(.small) }
                if let openSeries {
                    Button(DriftUILanguage.text("backToSeries")) { self.openSeries = nil }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    Text(openSeries.name).font(.headline).lineLimit(1)
                }
                if showingSeriesCatalogue {
                    List(filteredSeries) { series in
                        HStack {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(series.name).lineLimit(1)
                                if !series.group.isEmpty {
                                    Text(series.group).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                            Spacer()
                            favouriteButton(id: "xtream-series-\(series.id)")
                        }
                        .contentShape(Rectangle())
                        .onTapGesture { Task { await loadEpisodes(for: series) } }
                    }
                    .listStyle(.sidebar)
                } else {
                    if filteredChannels.isEmpty {
                        Text(searchText.isEmpty ? DriftUILanguage.text("emptyCatalogue") : DriftUILanguage.text("noResults"))
                            .foregroundStyle(.secondary)
                            .padding()
                    }
                    List(filteredChannels, selection: $selectedChannelID) { channel in
                        HStack {
                            if let logo = channel.logoURL {
                                AsyncImage(url: logo) { image in
                                    image.resizable().scaledToFit()
                                } placeholder: {
                                    Color.clear
                                }
                                .frame(width: 28, height: 28)
                            }
                            VStack(alignment: .leading, spacing: 3) {
                                Text(channel.name).lineLimit(1)
                                if !channel.group.isEmpty {
                                    Text(channel.group).font(.caption).foregroundStyle(.secondary)
                                }
                                if let summary = epgSummary(for: channel), !summary.isEmpty {
                                    Text(summary).font(.caption2).foregroundStyle(.tertiary).lineLimit(1)
                                }
                                if let programme = currentProgramme(for: channel), !programme.summary.isEmpty {
                                    Text(programme.summary).font(.caption2).foregroundStyle(.secondary).lineLimit(2)
                                }
                            }
                            Spacer()
                            favouriteButton(id: channel.id)
                        }
                        .tag(channel.id)
                        .contentShape(Rectangle())
                        .onTapGesture { play(channel) }
                    }
                    .listStyle(.sidebar)
                }
                Text(librarySummary)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                if let importNote {
                    Text(importNote)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
            .navigationTitle("DRIFT")
            .frame(minWidth: 300)
        } detail: {
            VStack(spacing: 0) {
                VideoPlayer(player: player)
                    .background(.black)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .aspectRatio(contentMode: aspectMode)
                    .clipped()
                    .overlay(alignment: .bottom) {
                        if let externalSubtitleText, !externalSubtitleText.isEmpty {
                            Text(externalSubtitleText)
                                .padding(8)
                                .background(.black.opacity(0.65), in: RoundedRectangle(cornerRadius: 8))
                                .padding(.bottom, 24)
                        }
                    }
                VStack(alignment: .leading, spacing: 8) {
                    Text(selectedChannel?.name ?? DriftUILanguage.text("chooseTitle"))
                        .font(.headline)
                    if let channel = selectedChannel, let metadata = metadataSummary(for: channel) {
                        Text(metadata).font(.caption).foregroundStyle(.secondary).lineLimit(2)
                    }
                    if let channel = selectedChannel, let programme = currentProgramme(for: channel) {
                        Text(programme.summary.isEmpty ? programme.title : "\(programme.title) — \(programme.summary)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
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
                        .keyboardShortcut("f", modifiers: [.command, .control])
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
                }
                .buttonStyle(.bordered)
                .padding()
            }
            .navigationTitle(DriftUILanguage.text("player"))
        }
        .onAppear(perform: restoreSavedSource)
        .toolbar {
            ToolbarItem(placement: .automatic) {
                Button(DriftUILanguage.text("premium")) { showPremiumActivation = true }
                Button(DriftUILanguage.text("help")) { showHelp = true }
            }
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
        }
        .onChange(of: section) { _, _ in
            if !categories.contains(category) { category = "All" }
        }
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
            importNote = nil
            epgByChannel = [:]
            player.pause()
            player.replaceCurrentItem(with: nil)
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
        return parsed
    }

    private func play(_ channel: MacChannel) {
        playbackRetryTask?.cancel()
        playbackRetryTask = nil
        playbackRetryCount = 0
        saveProgress()
        selectedChannelID = channel.id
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
        if channel.kind != .live,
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
