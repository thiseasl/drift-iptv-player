sub init()
    m.urlField = m.top.findNode("playlistUrl")
    m.connectButton = m.top.findNode("connectButton")
    m.xtreamServer = m.top.findNode("xtreamServer")
    m.xtreamUsername = m.top.findNode("xtreamUsername")
    m.xtreamPassword = m.top.findNode("xtreamPassword")
    m.clearSavedSourceButton = m.top.findNode("clearSavedSourceButton")
    m.nextSavedSourceButton = m.top.findNode("nextSavedSourceButton")
    m.playerControls = m.top.findNode("playerControls")
    m.seekBackButton = m.top.findNode("seekBackButton")
    m.seekForwardButton = m.top.findNode("seekForwardButton")
    m.audioTrackButton = m.top.findNode("audioTrackButton")
    m.subtitleTrackButton = m.top.findNode("subtitleTrackButton")
    m.aspectRatioButton = m.top.findNode("aspectRatioButton")
    m.aspectRatioMode = "fit"
    m.savedSources = []
    m.savedSourceIndex = 0
    m.audioTrackIndex = 0
    m.subtitleTrackIndex = -1
    m.connectXtreamButton = m.top.findNode("connectXtreamButton")
    m.status = m.top.findNode("status")
    m.xmltvUrl = m.top.findNode("xmltvUrl")
    m.epgNow = m.top.findNode("epgNow")
    m.epgNext = m.top.findNode("epgNext")
    m.channelList = m.top.findNode("channelList")
    m.searchField = m.top.findNode("catalogueSearch")
    m.categoryFilter = m.top.findNode("categoryFilter")
    m.favoritesButton = m.top.findNode("favoritesButton")
    m.toggleFavoriteButton = m.top.findNode("toggleFavoriteButton")
    m.recentlyWatchedButton = m.top.findNode("recentlyWatchedButton")
    m.continueWatchingButton = m.top.findNode("continueWatchingButton")
    m.favorites = {}
    m.recentIds = []
    m.watchProgress = {}
    m.currentProgressId = ""
    m.showingRecent = false
    m.showingContinue = false
    m.continueParentChannels = invalid
    m.continueParentSourceName = ""
    m.recentParentChannels = invalid
    m.recentParentSourceName = ""
    m.favoriteSourceKey = ""
    m.showingFavorites = false
    m.favoriteParentChannels = invalid
    m.favoriteParentSourceName = ""
    m.selectedChannelId = ""
    m.allChannels = []
    m.catalogueSourceName = ""
    m.seriesParentChannels = invalid
    m.seriesParentSourceName = ""
    m.seriesParentWasFavorites = false
    m.seriesParentWasRecent = false
    m.seriesParentWasContinue = false
    m.liveCatalogueButton = m.top.findNode("liveCatalogueButton")
    m.moviesCatalogueButton = m.top.findNode("moviesCatalogueButton")
    m.seriesCatalogueButton = m.top.findNode("seriesCatalogueButton")
    m.video = m.top.findNode("video")
    m.playbackRetryTimer = m.top.findNode("playbackRetryTimer")
    m.playbackRetryCount = 0
    m.currentVideoContent = invalid
    m.pendingRecentId = ""
    m.showingEpisodes = false
    m.seriesParentContent = invalid
    m.seriesTitle = ""
    m.epgGuide = {}
    m.selectedEpgChannelId = ""
    m.premiumButton = m.top.findNode("premiumButton")
    m.premiumPanel = m.top.findNode("premiumPanel")
    m.premiumDeviceId = m.top.findNode("premiumDeviceId")
    m.premiumStatus = m.top.findNode("premiumStatus")
    m.premiumQr = m.top.findNode("premiumQr")
    m.premiumActivationUrl = m.top.findNode("premiumActivationUrl")
    m.premiumCreateQrButton = m.top.findNode("premiumCreateQrButton")
    m.premiumRefreshButton = m.top.findNode("premiumRefreshButton")
    m.premiumCloseButton = m.top.findNode("premiumCloseButton")
    m.premiumTask = invalid
    m.profilesButton = m.top.findNode("profilesButton")
    m.kidsModeButton = m.top.findNode("kidsModeButton")
    m.profilesPanel = m.top.findNode("profilesPanel")
    m.profilesSummary = m.top.findNode("profilesSummary")
    m.profilePrevButton = m.top.findNode("profilePrevButton")
    m.profileNextButton = m.top.findNode("profileNextButton")
    m.profileUseButton = m.top.findNode("profileUseButton")
    m.profileNameField = m.top.findNode("profileNameField")
    m.profileAddButton = m.top.findNode("profileAddButton")
    m.profileRenameButton = m.top.findNode("profileRenameButton")
    m.profileDeleteButton = m.top.findNode("profileDeleteButton")
    m.profileKidsButton = m.top.findNode("profileKidsButton")
    m.kidsPinField = m.top.findNode("kidsPinField")
    m.kidsPinSaveButton = m.top.findNode("kidsPinSaveButton")
    m.profilesCloseButton = m.top.findNode("profilesCloseButton")
    m.profilesStatus = m.top.findNode("profilesStatus")
    m.profiles = rokuLoadProfiles()
    m.activeProfileID = rokuLoadActiveProfileID(m.profiles)
    m.profileCursor = 0
    m.pendingProfileAction = ""
    m.pendingProfileID = ""
    updateKidsModeButton()

    restoreSavedSource()

    m.connectButton.observeField("buttonSelected", "onConnect")
    m.connectXtreamButton.observeField("buttonSelected", "onXtreamConnect")
    m.clearSavedSourceButton.observeField("buttonSelected", "onClearSavedSource")
    m.nextSavedSourceButton.observeField("buttonSelected", "onNextSavedSource")
    m.seekBackButton.observeField("buttonSelected", "onSeekBack")
    m.seekForwardButton.observeField("buttonSelected", "onSeekForward")
    m.audioTrackButton.observeField("buttonSelected", "onCycleAudioTrack")
    m.subtitleTrackButton.observeField("buttonSelected", "onCycleSubtitleTrack")
    m.aspectRatioButton.observeField("buttonSelected", "onCycleAspectRatio")
    m.previousChannelButton = m.top.findNode("previousChannelButton")
    m.nextChannelButton = m.top.findNode("nextChannelButton")
    m.playbackSpeedButton = m.top.findNode("playbackSpeedButton")
    m.restartPlaybackButton = m.top.findNode("restartPlaybackButton")
    m.playbackSpeed = 1.0
    m.previousChannelButton.observeField("buttonSelected", "onPreviousChannel")
    m.nextChannelButton.observeField("buttonSelected", "onNextChannel")
    m.playbackSpeedButton.observeField("buttonSelected", "onCyclePlaybackSpeed")
    m.restartPlaybackButton.observeField("buttonSelected", "onRestartPlayback")
    m.channelList.observeField("itemSelected", "onChannelSelected")
    m.searchField.observeField("text", "onCatalogueFilterChanged")
    m.categoryFilter.observeField("text", "onCatalogueFilterChanged")
    m.liveCatalogueButton.observeField("buttonSelected", "onLiveCatalogue")
    m.moviesCatalogueButton.observeField("buttonSelected", "onMoviesCatalogue")
    m.seriesCatalogueButton.observeField("buttonSelected", "onSeriesCatalogue")
    m.favoritesButton.observeField("buttonSelected", "onFavoritesCatalogue")
    m.toggleFavoriteButton.observeField("buttonSelected", "onToggleFavorite")
    m.recentlyWatchedButton.observeField("buttonSelected", "onRecentlyWatchedCatalogue")
    m.continueWatchingButton.observeField("buttonSelected", "onContinueWatchingCatalogue")
    m.video.notificationInterval = 10
    m.video.observeField("state", "onVideoStateChanged")
    m.video.observeField("position", "onPlaybackPositionChanged")
    m.playbackRetryTimer.observeField("fire", "onPlaybackRetry")
    m.premiumButton.observeField("buttonSelected", "onPremiumOpen")
    m.premiumCreateQrButton.observeField("buttonSelected", "onPremiumCreateQr")
    m.premiumRefreshButton.observeField("buttonSelected", "onPremiumRefresh")
    m.premiumCloseButton.observeField("buttonSelected", "onPremiumClose")
    m.profilesButton.observeField("buttonSelected", "onProfilesOpen")
    m.kidsModeButton.observeField("buttonSelected", "onProfilesOpen")
    m.profilePrevButton.observeField("buttonSelected", "onProfilePrev")
    m.profileNextButton.observeField("buttonSelected", "onProfileNext")
    m.profileUseButton.observeField("buttonSelected", "onProfileUse")
    m.profileAddButton.observeField("buttonSelected", "onProfileAdd")
    m.profileRenameButton.observeField("buttonSelected", "onProfileRename")
    m.profileDeleteButton.observeField("buttonSelected", "onProfileDelete")
    m.profileKidsButton.observeField("buttonSelected", "onProfileKidsToggle")
    m.kidsPinSaveButton.observeField("buttonSelected", "onKidsPinSubmit")
    m.profilesCloseButton.observeField("buttonSelected", "onProfilesClose")
    m.video.enableUI = true
    m.video.enableTrickPlay = true
    m.video.observeField("availableAudioTracks", "onAvailableTracksChanged")
    m.video.observeField("availableSubtitleTracks", "onAvailableTracksChanged")

    m.helpButton = m.top.findNode("helpButton")
    m.languageButton = m.top.findNode("languageButton")
    m.testConnectionButton = m.top.findNode("testConnectionButton")
    m.exportSourcesButton = m.top.findNode("exportSourcesButton")
    m.importSourcesButton = m.top.findNode("importSourcesButton")
    m.guideButton = m.top.findNode("guideButton")
    m.autoRefreshButton = m.top.findNode("autoRefreshButton")
    m.loadSubtitleButton = m.top.findNode("loadSubtitleButton")
    m.backupField = m.top.findNode("backupField")
    m.subtitleUrl = m.top.findNode("subtitleUrl")
    m.externalSubtitleLabel = m.top.findNode("externalSubtitleLabel")
    m.autoRefreshTimer = m.top.findNode("autoRefreshTimer")
    m.subtitleCueTimer = m.top.findNode("subtitleCueTimer")
    m.uiLanguage = rokuLoadUiLanguage()
    m.autoRefreshEnabled = rokuLoadAutoRefresh()
    m.searchHistory = rokuLoadSearchHistory()
    m.subtitleCues = []
    applyUiLanguage()
    updateAutoRefreshButton()
    m.helpButton.observeField("buttonSelected", "onHelp")
    m.languageButton.observeField("buttonSelected", "onCycleLanguage")
    m.testConnectionButton.observeField("buttonSelected", "onTestConnection")
    m.exportSourcesButton.observeField("buttonSelected", "onExportSources")
    m.importSourcesButton.observeField("buttonSelected", "onImportSources")
    m.guideButton.observeField("buttonSelected", "onShowGuide")
    m.autoRefreshButton.observeField("buttonSelected", "onToggleAutoRefresh")
    m.loadSubtitleButton.observeField("buttonSelected", "onLoadExternalSubtitle")
    m.autoRefreshTimer.observeField("fire", "onAutoRefresh")
    m.subtitleCueTimer.observeField("fire", "onSubtitleCueTick")
    if m.autoRefreshEnabled then m.autoRefreshTimer.control = "start"

    m.top.setFocus(true)
    m.urlField.setFocus(true)
end sub

sub restoreSavedSource()
    m.savedSources = loadEncryptedSources()
    if m.savedSources.Count() = 0 then return
    m.savedSourceIndex = 0
    applySavedSource(m.savedSources[0])
    m.status.text = "Saved source details restored. Press Connect to load your catalogue, or Next saved source to switch."
end sub

sub applySavedSource(saved as Object)
    if saved = invalid then return
    m.urlField.text = ""
    m.xtreamServer.text = ""
    m.xtreamUsername.text = ""
    m.xtreamPassword.text = ""
    m.xmltvUrl.text = ""
    if saved.DoesExist("sourceType") and saved.sourceType = "M3U"
        if saved.DoesExist("playlistUrl") then m.urlField.text = saved.playlistUrl
    else if saved.DoesExist("sourceType") and saved.sourceType = "Xtream"
        if saved.DoesExist("server") then m.xtreamServer.text = saved.server
        if saved.DoesExist("username") then m.xtreamUsername.text = saved.username
        if saved.DoesExist("password") then m.xtreamPassword.text = saved.password
    end if
    if saved.DoesExist("xmltvUrl") then m.xmltvUrl.text = saved.xmltvUrl
end sub

function sourceIdentity(source as Object) as String
    if source = invalid then return ""
    if source.DoesExist("sourceType") and source.sourceType = "Xtream"
        server = ""
        username = ""
        if source.DoesExist("server") then server = LCase(source.server)
        if source.DoesExist("username") then username = source.username
        return "xtream|" + server + "|" + username
    end if
    playlistUrl = ""
    if source.DoesExist("playlistUrl") then playlistUrl = source.playlistUrl
    return "m3u|" + playlistUrl
end function

sub persistActiveSource(sourceType as String, playlistUrl as String, server as String, username as String, password as String, xmltvUrl as String)
    payload = {
        sourceType: sourceType
        playlistUrl: playlistUrl
        server: server
        username: username
        password: password
        xmltvUrl: xmltvUrl
    }
    identity = sourceIdentity(payload)
    nextSources = [payload]
    for each existing in m.savedSources
        if sourceIdentity(existing) <> identity and nextSources.Count() < 8
            nextSources.Push(existing)
        end if
    end for
    m.savedSources = nextSources
    m.savedSourceIndex = 0
    persistEncryptedSources(m.savedSources)
end sub

sub persistEncryptedSources(sources as Object)
    bytes = CreateObject("roByteArray")
    bytes.FromAsciiString(FormatJson({ sources: sources }))
    crypto = CreateObject("roDeviceCrypto")
    if crypto = invalid
        m.status.text = "Connected, but this Roku device does not support encrypted source persistence."
        return
    end if

    encrypted = crypto.Encrypt(bytes, "device")
    if encrypted = invalid
        m.status.text = "Connected, but DRIFT could not securely save the source on this device."
        return
    end if

    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return
    section.Write("activeSourceEncrypted", encrypted.ToBase64String())
    section.Flush()
end sub

function loadEncryptedSources() as Object
    payload = loadEncryptedPayload()
    if payload = invalid then return []
    if payload.DoesExist("sources") and type(payload.sources) = "roArray"
        sources = []
        for each item in payload.sources
            if item <> invalid and type(item) = "roAssociativeArray" and sources.Count() < 8
                sources.Push(item)
            end if
        end for
        return sources
    end if
    if payload.DoesExist("sourceType") then return [payload]
    return []
end function

function loadEncryptedPayload() as Dynamic
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return invalid
    stored = section.Read("activeSourceEncrypted")
    if stored = invalid or stored = "" then return invalid

    encrypted = CreateObject("roByteArray")
    encrypted.FromBase64String(stored)
    crypto = CreateObject("roDeviceCrypto")
    if crypto = invalid then return invalid
    decrypted = crypto.Decrypt(encrypted, "device")
    if decrypted = invalid then return invalid

    payload = ParseJson(decrypted.ToAsciiString())
    if payload = invalid or type(payload) <> "roAssociativeArray" then return invalid
    return payload
end function

sub onNextSavedSource()
    if m.savedSources.Count() = 0
        m.status.text = "No saved sources are stored on this device."
        return
    end if
    m.savedSourceIndex = m.savedSourceIndex + 1
    if m.savedSourceIndex >= m.savedSources.Count() then m.savedSourceIndex = 0
    applySavedSource(m.savedSources[m.savedSourceIndex])
    m.status.text = "Saved source " + StrI(m.savedSourceIndex + 1) + " of " + StrI(m.savedSources.Count()) + " restored. Press Connect to load it."
end sub

sub onClearSavedSource()
    if m.savedSources.Count() = 0
        section = CreateObject("roRegistrySection", "DRIFT")
        if section <> invalid
            section.Write("activeSourceEncrypted", "")
            section.Flush()
        end if
    else
        remaining = []
        current = invalid
        if m.savedSourceIndex >= 0 and m.savedSourceIndex < m.savedSources.Count()
            current = m.savedSources[m.savedSourceIndex]
        end if
        identity = sourceIdentity(current)
        for each existing in m.savedSources
            if sourceIdentity(existing) <> identity then remaining.Push(existing)
        end for
        m.savedSources = remaining
        persistEncryptedSources(m.savedSources)
        m.savedSourceIndex = 0
    end if

    m.urlField.text = ""
    m.xtreamServer.text = ""
    m.xtreamUsername.text = ""
    m.xtreamPassword.text = ""
    m.xmltvUrl.text = ""
    if m.savedSources.Count() > 0
        applySavedSource(m.savedSources[0])
        m.status.text = "Selected saved source removed. Another saved source is ready to connect."
    else
        m.status.text = "Saved source details cleared from this device."
    end if
end sub

sub showPlayerControls(visible as Boolean)
    m.playerControls.visible = visible
end sub

sub onSeekBack()
    seekPlayback(-10)
end sub

sub onSeekForward()
    seekPlayback(10)
end sub

sub seekPlayback(deltaSeconds as Integer)
    if not m.video.visible then return
    position = m.video.position
    if position = invalid then position = 0
    nextPosition = position + deltaSeconds
    if nextPosition < 0 then nextPosition = 0
    m.video.seek = nextPosition
end sub

sub onAvailableTracksChanged()
    audioCount = 0
    subtitleCount = 0
    if m.video.availableAudioTracks <> invalid then audioCount = m.video.availableAudioTracks.Count()
    if m.video.availableSubtitleTracks <> invalid then subtitleCount = m.video.availableSubtitleTracks.Count()
    m.audioTrackButton.text = "Audio tracks: " + StrI(audioCount)
    m.subtitleTrackButton.text = "Subtitles: " + StrI(subtitleCount)
end sub

sub applyAspectRatio()
    if m.aspectRatioMode = "fill"
        m.video.translation = [-160, -90]
        m.video.width = 2240
        m.video.height = 1260
        m.aspectRatioButton.text = "Fill"
    else if m.aspectRatioMode = "stretch"
        m.video.translation = [0, 0]
        m.video.width = 1920
        m.video.height = 1080
        m.aspectRatioButton.text = "Stretch"
    else
        m.video.translation = [0, 0]
        m.video.width = 1920
        m.video.height = 1080
        m.aspectRatioButton.text = "Fit"
    end if
end sub

sub onCycleAspectRatio()
    if m.aspectRatioMode = "fit"
        m.aspectRatioMode = "fill"
    else if m.aspectRatioMode = "fill"
        m.aspectRatioMode = "stretch"
    else
        m.aspectRatioMode = "fit"
    end if
    applyAspectRatio()
end sub

sub onCycleAudioTrack()
    tracks = m.video.availableAudioTracks
    if tracks = invalid or tracks.Count() = 0
        m.status.text = "This stream has no selectable audio tracks."
        return
    end if
    m.audioTrackIndex = m.audioTrackIndex + 1
    if m.audioTrackIndex >= tracks.Count() then m.audioTrackIndex = 0
    track = tracks[m.audioTrackIndex]
    if track <> invalid and track.DoesExist("Track")
        m.video.audioTrack = track.Track
        m.status.text = "Audio track " + StrI(m.audioTrackIndex + 1) + " of " + StrI(tracks.Count())
    end if
end sub

sub onCycleSubtitleTrack()
    tracks = m.video.availableSubtitleTracks
    if tracks = invalid or tracks.Count() = 0
        m.video.globalCaptionMode = "Off"
        m.status.text = "This stream has no selectable subtitles."
        return
    end if
    m.subtitleTrackIndex = m.subtitleTrackIndex + 1
    if m.subtitleTrackIndex >= tracks.Count()
        m.subtitleTrackIndex = -1
        m.video.subtitleTrack = ""
        m.video.globalCaptionMode = "Off"
        m.status.text = "Subtitles off."
        return
    end if
    track = tracks[m.subtitleTrackIndex]
    if track <> invalid and track.DoesExist("TrackName")
        m.video.globalCaptionMode = "On"
        m.video.subtitleTrack = track.TrackName
        m.status.text = "Subtitle track " + StrI(m.subtitleTrackIndex + 1) + " of " + StrI(tracks.Count())
    end if
end sub

sub onConnect()
    url = trimWhitespace(m.urlField.text)
    if not isHttpUrl(url)
        m.status.text = "Enter a valid HTTP or HTTPS playlist URL."
        return
    end if

    m.status.text = "Loading M3U playlist…"
    m.favoriteSourceKey = makeFavoriteSourceKey("m3u", url)
    m.favorites = loadFavoriteIds(m.favoriteSourceKey)
    m.recentIds = loadRecentIds(m.favoriteSourceKey)
    m.watchProgress = loadWatchProgress(m.favoriteSourceKey)
    m.showingRecent = false
    m.showingContinue = false
    m.continueParentChannels = invalid
    m.continueParentSourceName = ""
    m.recentParentChannels = invalid
    m.recentParentSourceName = ""
    m.recentlyWatchedButton.visible = false
    m.epgGuide = {}
    m.selectedEpgChannelId = ""
    m.showingFavorites = false
    m.favoriteParentChannels = invalid
    m.favoriteParentSourceName = ""
    m.selectedChannelId = ""
    m.toggleFavoriteButton.visible = false
    m.favoritesButton.visible = false
    m.recentlyWatchedButton.visible = false
    m.channelList.content = CreateObject("roSGNode", "ContentNode")

    m.playlistTask = CreateObject("roSGNode", "PlaylistTask")
    m.playlistTask.url = url
    m.playlistTask.observeField("channels", "onPlaylistLoaded")
    m.playlistTask.observeField("error", "onPlaylistError")
    m.playlistTask.control = "RUN"
end sub

sub onXtreamConnect()
    server = trimWhitespace(m.xtreamServer.text)
    username = trimWhitespace(m.xtreamUsername.text)
    password = m.xtreamPassword.text

    if not isHttpUrl(server)
        m.status.text = "Enter a valid HTTP or HTTPS Xtream server URL."
        return
    end if
    if username = "" or password = ""
        m.status.text = "Enter both your Xtream username and password."
        return
    end if

    m.status.text = "Connecting to Xtream and loading live channels…"
    m.favoriteSourceKey = makeFavoriteSourceKey("xtream", LCase(server) + "|" + username)
    m.favorites = loadFavoriteIds(m.favoriteSourceKey)
    m.recentIds = loadRecentIds(m.favoriteSourceKey)
    m.watchProgress = loadWatchProgress(m.favoriteSourceKey)
    m.showingRecent = false
    m.showingContinue = false
    m.continueParentChannels = invalid
    m.continueParentSourceName = ""
    m.recentParentChannels = invalid
    m.recentParentSourceName = ""
    m.epgGuide = {}
    m.selectedEpgChannelId = ""
    m.showingFavorites = false
    m.favoriteParentChannels = invalid
    m.favoriteParentSourceName = ""
    m.selectedChannelId = ""
    m.toggleFavoriteButton.visible = false
    m.favoritesButton.visible = false
    m.channelList.content = CreateObject("roSGNode", "ContentNode")

    m.xtreamTask = CreateObject("roSGNode", "XtreamTask")
    m.xtreamTask.server = server
    m.xtreamTask.username = username
    m.xtreamTask.password = password
    m.xtreamTask.mode = "live"
    m.xtreamTask.seriesId = ""
    m.xtreamTask.observeField("channels", "onXtreamLoaded")
    m.xtreamTask.observeField("error", "onXtreamError")
    m.xtreamTask.control = "RUN"
end sub

sub onPlaylistLoaded()
    persistActiveSource("M3U", m.urlField.text, "", "", "", m.xmltvUrl.text)
    hideXtreamModeButtons()
    m.showingEpisodes = false
    m.seriesParentContent = invalid
    showChannels(m.playlistTask.channels, "M3U playlist")
    loadEpgGuide()
end sub

sub onXtreamLoaded()
    mode = m.xtreamTask.mode
    if mode = "episodes"
        showChannels(m.xtreamTask.channels, "Series episodes")
        m.status.text = "Episodes for " + m.seriesTitle + ". Press Back to return to the series catalogue."
        return
    end if

    m.showingEpisodes = false
    m.seriesParentContent = invalid
    persistActiveSource("Xtream", "", m.xtreamServer.text, m.xtreamUsername.text, m.xtreamPassword.text, m.xmltvUrl.text)
    showXtreamModeButtons()
    if mode = "movie"
        showChannels(m.xtreamTask.channels, "Xtream movies")
    else if mode = "series"
        showChannels(m.xtreamTask.channels, "Xtream series")
    else
        showChannels(m.xtreamTask.channels, "Xtream live TV")
        loadEpgGuide()
    end if
end sub

sub onLiveCatalogue()
    loadXtreamMode("live", "")
end sub

sub onMoviesCatalogue()
    loadXtreamMode("movie", "")
end sub

sub onSeriesCatalogue()
    loadXtreamMode("series", "")
end sub

sub loadXtreamMode(mode as String, seriesId as String)
    if mode <> "episodes"
        m.showingFavorites = false
        m.favoriteParentChannels = invalid
        m.favoriteParentSourceName = ""
        m.showingRecent = false
        m.recentParentChannels = invalid
        m.recentParentSourceName = ""
        m.showingContinue = false
        m.continueParentChannels = invalid
        m.continueParentSourceName = ""
    end if
    m.status.text = "Loading Xtream " + mode + " catalogue…"
    m.xtreamTask = CreateObject("roSGNode", "XtreamTask")
    m.xtreamTask.server = trimWhitespace(m.xtreamServer.text)
    m.xtreamTask.username = trimWhitespace(m.xtreamUsername.text)
    m.xtreamTask.password = m.xtreamPassword.text
    m.xtreamTask.mode = mode
    m.xtreamTask.seriesId = seriesId
    m.xtreamTask.observeField("channels", "onXtreamLoaded")
    m.xtreamTask.observeField("error", "onXtreamError")
    m.xtreamTask.control = "RUN"
end sub

sub showXtreamModeButtons()
    m.liveCatalogueButton.visible = true
    m.moviesCatalogueButton.visible = true
    m.seriesCatalogueButton.visible = true
end sub

sub hideXtreamModeButtons()
    m.liveCatalogueButton.visible = false
    m.moviesCatalogueButton.visible = false
    m.seriesCatalogueButton.visible = false
end sub

sub showChannels(channels as Dynamic, sourceName as String)
    if channels = invalid or channels.Count() = 0
        m.status.text = "No playable entries were found."
        return
    end if
    m.allChannels = channels
    m.catalogueSourceName = sourceName
    renderCatalogue()
    m.channelList.SetFocus(true)
end sub

sub onCatalogueFilterChanged()
    rememberSearch(trimWhitespace(m.searchField.text))
    if not m.showingEpisodes then renderCatalogue()
end sub

sub renderCatalogue()
    content = CreateObject("roSGNode", "ContentNode")
    searchTerm = LCase(trimWhitespace(m.searchField.text))
    categoryTerm = LCase(trimWhitespace(m.categoryFilter.text))
    filteredCount = 0

    for each channel in m.allChannels
        channelName = ""
        if channel.DoesExist("name") and channel.name <> invalid then channelName = channel.name
        groupTitle = ""
        if channel.DoesExist("groupTitle") and channel.groupTitle <> invalid then groupTitle = channel.groupTitle
        searchableText = LCase(channelName + " " + groupTitle)
        matchesSearch = searchTerm = "" or Instr(1, searchableText, searchTerm) > 0
        matchesCategory = categoryTerm = "" or Instr(1, LCase(groupTitle), categoryTerm) > 0

        channelIdForFilter = ""
        if channel.DoesExist("id") and channel.id <> invalid then channelIdForFilter = channel.id
        isFavoriteForFilter = channelIdForFilter <> "" and m.favorites.DoesExist(channelIdForFilter)
        matchesFavoriteForFilter = not m.showingFavorites or isFavoriteForFilter
        matchesRecentForFilter = not m.showingRecent or (channelIdForFilter <> "" and m.recentIds.Find(channelIdForFilter) >= 0)
        matchesKidsFilter = not rokuIsKidsProfile(m.profiles, m.activeProfileID) or not rokuIsAdultContent(channelName, groupTitle)
        if matchesSearch and matchesCategory and matchesFavoriteForFilter and matchesRecentForFilter and matchesKidsFilter
            item = content.CreateChild("ContentNode")
            item.title = channelName
            item.description = groupTitle
            item.url = channel.url
            item.hdPosterUrl = channel.logoUrl
            contentType = "TV"
            if channel.DoesExist("contentType") and channel.contentType <> invalid
                contentType = channel.contentType
            end if
            seriesId = ""
            if channel.DoesExist("seriesId") and channel.seriesId <> invalid
                seriesId = channel.seriesId
            end if
            epgChannelId = ""
            if channel.DoesExist("epgChannelId") and channel.epgChannelId <> invalid
                epgChannelId = channel.epgChannelId
            else if channel.DoesExist("tvgId") and channel.tvgId <> invalid
                epgChannelId = channel.tvgId
            end if
            channelId = ""
            if channel.DoesExist("id") and channel.id <> invalid then channelId = channel.id
            item.AddFields({ contentType: contentType, seriesId: seriesId, epgChannelId: epgChannelId, channelId: channelId })
            filteredCount = filteredCount + 1
        end if
    end for

    m.channelList.content = content
    m.favoritesButton.visible = not m.showingEpisodes and not m.showingRecent and not m.showingContinue
    m.recentlyWatchedButton.visible = not m.showingEpisodes and not m.showingFavorites and not m.showingContinue
    m.continueWatchingButton.visible = not m.showingEpisodes and not m.showingFavorites and not m.showingRecent
    if m.showingFavorites
        m.favoritesButton.text = "All Channels"
    else
        m.favoritesButton.text = rokuUiText("favourites")
    end if
    if m.showingRecent
        m.recentlyWatchedButton.text = "All Channels"
    else
        m.recentlyWatchedButton.text = rokuUiText("recent")
    end if
    if m.showingContinue
        m.continueWatchingButton.text = "All Videos"
    else
        m.continueWatchingButton.text = rokuUiText("continue")
    end if
    updateFavoriteButton()
    if filteredCount = 0
        m.status.text = "No " + m.catalogueSourceName + " entries match these filters."
    else
        m.status.text = StrI(filteredCount) + " of " + StrI(m.allChannels.Count()) + " " + m.catalogueSourceName + " entries. Select a playable item."
    end if
end sub

sub onFavoritesCatalogue()
    if m.showingFavorites
        m.showingFavorites = false
        if m.favoriteParentChannels <> invalid then m.allChannels = m.favoriteParentChannels
        m.catalogueSourceName = m.favoriteParentSourceName
        m.favoriteParentChannels = invalid
        m.favoriteParentSourceName = ""
        renderCatalogue()
        return
    end if

    m.favoriteParentChannels = m.allChannels
    m.favoriteParentSourceName = m.catalogueSourceName
    m.showingFavorites = true
    favorites = []
    for each channel in m.allChannels
        if channel.DoesExist("id") and channel.id <> invalid and m.favorites.DoesExist(channel.id)
            favorites.Push(channel)
        end if
    end for
    if favorites.Count() = 0
        m.showingFavorites = false
        m.favoriteParentChannels = invalid
        m.favoriteParentSourceName = ""
        m.status.text = "No favourites in the current source."
        return
    end if
    showChannels(favorites, "Favourites")
    m.showingFavorites = true
    renderCatalogue()
end sub

sub onRecentlyWatchedCatalogue()
    if m.showingRecent
        m.showingRecent = false
        if m.recentParentChannels <> invalid then m.allChannels = m.recentParentChannels
        m.catalogueSourceName = m.recentParentSourceName
        m.recentParentChannels = invalid
        m.recentParentSourceName = ""
        renderCatalogue()
        return
    end if

    m.recentParentChannels = m.allChannels
    m.recentParentSourceName = m.catalogueSourceName
    recent = []
    for each recentId in m.recentIds
        for each channel in m.allChannels
            if channel.DoesExist("id") and channel.id = recentId
                recent.Push(channel)
                exit for
            end if
        end for
    end for
    if recent.Count() = 0
        m.recentParentChannels = invalid
        m.recentParentSourceName = ""
        m.status.text = "No recently watched items in the current catalogue."
        return
    end if
    showChannels(recent, "Recently watched")
    m.showingRecent = true
    renderCatalogue()
end sub

sub onContinueWatchingCatalogue()
    if m.showingContinue
        m.showingContinue = false
        if m.continueParentChannels <> invalid then m.allChannels = m.continueParentChannels
        m.catalogueSourceName = m.continueParentSourceName
        m.continueParentChannels = invalid
        m.continueParentSourceName = ""
        renderCatalogue()
        return
    end if

    m.continueParentChannels = m.allChannels
    m.continueParentSourceName = m.catalogueSourceName
    resumable = []
    for each channel in m.allChannels
        if channel.DoesExist("id") and channel.id <> invalid and m.watchProgress.DoesExist(channel.id)
            resumable.Push(channel)
        end if
    end for
    if resumable.Count() = 0
        m.continueParentChannels = invalid
        m.continueParentSourceName = ""
        m.status.text = "No items are ready to continue in the current catalogue."
        return
    end if
    showChannels(resumable, "Continue Watching")
    m.showingContinue = true
    renderCatalogue()
end sub

sub recordRecentlyWatched(channelId as String)
    if channelId = "" or m.favoriteSourceKey = "" then return
    updated = [channelId]
    for each existingId in m.recentIds
        if existingId <> channelId and updated.Count() < 50
            updated.Push(existingId)
        end if
    end for
    m.recentIds = updated
    section = CreateObject("roRegistrySection", "DRIFT")
    if section <> invalid
        section.Write(rokuLibraryKey("recentIds", m.favoriteSourceKey, m.activeProfileID), FormatJson(m.recentIds))
        section.Flush()
    end if
end sub

function loadWatchProgress(sourceKey as String) as Object
    result = {}
    if sourceKey = "" then return result
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return result
    stored = section.Read(rokuLibraryKey("watchProgress", sourceKey, m.activeProfileID))
    if (stored = invalid or stored = "") and m.activeProfileID = "default"
        stored = section.Read("watchProgress." + sourceKey)
        if stored <> invalid and stored <> ""
            section.Write(rokuLibraryKey("watchProgress", sourceKey, "default"), stored)
            section.Flush()
        end if
    end if
    if stored = invalid or stored = "" then return result
    parsed = ParseJson(stored)
    if parsed <> invalid and type(parsed) = "roAssociativeArray"
        for each channelId in parsed.GetFields()
            position = parsed[channelId]
            if channelId <> "" and position <> invalid and position > 0
                result[channelId] = position
            end if
        end for
    end if
    return result
end function

sub persistWatchProgress()
    if m.favoriteSourceKey = "" then return
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return
    section.Write(rokuLibraryKey("watchProgress", m.favoriteSourceKey, m.activeProfileID), FormatJson(m.watchProgress))
    section.Flush()
end sub

sub saveCurrentWatchProgress()
    if m.currentProgressId = "" or m.favoriteSourceKey = "" then return
    position = m.video.position
    duration = m.video.duration
    if position = invalid or position < 30 then return
    if duration <> invalid and duration > 0 and duration - position <= 60
        if m.watchProgress.DoesExist(m.currentProgressId) then m.watchProgress.Delete(m.currentProgressId)
    else
        m.watchProgress[m.currentProgressId] = position
    end if
    persistWatchProgress()
end sub

sub onPlaybackPositionChanged()
    saveCurrentWatchProgress()
end sub

function loadRecentIds(sourceKey as String) as Object
    result = []
    if sourceKey = "" then return result
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return result
    stored = section.Read(rokuLibraryKey("recentIds", sourceKey, m.activeProfileID))
    if (stored = invalid or stored = "") and m.activeProfileID = "default"
        stored = section.Read("recentIds." + sourceKey)
        if stored <> invalid and stored <> ""
            section.Write(rokuLibraryKey("recentIds", sourceKey, "default"), stored)
            section.Flush()
        end if
    end if
    if stored = invalid or stored = "" then return result
    parsed = ParseJson(stored)
    if parsed <> invalid and type(parsed) = "roArray"
        for each itemId in parsed
            if itemId <> invalid and itemId <> "" and result.Count() < 50
                if result.Find(itemId) < 0 then result.Push(itemId)
            end if
        end for
    end if
    return result
end function

sub onToggleFavorite()
    if m.selectedChannelId = ""
        m.status.text = "Select a channel or movie first."
        return
    end if
    if m.favorites.DoesExist(m.selectedChannelId)
        m.favorites.Delete(m.selectedChannelId)
        m.status.text = "Removed from favourites."
    else
        m.favorites[m.selectedChannelId] = true
        m.status.text = "Added to favourites."
    end if
    saveFavoriteIds(m.favorites, m.favoriteSourceKey)
    updateFavoriteButton()
    if m.showingFavorites then renderCatalogue()
end sub

sub updateFavoriteButton()
    if m.showingEpisodes or m.selectedChannelId = ""
        m.toggleFavoriteButton.visible = false
        return
    end if
    m.toggleFavoriteButton.visible = true
    if m.favorites.DoesExist(m.selectedChannelId)
        m.toggleFavoriteButton.text = "Remove Favourite"
    else
        m.toggleFavoriteButton.text = "Add Favourite"
    end if
end sub

function makeFavoriteSourceKey(sourceType as String, identity as String) as String
    bytes = CreateObject("roByteArray")
    bytes.FromAsciiString(sourceType + "|" + identity)
    digest = CreateObject("roEVPDigest")
    if digest.Setup("sha256") <> 0 then return ""
    hash = digest.Process(bytes)
    if hash = invalid or hash = "" then return ""
    return LCase(hash)
end function

function loadFavoriteIds(sourceKey as String) as Object
    result = {}
    if sourceKey = "" then return result
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return result

    ' Older builds stored favourites globally. Migrate that legacy list once
    ' to the first source opened after this update, then keep future sources isolated.
    migration = section.Read("favoriteSourceMigrationV1")
    if migration <> "1"
        legacy = section.Read("favoriteIds")
        if legacy <> invalid and legacy <> ""
            section.Write("favoriteIds." + sourceKey, legacy)
        end if
        section.Write("favoriteSourceMigrationV1", "1")
        section.Flush()
    end if

    stored = section.Read(rokuLibraryKey("favoriteIds", sourceKey, m.activeProfileID))
    if (stored = invalid or stored = "") and m.activeProfileID = "default"
        stored = section.Read("favoriteIds." + sourceKey)
        if stored <> invalid and stored <> ""
            section.Write(rokuLibraryKey("favoriteIds", sourceKey, "default"), stored)
            section.Flush()
        end if
    end if
    if stored = invalid or stored = "" then return result
    parsed = ParseJson(stored)
    if parsed <> invalid and type(parsed) = "roArray"
        for each channelId in parsed
            if channelId <> invalid and channelId <> ""
                result[channelId] = true
            end if
        end for
    end if
    return result
end function

sub saveFavoriteIds(favorites as Object, sourceKey as String)
    if sourceKey = "" then return
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return
    channelIds = favorites.GetFields()
    section.Write(rokuLibraryKey("favoriteIds", sourceKey, m.activeProfileID), FormatJson(channelIds))
    section.Flush()
end sub

sub onPlaylistError()
    message = m.playlistTask.error
    if message = invalid or message = ""
        message = "Could not load this playlist."
    end if
    m.status.text = message
end sub

sub onXtreamError()
    message = m.xtreamTask.error
    if message = invalid or message = ""
        message = "Could not connect to this Xtream provider."
    end if
    m.status.text = message
end sub

sub onChannelSelected()
    index = m.channelList.itemSelected
    if index < 0 then return

    item = m.channelList.content.GetChild(index)
    if item = invalid or item.url = invalid then return

    m.selectedChannelId = ""
    if item.DoesExist("channelId") and item.channelId <> invalid then m.selectedChannelId = item.channelId
    updateFavoriteButton()

    contentType = "TV"
    if item.DoesExist("contentType") and item.contentType <> invalid
        contentType = item.contentType
    end if
    if contentType = "SERIES"
        m.epgNow.text = ""
        m.epgNext.text = ""
        m.seriesParentContent = m.channelList.content
        m.seriesParentChannels = m.allChannels
        m.seriesParentSourceName = m.catalogueSourceName
        m.seriesParentWasFavorites = m.showingFavorites
        m.seriesParentWasRecent = m.showingRecent
        m.seriesParentWasContinue = m.showingContinue
        m.showingFavorites = false
        m.showingRecent = false
        m.showingContinue = false
        m.seriesTitle = item.title
        m.showingEpisodes = true
        seriesId = ""
        if item.DoesExist("seriesId") and item.seriesId <> invalid then seriesId = item.seriesId
        loadXtreamMode("episodes", seriesId)
        return
    end if

    if rokuIsKidsProfile(m.profiles, m.activeProfileID) and rokuIsAdultContent(item.title, item.description)
        m.status.text = "This item is hidden by Kids Mode."
        return
    end if

    if contentType = "TV" then loadEpgForItem(item)
    streamUrl = item.url
    path = LCase(streamUrl)
    queryIndex = Instr(1, path, "?")
    if queryIndex > 0 then path = Left(path, queryIndex - 1)
    fragmentIndex = Instr(1, path, "#")
    if fragmentIndex > 0 then path = Left(path, fragmentIndex - 1)

    streamFormat = ""
    if Right(path, 5) = ".m3u8"
        streamFormat = "hls"
    else if Right(path, 4) = ".mp4"
        streamFormat = "mp4"
    else if Right(path, 4) = ".mpd"
        streamFormat = "dash"
    else
        m.status.text = "This Roku player supports HLS, MP4 and DASH URLs. This stream needs a platform-specific format adapter."
        return
    end if

    saveCurrentWatchProgress()
    m.currentProgressId = ""
    if contentType <> "TV" and m.selectedChannelId <> ""
        m.currentProgressId = m.selectedChannelId
    end if
    m.pendingRecentId = m.selectedChannelId
    videoContent = CreateObject("roSGNode", "ContentNode")
    videoContent.url = streamUrl
    videoContent.title = item.title
    videoContent.streamFormat = streamFormat
    if m.currentProgressId <> "" and m.watchProgress.DoesExist(m.currentProgressId)
        resumePosition = m.watchProgress[m.currentProgressId]
        if resumePosition <> invalid and resumePosition > 30 then videoContent.playStart = resumePosition
    end if

    m.playbackRetryTimer.control = "stop"
    m.playbackRetryCount = 0
    applyAspectRatio()
    subtitleUrl = trimWhitespace(m.subtitleUrl.text)
    if isHttpUrl(subtitleUrl)
        videoContent.subtitleTracks = [{ Language: "und", Description: "External", TrackName: subtitleUrl }]
    end if
    m.currentVideoContent = videoContent
    m.video.content = videoContent
    m.video.visible = true
    m.video.control = "play"
    m.video.SetFocus(true)
    showPlayerControls(true)
    m.audioTrackIndex = 0
    m.subtitleTrackIndex = -1
end sub

sub loadEpgGuide()
    feedUrl = trimWhitespace(m.xmltvUrl.text)
    if feedUrl = "" then return
    m.epgNow.text = "Loading TV guide…"
    m.epgNext.text = ""
    m.epgTask = CreateObject("roSGNode", "EpgTask")
    m.epgTask.url = feedUrl
    m.epgTask.observeField("guide", "onEpgGuideLoaded")
    m.epgTask.observeField("error", "onEpgError")
    m.epgTask.control = "RUN"
end sub

sub loadEpgForItem(item as Object)
    m.epgNow.text = ""
    m.epgNext.text = ""
    m.selectedEpgChannelId = ""
    if item.DoesExist("epgChannelId") and item.epgChannelId <> invalid
        m.selectedEpgChannelId = trimWhitespace(item.epgChannelId)
    end if
    if m.selectedEpgChannelId = "" then return
    displayEpgForChannel(m.selectedEpgChannelId)
end sub

sub onEpgGuideLoaded()
    m.epgGuide = m.epgTask.guide
    if m.selectedEpgChannelId <> ""
        displayEpgForChannel(m.selectedEpgChannelId)
    else
        m.epgNow.text = "TV guide loaded. Select a channel with an EPG ID."
        m.epgNext.text = ""
    end if
end sub

sub displayEpgForChannel(channelId as String)
    if m.epgGuide = invalid or not m.epgGuide.DoesExist(channelId)
        m.epgNow.text = "Now: No programme information for this channel."
        m.epgNext.text = ""
        return
    end if
    entry = m.epgGuide[channelId]
    if entry.currentTitle = ""
        m.epgNow.text = "Now: No current programme found."
    else
        m.epgNow.text = "Now: " + entry.currentTitle
        if entry.currentDescription <> invalid and entry.currentDescription <> ""
            m.epgNow.text = m.epgNow.text + " — " + entry.currentDescription
        end if
    end if
    if entry.nextTitle = ""
        m.epgNext.text = "Next: No upcoming programme found."
    else
        m.epgNext.text = "Next: " + entry.nextTitle
        if entry.nextDescription <> invalid and entry.nextDescription <> ""
            m.epgNext.text = m.epgNext.text + " — " + entry.nextDescription
        end if
    end if
end sub

sub onEpgError()
    message = m.epgTask.error
    if message <> invalid and message <> ""
        m.epgNow.text = "TV guide unavailable: " + message
        m.epgNext.text = ""
    end if
end sub

sub onVideoStateChanged()
    if m.video.state = "playing" and m.pendingRecentId <> ""
        recordRecentlyWatched(m.pendingRecentId)
        m.pendingRecentId = ""
    end if
    if m.video.state = "error"
        if m.playbackRetryCount < 2 and m.currentVideoContent <> invalid
            m.playbackRetryCount = m.playbackRetryCount + 1
            delaySeconds = 2.0
            if m.playbackRetryCount = 2 then delaySeconds = 4.0
            m.status.text = "Playback interrupted. Retrying (" + StrI(m.playbackRetryCount) + "/2)…"
            m.playbackRetryTimer.duration = delaySeconds
            m.playbackRetryTimer.control = "start"
        else
            m.pendingRecentId = ""
            m.status.text = "Roku could not play this stream after two retries. Check the URL, codec and device support."
            showPlayerControls(false)
        end if
    else if m.video.state = "finished"
        saveCurrentWatchProgress()
        m.currentProgressId = ""
        m.pendingRecentId = ""
        m.playbackRetryTimer.control = "stop"
        m.video.visible = false
        m.currentVideoContent = invalid
        showPlayerControls(false)
        m.channelList.SetFocus(true)
    end if
end sub

sub onPlaybackRetry()
    if m.currentVideoContent = invalid or not m.video.visible then return
    m.video.content = m.currentVideoContent
    m.video.control = "play"
end sub

sub onPreviousChannel()
    stepLiveChannel(-1)
end sub

sub onNextChannel()
    stepLiveChannel(1)
end sub

sub stepLiveChannel(delta as Integer)
    if not m.video.visible or m.channelList.content = invalid then return
    count = m.channelList.content.GetChildCount()
    if count <= 0 then return
    current = m.channelList.itemSelected
    if current < 0 then current = 0
    nextIndex = current + delta
    if nextIndex < 0 then nextIndex = count - 1
    if nextIndex >= count then nextIndex = 0
    m.channelList.jumpToItem = nextIndex
    m.channelList.itemSelected = nextIndex
    onChannelSelected()
end sub

sub onCyclePlaybackSpeed()
    if m.playbackSpeed = 1.0
        m.playbackSpeed = 1.25
    else if m.playbackSpeed = 1.25
        m.playbackSpeed = 1.5
    else if m.playbackSpeed = 1.5
        m.playbackSpeed = 2.0
    else if m.playbackSpeed = 2.0
        m.playbackSpeed = 0.75
    else
        m.playbackSpeed = 1.0
    end if
    m.playbackSpeedButton.text = Str(m.playbackSpeed).Trim() + "x"
    if m.video.hasField("playbackSpeed")
        m.video.playbackSpeed = m.playbackSpeed
    else
        m.status.text = "This Roku firmware does not expose playback speed. Playback continues at the default rate."
    end if
end sub

sub onRestartPlayback()
    if not m.video.visible then return
    m.video.seek = 0
    m.video.control = "play"
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if press and key = "back" and m.profilesPanel.visible
        onProfilesClose()
        return true
    end if
    if press and key = "back" and m.video.visible
        saveCurrentWatchProgress()
        m.currentProgressId = ""
        m.playbackRetryTimer.control = "stop"
        m.video.control = "stop"
        m.video.visible = false
        m.currentVideoContent = invalid
        m.pendingRecentId = ""
        m.playbackRetryCount = 0
        showPlayerControls(false)
        m.channelList.SetFocus(true)
        return true
    end if
    if press and key = "back" and m.showingContinue and not m.showingEpisodes
        m.showingContinue = false
        if m.continueParentChannels <> invalid then m.allChannels = m.continueParentChannels
        m.catalogueSourceName = m.continueParentSourceName
        m.continueParentChannels = invalid
        m.continueParentSourceName = ""
        renderCatalogue()
        return true
    end if
    if press and key = "back" and m.showingRecent and not m.showingEpisodes
        m.showingRecent = false
        if m.recentParentChannels <> invalid then m.allChannels = m.recentParentChannels
        m.catalogueSourceName = m.recentParentSourceName
        m.recentParentChannels = invalid
        m.recentParentSourceName = ""
        renderCatalogue()
        return true
    end if
    if press and key = "back" and m.showingFavorites and not m.showingEpisodes
        m.showingFavorites = false
        if m.favoriteParentChannels <> invalid then m.allChannels = m.favoriteParentChannels
        m.catalogueSourceName = m.favoriteParentSourceName
        m.favoriteParentChannels = invalid
        m.favoriteParentSourceName = ""
        renderCatalogue()
        return true
    end if
    if press and key = "back" and m.showingEpisodes
        if m.seriesParentChannels <> invalid then m.allChannels = m.seriesParentChannels
        m.catalogueSourceName = m.seriesParentSourceName
        m.showingEpisodes = false
        m.showingFavorites = m.seriesParentWasFavorites
        m.showingRecent = m.seriesParentWasRecent
        m.showingContinue = m.seriesParentWasContinue
        m.seriesParentContent = invalid
        m.seriesParentChannels = invalid
        m.seriesParentSourceName = ""
        m.seriesParentWasFavorites = false
        m.seriesParentWasRecent = false
        m.seriesParentWasContinue = false
        showXtreamModeButtons()
        renderCatalogue()
        m.status.text = "Series catalogue. Select a series to view its episodes."
        m.channelList.SetFocus(true)
        return true
    end if
    return false
end function

function isHttpUrl(value as String) as Boolean
    lowerValue = LCase(value)
    return Left(lowerValue, 7) = "http://" or Left(lowerValue, 8) = "https://"
end function

function trimWhitespace(value as String) as String
    startIndex = 1
    endIndex = Len(value)

    while startIndex <= endIndex
        character = Mid(value, startIndex, 1)
        if character <> " " and character <> Chr(9) and character <> Chr(10) and character <> Chr(13) then exit while
        startIndex = startIndex + 1
    end while

    while endIndex >= startIndex
        character = Mid(value, endIndex, 1)
        if character <> " " and character <> Chr(9) and character <> Chr(10) and character <> Chr(13) then exit while
        endIndex = endIndex - 1
    end while

    if endIndex < startIndex then return ""
    return Mid(value, startIndex, endIndex - startIndex + 1)
end function

sub onPremiumOpen()
    m.premiumPanel.visible = true
    m.premiumQr.visible = false
    m.premiumActivationUrl.text = ""
    m.premiumDeviceId.text = "DRIFT Device ID: Registering…"
    m.premiumStatus.text = "Creating a secure device registration…"
    startPremiumTask("register")
    m.premiumCreateQrButton.setFocus(true)
end sub

sub onPremiumCreateQr()
    startPremiumTask("pairing")
end sub

sub onPremiumRefresh()
    startPremiumTask("refresh")
end sub

sub onPremiumClose()
    m.premiumPanel.visible = false
    m.premiumButton.setFocus(true)
end sub

sub startPremiumTask(action as String)
    config = getDriftSupabaseConfig()
    if config = invalid then
        m.premiumStatus.text = "DRIFT activation configuration is unavailable."
        return
    end if

    m.premiumTask = CreateObject("roSGNode", "LicensingTask")
    m.premiumTask.action = action
    m.premiumTask.supabaseUrl = config.url
    m.premiumTask.anonKey = config.anonKey
    m.premiumTask.observeField("done", "onPremiumTaskDone")
    m.premiumTask.control = "RUN"
end sub

sub onPremiumTaskDone()
    if m.premiumTask = invalid or m.premiumTask.result = invalid then
        m.premiumStatus.text = "The DRIFT licensing service returned no response."
        return
    end if

    result = m.premiumTask.result
    if result.error <> invalid and result.error <> "" then
        m.premiumStatus.text = result.error
        return
    end if

    if result.deviceId <> invalid and result.deviceId <> "" then
        m.premiumDeviceId.text = "DRIFT Device ID: " + result.deviceId
    end if
    if result.status <> invalid and result.status <> "" then
        m.premiumStatus.text = result.status
    end if
    if result.activationUrl <> invalid and result.activationUrl <> "" then
        m.premiumQr.text = result.activationUrl
        m.premiumQr.visible = true
        m.premiumActivationUrl.text = result.activationUrl
        m.premiumStatus.text = "Scan this QR code with your phone. The pairing link expires in ten minutes."
    end if
end sub

sub updateKidsModeButton()
    if rokuIsKidsProfile(m.profiles, m.activeProfileID)
        m.kidsModeButton.text = rokuUiText("kidsOn")
    else
        m.kidsModeButton.text = rokuUiText("kidsOff")
    end if
end sub

sub refreshProfilesSummary()
    profile = rokuFindProfile(m.profiles, m.profiles[m.profileCursor].id)
    if profile = invalid then profile = m.profiles[0]
    kidsLabel = "off"
    if profile.kids = true then kidsLabel = "on"
    activeLabel = ""
    if profile.id = m.activeProfileID then activeLabel = " (active)"
    m.profilesSummary.text = profile.name + activeLabel + " · Kids Mode " + kidsLabel + " · " + StrI(m.profiles.Count()) + "/8 profiles"
    m.profileNameField.text = profile.name
end sub

sub reloadActiveLibrary()
    if m.favoriteSourceKey = "" then return
    m.favorites = loadFavoriteIds(m.favoriteSourceKey)
    m.recentIds = loadRecentIds(m.favoriteSourceKey)
    m.watchProgress = loadWatchProgress(m.favoriteSourceKey)
    m.showingFavorites = false
    m.showingRecent = false
    m.showingContinue = false
    updateKidsModeButton()
    if m.allChannels <> invalid and m.allChannels.Count() > 0 then renderCatalogue()
end sub

sub onProfilesOpen()
    m.profilesPanel.visible = true
    m.profileCursor = 0
    for i = 0 to m.profiles.Count() - 1
        if m.profiles[i].id = m.activeProfileID then m.profileCursor = i
    end for
    m.pendingProfileAction = ""
    m.pendingProfileID = ""
    m.kidsPinField.text = ""
    refreshProfilesSummary()
    m.profilesStatus.text = "Kids Mode hides provider-labelled adult titles. Leaving Kids Mode requires the PIN."
    m.profileUseButton.setFocus(true)
end sub

sub onProfilesClose()
    m.profilesPanel.visible = false
    m.pendingProfileAction = ""
    m.profilesButton.setFocus(true)
end sub

sub onProfilePrev()
    if m.profiles.Count() = 0 then return
    m.profileCursor = m.profileCursor - 1
    if m.profileCursor < 0 then m.profileCursor = m.profiles.Count() - 1
    refreshProfilesSummary()
end sub

sub onProfileNext()
    if m.profiles.Count() = 0 then return
    m.profileCursor = (m.profileCursor + 1) mod m.profiles.Count()
    refreshProfilesSummary()
end sub

sub applyActiveProfile(profileId as String)
    m.activeProfileID = profileId
    rokuSaveActiveProfileID(profileId)
    reloadActiveLibrary()
    refreshProfilesSummary()
    m.status.text = "Switched profile."
end sub

function selectedCursorProfile() as Object
    if m.profileCursor < 0 or m.profileCursor >= m.profiles.Count() then return m.profiles[0]
    return m.profiles[m.profileCursor]
end function

sub requireKidsPin(action as String, profileId as String)
    if rokuLoadPinRecord() = invalid
        m.profilesStatus.text = "Set a Kids Mode PIN before leaving Kids Mode."
        m.pendingProfileAction = "savePin"
        return
    end if
    m.pendingProfileAction = action
    m.pendingProfileID = profileId
    m.profilesStatus.text = "Enter the Kids Mode PIN to continue."
    m.kidsPinField.setFocus(true)
end sub

sub onProfileUse()
    profile = selectedCursorProfile()
    if profile.id = m.activeProfileID then return
    if rokuIsKidsProfile(m.profiles, m.activeProfileID) and not rokuIsKidsProfile(m.profiles, profile.id)
        requireKidsPin("switch", profile.id)
        return
    end if
    applyActiveProfile(profile.id)
end sub

sub onProfileAdd()
    if m.profiles.Count() >= 8
        m.profilesStatus.text = "DRIFT supports up to 8 profiles."
        return
    end if
    name = rokuValidatedProfileName(m.profileNameField.text)
    if name = ""
        m.profilesStatus.text = "Enter a profile name of 1 to 24 characters."
        return
    end if
    profile = { id: rokuNewProfileId(), name: name, kids: false }
    m.profiles.Push(profile)
    rokuSaveProfiles(m.profiles)
    m.profileCursor = m.profiles.Count() - 1
    applyActiveProfile(profile.id)
    m.profilesStatus.text = "Profile added."
end sub

sub onProfileRename()
    name = rokuValidatedProfileName(m.profileNameField.text)
    if name = ""
        m.profilesStatus.text = "Enter a profile name of 1 to 24 characters."
        return
    end if
    profile = selectedCursorProfile()
    profile.name = name
    m.profiles[m.profileCursor] = profile
    rokuSaveProfiles(m.profiles)
    refreshProfilesSummary()
    m.profilesStatus.text = "Profile renamed."
end sub

sub onProfileDelete()
    profile = selectedCursorProfile()
    if profile.id = "default"
        m.profilesStatus.text = "The Default profile cannot be deleted."
        return
    end if
    if rokuIsKidsProfile(m.profiles, profile.id)
        requireKidsPin("delete", profile.id)
        return
    end if
    deleteProfileById(profile.id)
end sub

sub deleteProfileById(profileId as String)
    updated = []
    for each profile in m.profiles
        if profile.id <> profileId then updated.Push(profile)
    end for
    m.profiles = updated
    rokuSaveProfiles(m.profiles)
    if m.activeProfileID = profileId then applyActiveProfile("default")
    m.profileCursor = 0
    refreshProfilesSummary()
    m.profilesStatus.text = "Profile deleted."
end sub

sub onProfileKidsToggle()
    profile = selectedCursorProfile()
    if profile.kids = true
        requireKidsPin("disableKids", profile.id)
        return
    end if
    profile.kids = true
    m.profiles[m.profileCursor] = profile
    rokuSaveProfiles(m.profiles)
    if profile.id = m.activeProfileID then reloadActiveLibrary()
    refreshProfilesSummary()
    m.profilesStatus.text = "Kids Mode enabled for this profile."
end sub

sub onKidsPinSubmit()
    pin = trimWhitespace(m.kidsPinField.text)
    if m.pendingProfileAction = "" or m.pendingProfileAction = "savePin"
        existing = rokuLoadPinRecord()
        if existing <> invalid
            if not rokuVerifyPin(pin)
                m.profilesStatus.text = "Enter the current Kids Mode PIN before setting a new one."
                return
            end if
            m.pendingProfileAction = "savePinConfirmed"
            m.kidsPinField.text = ""
            m.profilesStatus.text = "Enter a new 6-12 digit Kids Mode PIN."
            return
        end if
        if not rokuSavePinRecord(pin)
            m.profilesStatus.text = "Use a Kids Mode PIN containing 6-12 digits."
            return
        end if
        m.kidsPinField.text = ""
        m.pendingProfileAction = ""
        m.profilesStatus.text = "Kids Mode PIN saved."
        return
    end if
    if m.pendingProfileAction = "savePinConfirmed"
        if not rokuSavePinRecord(pin)
            m.profilesStatus.text = "Use a Kids Mode PIN containing 6-12 digits."
            return
        end if
        m.kidsPinField.text = ""
        m.pendingProfileAction = ""
        m.profilesStatus.text = "Kids Mode PIN saved."
        return
    end if
    if not rokuVerifyPin(pin)
        m.profilesStatus.text = "Incorrect Kids Mode PIN."
        return
    end if
    action = m.pendingProfileAction
    profileId = m.pendingProfileID
    m.pendingProfileAction = ""
    m.pendingProfileID = ""
    m.kidsPinField.text = ""
    if action = "switch"
        applyActiveProfile(profileId)
    else if action = "delete"
        deleteProfileById(profileId)
    else if action = "disableKids"
        for i = 0 to m.profiles.Count() - 1
            if m.profiles[i].id = profileId
                profile = m.profiles[i]
                profile.kids = false
                m.profiles[i] = profile
            end if
        end for
        rokuSaveProfiles(m.profiles)
        if profileId = m.activeProfileID then reloadActiveLibrary()
        refreshProfilesSummary()
        m.profilesStatus.text = "Kids Mode disabled."
    end if
end sub

function rokuLoadUiLanguage() as String
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return "en"
    stored = LCase(rokuTrimWhitespace(section.Read("uiLanguage")))
    if stored = "el" or stored = "es" or stored = "fr" or stored = "de" then return stored
    return "en"
end function

sub rokuSaveUiLanguage(code as String)
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return
    section.Write("uiLanguage", code)
    section.Flush()
end sub

function rokuLoadAutoRefresh() as Boolean
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return false
    return section.Read("autoRefresh") = "on"
end function

sub rokuSaveAutoRefresh(enabled as Boolean)
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return
    if enabled
        section.Write("autoRefresh", "on")
    else
        section.Write("autoRefresh", "off")
    end if
    section.Flush()
end sub

function rokuLoadSearchHistory() as Object
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return []
    stored = section.Read("searchHistory")
    if stored = invalid or stored = "" then return []
    parsed = ParseJson(stored)
    if parsed = invalid or type(parsed) <> "roArray" then return []
    return parsed
end function

sub rememberSearch(query as String)
    if query = "" then return
    nextHistory = [query]
    for each item in m.searchHistory
        if item <> invalid and LCase(item) <> LCase(query) and nextHistory.Count() < 8
            nextHistory.Push(item)
        end if
    end for
    m.searchHistory = nextHistory
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return
    section.Write("searchHistory", FormatJson(m.searchHistory))
    section.Flush()
end sub

function rokuUiText(key as String) as String
    packs = {
        en: { help: "Help", test: "Test connection", export: "Export sources", import: "Import sources", guide: "TV guide", subtitle: "Load subtitle", live: "Live TV", movies: "Movies", series: "Series", favourites: "Favourites", recent: "Recently Watched", continue: "Continue Watching", profiles: "Profiles", premium: "Premium / Device", connectM3u: "Connect M3U", connectXtream: "Connect Xtream", nextSource: "Next saved source", forgetSource: "Forget saved source", addFavourite: "Add Favourite", kidsOn: "Kids Mode: On", kidsOff: "Kids Mode: Off", autoOn: "Auto refresh: On", autoOff: "Auto refresh: Off", previous: "Previous", next: "Next", restart: "Restart", audio: "Audio track", subtitles: "Subtitles", helpBody: "Add an authorised M3U or Xtream source, then browse Live TV, Movies and Series. Use Search, Favourites and Continue Watching. Premium activation uses the DRIFT Device ID. DRIFT does not sell channels or playlists." }
        el: { help: "Βοήθεια", test: "Δοκιμή σύνδεσης", export: "Εξαγωγή πηγών", import: "Εισαγωγή πηγών", guide: "Οδηγός TV", subtitle: "Φόρτωση υποτίτλων", live: "Ζωντανή TV", movies: "Ταινίες", series: "Σειρές", favourites: "Αγαπημένα", recent: "Πρόσφατα", continue: "Συνέχιση", profiles: "Προφίλ", premium: "Premium / Συσκευή", connectM3u: "Σύνδεση M3U", connectXtream: "Σύνδεση Xtream", nextSource: "Επόμενη πηγή", forgetSource: "Διαγραφή πηγής", addFavourite: "Προσθήκη αγαπημένου", kidsOn: "Παιδική λειτουργία: Ναι", kidsOff: "Παιδική λειτουργία: Όχι", autoOn: "Αυτόματη ανανέωση: Ναι", autoOff: "Αυτόματη ανανέωση: Όχι", previous: "Προηγούμενο", next: "Επόμενο", restart: "Επανεκκίνηση", audio: "Ήχος", subtitles: "Υπότιτλοι", helpBody: "Προσθέστε μια εξουσιοδοτημένη πηγή M3U ή Xtream και περιηγηθείτε σε Ζωντανή TV, Ταινίες και Σειρές. Η ενεργοποίηση Premium χρησιμοποιεί το DRIFT Device ID. Το DRIFT δεν πουλά κανάλια ή λίστες." }
        es: { help: "Ayuda", test: "Probar conexión", export: "Exportar fuentes", import: "Importar fuentes", guide: "Guía de TV", subtitle: "Cargar subtítulos", live: "TV en directo", movies: "Películas", series: "Series", favourites: "Favoritos", recent: "Recientes", continue: "Continuar viendo", profiles: "Perfiles", premium: "Premium / Dispositivo", connectM3u: "Conectar M3U", connectXtream: "Conectar Xtream", nextSource: "Siguiente fuente", forgetSource: "Olvidar fuente", addFavourite: "Añadir favorito", kidsOn: "Modo infantil: Sí", kidsOff: "Modo infantil: No", autoOn: "Actualización automática: Sí", autoOff: "Actualización automática: No", previous: "Anterior", next: "Siguiente", restart: "Reiniciar", audio: "Audio", subtitles: "Subtítulos", helpBody: "Añada una fuente M3U o Xtream autorizada y explore TV en directo, películas y series. La activación Premium usa el ID de dispositivo DRIFT. DRIFT no vende canales ni listas." }
        fr: { help: "Aide", test: "Tester la connexion", export: "Exporter les sources", import: "Importer les sources", guide: "Guide TV", subtitle: "Charger les sous-titres", live: "TV en direct", movies: "Films", series: "Séries", favourites: "Favoris", recent: "Récents", continue: "Reprendre", profiles: "Profils", premium: "Premium / Appareil", connectM3u: "Connecter M3U", connectXtream: "Connecter Xtream", nextSource: "Source suivante", forgetSource: "Oublier la source", addFavourite: "Ajouter aux favoris", kidsOn: "Mode enfants : Oui", kidsOff: "Mode enfants : Non", autoOn: "Actualisation auto : Oui", autoOff: "Actualisation auto : Non", previous: "Précédent", next: "Suivant", restart: "Recommencer", audio: "Audio", subtitles: "Sous-titres", helpBody: "Ajoutez une source M3U ou Xtream autorisée, puis parcourez la TV en direct, les films et les séries. L’activation Premium utilise l’identifiant DRIFT. DRIFT ne vend pas de chaînes ni de listes." }
        de: { help: "Hilfe", test: "Verbindung testen", export: "Quellen exportieren", import: "Quellen importieren", guide: "TV-Guide", subtitle: "Untertitel laden", live: "Live-TV", movies: "Filme", series: "Serien", favourites: "Favoriten", recent: "Zuletzt gesehen", continue: "Weiterschauen", profiles: "Profile", premium: "Premium / Gerät", connectM3u: "M3U verbinden", connectXtream: "Xtream verbinden", nextSource: "Nächste Quelle", forgetSource: "Quelle vergessen", addFavourite: "Favorit hinzufügen", kidsOn: "Kindermodus: Ein", kidsOff: "Kindermodus: Aus", autoOn: "Auto-Aktualisierung: Ein", autoOff: "Auto-Aktualisierung: Aus", previous: "Zurück", next: "Als Nächstes", restart: "Neu starten", audio: "Audio", subtitles: "Untertitel", helpBody: "Fügen Sie eine autorisierte M3U- oder Xtream-Quelle hinzu und durchsuchen Sie Live-TV, Filme und Serien. Die Premium-Aktivierung verwendet die DRIFT-Geräte-ID. DRIFT verkauft keine Sender oder Listen." }
    }
    language = m.uiLanguage
    if language = invalid or language = "" then language = "en"
    pack = packs[language]
    if pack = invalid then pack = packs.en
    if pack.DoesExist(key) then return pack[key]
    return packs.en[key]
end function

sub applyUiLanguage()
    m.helpButton.text = rokuUiText("help")
    m.languageButton.text = "Language: " + m.uiLanguage
    m.testConnectionButton.text = rokuUiText("test")
    m.exportSourcesButton.text = rokuUiText("export")
    m.importSourcesButton.text = rokuUiText("import")
    m.guideButton.text = rokuUiText("guide")
    m.loadSubtitleButton.text = rokuUiText("subtitle")
    m.liveCatalogueButton.text = rokuUiText("live")
    m.moviesCatalogueButton.text = rokuUiText("movies")
    m.seriesCatalogueButton.text = rokuUiText("series")
    m.connectButton.text = rokuUiText("connectM3u")
    m.connectXtreamButton.text = rokuUiText("connectXtream")
    m.nextSavedSourceButton.text = rokuUiText("nextSource")
    m.clearSavedSourceButton.text = rokuUiText("forgetSource")
    m.favoritesButton.text = rokuUiText("favourites")
    m.recentlyWatchedButton.text = rokuUiText("recent")
    m.continueWatchingButton.text = rokuUiText("continue")
    m.profilesButton.text = rokuUiText("profiles")
    m.premiumButton.text = rokuUiText("premium")
    m.previousChannelButton.text = rokuUiText("previous")
    m.nextChannelButton.text = rokuUiText("next")
    m.restartPlaybackButton.text = rokuUiText("restart")
    m.audioTrackButton.text = rokuUiText("audio")
    m.subtitleTrackButton.text = rokuUiText("subtitles")
    updateAutoRefreshButton()
    updateKidsModeButton()
end sub

sub updateAutoRefreshButton()
    if m.autoRefreshEnabled
        m.autoRefreshButton.text = rokuUiText("autoOn")
    else
        m.autoRefreshButton.text = rokuUiText("autoOff")
    end if
end sub

sub onHelp()
    m.status.text = rokuUiText("helpBody")
end sub

sub onCycleLanguage()
    if m.uiLanguage = "en"
        m.uiLanguage = "el"
    else if m.uiLanguage = "el"
        m.uiLanguage = "es"
    else if m.uiLanguage = "es"
        m.uiLanguage = "fr"
    else if m.uiLanguage = "fr"
        m.uiLanguage = "de"
    else
        m.uiLanguage = "en"
    end if
    rokuSaveUiLanguage(m.uiLanguage)
    applyUiLanguage()
end sub

sub onTestConnection()
    playlistUrl = trimWhitespace(m.urlField.text)
    server = trimWhitespace(m.xtreamServer.text)
    if isHttpUrl(playlistUrl)
        transfer = CreateObject("roUrlTransfer")
        transfer.SetUrl(playlistUrl)
        transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
        body = transfer.GetToString()
        code = transfer.GetResponseCode()
        if body = invalid or body = "" or code < 200 or code >= 300
            m.status.text = "Connection test failed. Check the playlist URL and network."
        else if Instr(1, body, "#EXTM3U") = 0 and Instr(1, LCase(body), "#extinf") = 0
            m.status.text = "This address did not return a usable playlist."
        else
            m.status.text = "Connection works. The playlist URL responded successfully."
        end if
        return
    end if
    if isHttpUrl(server)
        username = trimWhitespace(m.xtreamUsername.text)
        password = m.xtreamPassword.text
        if username = "" or password = ""
            m.status.text = "Enter both your Xtream username and password."
            return
        end if
        transfer = CreateObject("roUrlTransfer")
        transfer.SetUrl(server + "/player_api.php?username=" + transfer.Escape(username) + "&password=" + transfer.Escape(password) + "&action=get_live_streams")
        transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
        body = transfer.GetToString()
        code = transfer.GetResponseCode()
        if body = invalid or code < 200 or code >= 300
            m.status.text = "Xtream connection test failed. Check the server, username and password."
        else
            m.status.text = "Connection works. The Xtream server responded successfully."
        end if
        return
    end if
    m.status.text = "Enter a playlist URL or Xtream server before testing the connection."
end sub

sub onExportSources()
    exported = []
    for each source in m.savedSources
        record = { name: "Saved source", type: "m3u" }
        if source.DoesExist("sourceType") and source.sourceType = "Xtream"
            record = {
                name: "Xtream source"
                type: "xtream"
                host: source.server
                username: source.username
            }
        else
            record.playlistUrl = source.playlistUrl
        end if
        if source.DoesExist("xmltvUrl") then record.xmltvUrl = source.xmltvUrl
        exported.Push(record)
    end for
    m.backupField.text = FormatJson({ format: "drift-source-backup", version: 1, sources: exported })
    m.status.text = "Source backup ready. Passwords are not included."
end sub

sub onImportSources()
    parsed = ParseJson(m.backupField.text)
    if parsed = invalid or type(parsed) <> "roAssociativeArray" or parsed.format <> "drift-source-backup"
        m.status.text = "This file is not a valid DRIFT source backup."
        return
    end if
    if parsed.sources = invalid or type(parsed.sources) <> "roArray" or parsed.sources.Count() = 0
        m.status.text = "This file is not a valid DRIFT source backup."
        return
    end if
    importedCount = 0
    for each item in parsed.sources
        if item <> invalid and m.savedSources.Count() < 8
            payload = invalid
            if item.type = "m3u" and item.playlistUrl <> invalid and item.playlistUrl <> ""
                payload = { sourceType: "M3U", playlistUrl: item.playlistUrl, server: "", username: "", password: "", xmltvUrl: "" }
            else if item.type = "xtream" and item.host <> invalid and item.username <> invalid
                payload = { sourceType: "Xtream", playlistUrl: "", server: item.host, username: item.username, password: "", xmltvUrl: "" }
            end if
            if payload <> invalid
                if item.xmltvUrl <> invalid then payload.xmltvUrl = item.xmltvUrl
                identity = sourceIdentity(payload)
                exists = false
                for each existing in m.savedSources
                    if sourceIdentity(existing) = identity then exists = true
                end for
                if not exists
                    m.savedSources.Push(payload)
                    importedCount = importedCount + 1
                end if
            end if
        end if
    end for
    persistEncryptedSources(m.savedSources)
    m.status.text = "Imported " + StrI(importedCount) + " sources. Enter Xtream passwords before connecting."
end sub

sub onShowGuide()
    if m.selectedEpgChannelId = "" or m.epgGuide = invalid or not m.epgGuide.DoesExist(m.selectedEpgChannelId)
        m.status.text = "Select a live channel with TV guide data first."
        return
    end if
    upcoming = m.epgGuide[m.selectedEpgChannelId].upcoming
    if upcoming = invalid or upcoming.Count() = 0
        m.status.text = "No upcoming programmes were found for this channel."
        return
    end if
    lines = []
    for each programme in upcoming
        line = programme.title
        if programme.description <> invalid and programme.description <> ""
            line = line + " — " + programme.description
        end if
        lines.Push(line)
    end for
    m.status.text = "TV guide: " + lines.Join(" | ")
end sub

sub onToggleAutoRefresh()
    m.autoRefreshEnabled = not m.autoRefreshEnabled
    rokuSaveAutoRefresh(m.autoRefreshEnabled)
    updateAutoRefreshButton()
    if m.autoRefreshEnabled
        m.autoRefreshTimer.control = "start"
        m.status.text = "Automatic catalogue refresh is on."
    else
        m.autoRefreshTimer.control = "stop"
        m.status.text = "Automatic catalogue refresh is off."
    end if
end sub

sub onAutoRefresh()
    if not m.autoRefreshEnabled then return
    if trimWhitespace(m.urlField.text) <> ""
        onConnect()
    else if trimWhitespace(m.xtreamServer.text) <> ""
        onXtreamConnect()
    end if
end sub

function parseSubtitleTimestamp(raw as String) as Dynamic
    cleaned = rokuTrimWhitespace(raw.Replace(",", "."))
    space = Instr(1, cleaned, " ")
    if space > 0 then cleaned = Left(cleaned, space - 1)
    parts = cleaned.Tokenize(":")
    if parts.Count() <> 2 and parts.Count() <> 3 then return invalid
    seconds = Val(parts[parts.Count() - 1])
    minutes = Val(parts[parts.Count() - 2])
    hours = 0
    if parts.Count() = 3 then hours = Val(parts[0])
    return hours * 3600 + minutes * 60 + seconds
end function

function parseSubtitleCues(raw as String) as Object
    cues = []
    normalized = raw.Replace(Chr(13), "")
    blocks = normalized.Tokenize(Chr(10) + Chr(10))
    if blocks.Count() <= 1
        blocks = []
        current = ""
        lines = normalized.Tokenize(Chr(10))
        for each line in lines
            if rokuTrimWhitespace(line) = ""
                if current <> "" then blocks.Push(current)
                current = ""
            else
                if current <> "" then current = current + Chr(10)
                current = current + line
            end if
        end for
        if current <> "" then blocks.Push(current)
    end if
    for each block in blocks
        lines = block.Tokenize(Chr(10))
        timeLine = ""
        textLines = []
        for each line in lines
            trimmed = rokuTrimWhitespace(line)
            if Instr(1, trimmed, "-->") > 0
                timeLine = trimmed
            else if trimmed <> "" and trimmed <> "WEBVTT" and trimmed <> StrI(Val(trimmed)).Trim()
                textLines.Push(trimmed)
            end if
        end for
        if timeLine <> ""
            arrow = Instr(1, timeLine, "-->")
            startValue = parseSubtitleTimestamp(Left(timeLine, arrow - 1))
            endValue = parseSubtitleTimestamp(Mid(timeLine, arrow + 3))
            if startValue <> invalid and endValue <> invalid and endValue > startValue and textLines.Count() > 0
                cues.Push({ start: startValue, stop: endValue, text: textLines.Join(" ") })
            end if
        end if
    end for
    return cues
end function

sub onLoadExternalSubtitle()
    url = trimWhitespace(m.subtitleUrl.text)
    if not isHttpUrl(url)
        m.status.text = "Enter an HTTP or HTTPS subtitle URL first."
        return
    end if
    transfer = CreateObject("roUrlTransfer")
    transfer.SetUrl(url)
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    body = transfer.GetToString()
    code = transfer.GetResponseCode()
    if body = invalid or body = "" or code < 200 or code >= 300
        m.status.text = "Could not load this subtitle file."
        return
    end if
    m.subtitleCues = parseSubtitleCues(body)
    if m.subtitleCues.Count() = 0
        m.status.text = "Could not load this subtitle file."
        return
    end if
    m.subtitleCueTimer.control = "start"
    m.externalSubtitleLabel.visible = true
    m.status.text = "External subtitle file loaded."
end sub

sub onSubtitleCueTick()
    if m.subtitleCues = invalid or m.subtitleCues.Count() = 0 then return
    position = m.video.position
    text = ""
    for each cue in m.subtitleCues
        if position >= cue.start and position < cue.stop
            text = cue.text
            exit for
        end if
    end for
    m.externalSubtitleLabel.text = text
    m.externalSubtitleLabel.visible = text <> ""
end sub

function getDriftSupabaseConfig() as Object
    ' Replace these placeholders for the signed Roku build.
    ' The anon key is public client configuration. Never include a service-role key.
    return {
        url: "https://YOUR_PROJECT_REF.supabase.co"
        anonKey: "YOUR_SUPABASE_ANON_KEY"
    }
end function
