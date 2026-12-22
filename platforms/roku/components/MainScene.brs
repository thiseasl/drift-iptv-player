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
    m.radiosCatalogueButton = m.top.findNode("radiosCatalogueButton")
    m.homePanel = m.top.findNode("homePanel")
    m.emptyPanel = m.top.findNode("emptyPanel")
    m.choosePlaylistPanel = m.top.findNode("choosePlaylistPanel")
    m.choosePlaylistButton = m.top.findNode("choosePlaylistButton")
    m.chooseRefreshButton = m.top.findNode("chooseRefreshButton")
    m.chooseLanguageButton = m.top.findNode("chooseLanguageButton")
    m.chooseInfoButton = m.top.findNode("chooseInfoButton")
    m.chooseUploadButton = m.top.findNode("chooseUploadButton")
    m.chooseDeviceLabel = m.top.findNode("chooseDeviceLabel")
    m.categoryList = m.top.findNode("categoryList")
    m.previewTitle = m.top.findNode("previewTitle")
    m.previewGroup = m.top.findNode("previewGroup")
    m.emptyDeviceLabel = m.top.findNode("emptyDeviceLabel")
    m.emptyUploadButton = m.top.findNode("emptyUploadButton")
    m.emptyRefreshButton = m.top.findNode("emptyRefreshButton")
    m.emptyLanguageButton = m.top.findNode("emptyLanguageButton")
    m.emptyPremiumButton = m.top.findNode("emptyPremiumButton")
    m.homeListLabel = m.top.findNode("homeListLabel")
    m.homeDeviceLabel = m.top.findNode("homeDeviceLabel")
    m.homeLanguageButton = m.top.findNode("homeLanguageButton")
    m.homeInfoButton = m.top.findNode("homeInfoButton")
    m.homeLiveButton = m.top.findNode("homeLiveButton")
    m.homeMoviesButton = m.top.findNode("homeMoviesButton")
    m.homeSeriesButton = m.top.findNode("homeSeriesButton")
    m.homeRadiosButton = m.top.findNode("homeRadiosButton")
    m.homeRefreshButton = m.top.findNode("homeRefreshButton")
    m.homeChangeButton = m.top.findNode("homeChangeButton")
    m.homePremiumButton = m.top.findNode("homePremiumButton")
    m.homeVisible = false
    m.pendingHome = false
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
    if m.savedSources.Count() > 0
        showChoosePlaylist()
    else
        showEmptySetup()
    end if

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
    m.radiosCatalogueButton.observeField("buttonSelected", "onRadiosCatalogue")
    m.homeLiveButton.observeField("buttonSelected", "onHomeLive")
    m.homeMoviesButton.observeField("buttonSelected", "onHomeMovies")
    m.homeSeriesButton.observeField("buttonSelected", "onHomeSeries")
    m.homeRadiosButton.observeField("buttonSelected", "onHomeRadios")
    m.homeRefreshButton.observeField("buttonSelected", "onHomeRefresh")
    m.homeChangeButton.observeField("buttonSelected", "onHomeChange")
    m.homePremiumButton.observeField("buttonSelected", "onPremiumOpen")
    m.emptyUploadButton.observeField("buttonSelected", "onEmptyUpload")
    m.emptyRefreshButton.observeField("buttonSelected", "onHomeRefresh")
    m.emptyLanguageButton.observeField("buttonSelected", "onCycleLanguage")
    m.emptyPremiumButton.observeField("buttonSelected", "onPremiumOpen")
    if m.choosePlaylistButton <> invalid then m.choosePlaylistButton.observeField("buttonSelected", "onChoosePlaylist")
    if m.chooseRefreshButton <> invalid then m.chooseRefreshButton.observeField("buttonSelected", "onHomeRefresh")
    if m.chooseLanguageButton <> invalid then m.chooseLanguageButton.observeField("buttonSelected", "onCycleLanguage")
    if m.chooseInfoButton <> invalid then m.chooseInfoButton.observeField("buttonSelected", "onPremiumOpen")
    if m.chooseUploadButton <> invalid then m.chooseUploadButton.observeField("buttonSelected", "onEmptyUpload")
    if m.categoryList <> invalid then m.categoryList.observeField("itemSelected", "onCategorySelected")
    m.channelList.observeField("itemFocused", "onChannelFocused")
    m.homeLanguageButton.observeField("buttonSelected", "onCycleLanguage")
    m.homeInfoButton.observeField("buttonSelected", "onPremiumOpen")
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
    m.status.text = rokuUiText("sourceRestored")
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
        m.status.text = rokuUiText("encryptUnsupported")
        return
    end if

    encrypted = crypto.Encrypt(bytes, "device")
    if encrypted = invalid
        m.status.text = rokuUiText("encryptFailed")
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
        m.status.text = rokuUiText("noSavedSources")
        return
    end if
    m.savedSourceIndex = m.savedSourceIndex + 1
    if m.savedSourceIndex >= m.savedSources.Count() then m.savedSourceIndex = 0
    applySavedSource(m.savedSources[m.savedSourceIndex])
    m.status.text = rokuUiText("sourceRestored")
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
        m.status.text = rokuUiText("sourceRemovedNext")
    else
        m.status.text = rokuUiText("sourceCleared")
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
    m.audioTrackButton.text = rokuUiText("audioTracksCount") + StrI(audioCount)
    m.subtitleTrackButton.text = rokuUiText("subtitlesCount") + StrI(subtitleCount)
end sub

sub applyAspectRatio()
    if m.aspectRatioMode = "fill"
        m.video.translation = [-160, -90]
        m.video.width = 2240
        m.video.height = 1260
        m.aspectRatioButton.text = rokuUiText("fill")
    else if m.aspectRatioMode = "stretch"
        m.video.translation = [0, 0]
        m.video.width = 1920
        m.video.height = 1080
        m.aspectRatioButton.text = rokuUiText("stretch")
    else
        m.video.translation = [0, 0]
        m.video.width = 1920
        m.video.height = 1080
        m.aspectRatioButton.text = rokuUiText("fit")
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
        m.status.text = rokuUiText("noAudioTracks")
        return
    end if
    m.audioTrackIndex = m.audioTrackIndex + 1
    if m.audioTrackIndex >= tracks.Count() then m.audioTrackIndex = 0
    track = tracks[m.audioTrackIndex]
    if track <> invalid and track.DoesExist("Track")
        m.video.audioTrack = track.Track
        m.status.text = rokuUiText("audio") + " " + StrI(m.audioTrackIndex + 1) + "/" + StrI(tracks.Count())
    end if
end sub

sub onCycleSubtitleTrack()
    tracks = m.video.availableSubtitleTracks
    if tracks = invalid or tracks.Count() = 0
        m.video.globalCaptionMode = "Off"
        m.status.text = rokuUiText("noSubtitleTracks")
        return
    end if
    m.subtitleTrackIndex = m.subtitleTrackIndex + 1
    if m.subtitleTrackIndex >= tracks.Count()
        m.subtitleTrackIndex = -1
        m.video.subtitleTrack = ""
        m.video.globalCaptionMode = "Off"
        m.status.text = rokuUiText("subtitlesOff")
        return
    end if
    track = tracks[m.subtitleTrackIndex]
    if track <> invalid and track.DoesExist("TrackName")
        m.video.globalCaptionMode = "On"
        m.video.subtitleTrack = track.TrackName
        m.status.text = rokuUiText("subtitles") + " " + StrI(m.subtitleTrackIndex + 1) + "/" + StrI(tracks.Count())
    end if
end sub

sub onConnect()
    url = trimWhitespace(m.urlField.text)
    if not isHttpUrl(url)
        m.status.text = rokuUiText("invalidPlaylist")
        return
    end if

    m.status.text = rokuUiText("loadingPlaylist")
    m.pendingHome = true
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
    m.playlistTask.uiLanguage = m.uiLanguage
    m.playlistTask.observeField("channels", "onPlaylistLoaded")
    m.playlistTask.observeField("error", "onPlaylistError")
    m.playlistTask.control = "RUN"
end sub

sub onXtreamConnect()
    server = trimWhitespace(m.xtreamServer.text)
    username = trimWhitespace(m.xtreamUsername.text)
    password = m.xtreamPassword.text

    if not isHttpUrl(server)
        m.status.text = rokuUiText("invalidXtream")
        return
    end if
    if username = "" or password = ""
        m.status.text = rokuUiText("needXtreamCreds")
        return
    end if

    m.status.text = rokuUiText("connectingXtream")
    m.pendingHome = true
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
    m.xtreamTask.uiLanguage = m.uiLanguage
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
    showChannels(m.playlistTask.channels, rokuUiText("m3uPlaylist"))
    loadEpgGuide()
    if m.pendingHome then showHomeDashboard()
end sub

sub onXtreamLoaded()
    mode = m.xtreamTask.mode
    if mode = "episodes"
        showChannels(m.xtreamTask.channels, rokuUiText("seriesEpisodes"))
        m.status.text = rokuUiText("series") + ": " + m.seriesTitle
        return
    end if

    m.showingEpisodes = false
    m.seriesParentContent = invalid
    persistActiveSource("Xtream", "", m.xtreamServer.text, m.xtreamUsername.text, m.xtreamPassword.text, m.xmltvUrl.text)
    showXtreamModeButtons()
    if mode = "movie"
        showChannels(m.xtreamTask.channels, rokuUiText("xtreamMovies"))
    else if mode = "series"
        showChannels(m.xtreamTask.channels, rokuUiText("xtreamSeries"))
    else
        showChannels(m.xtreamTask.channels, rokuUiText("xtreamLive"))
        loadEpgGuide()
        if m.pendingHome then showHomeDashboard()
    end if
end sub

sub showEmptySetup()
    if m.emptyPanel <> invalid then m.emptyPanel.visible = true
    if m.choosePlaylistPanel <> invalid then m.choosePlaylistPanel.visible = false
    m.homePanel.visible = false
    setHomeSetupVisible(false)
    if m.categoryList <> invalid then m.categoryList.visible = false
    if m.emptyUploadButton <> invalid then m.emptyUploadButton.SetFocus(true)
end sub

sub showChoosePlaylist()
    if m.emptyPanel <> invalid then m.emptyPanel.visible = false
    if m.choosePlaylistPanel <> invalid then m.choosePlaylistPanel.visible = true
    m.homePanel.visible = false
    setHomeSetupVisible(false)
    if m.savedSources.Count() > 0 and m.choosePlaylistButton <> invalid
        source = m.savedSources[0]
        label = "Playlist"
        if source.DoesExist("name") and source.name <> invalid and source.name <> "" then label = source.name
        m.choosePlaylistButton.text = label
        m.choosePlaylistButton.SetFocus(true)
    end if
end sub

sub onChoosePlaylist()
    if m.choosePlaylistPanel <> invalid then m.choosePlaylistPanel.visible = false
    if m.savedSources.Count() = 0 then return
    applySavedSource(m.savedSources[m.savedSourceIndex])
    if m.urlField.text <> ""
        onConnect()
    else
        onXtreamConnect()
    end if
end sub

sub onCategorySelected()
    if m.categoryList = invalid or m.categoryList.content = invalid then return
    item = m.categoryList.content.GetChild(m.categoryList.itemSelected)
    if item = invalid then return
    if item.title = "All"
        m.categoryFilter.text = ""
    else
        m.categoryFilter.text = item.title
    end if
    renderCatalogue()
end sub

sub onChannelFocused()
    if m.channelList.content = invalid then return
    item = m.channelList.content.GetChild(m.channelList.itemFocused)
    if item = invalid then return
    if m.previewTitle <> invalid then m.previewTitle.text = item.title
    if m.previewGroup <> invalid then m.previewGroup.text = item.description
end sub

sub onEmptyUpload()
    if m.emptyPanel <> invalid then m.emptyPanel.visible = false
    setHomeSetupVisible(true)
    m.urlField.SetFocus(true)
end sub

sub showHomeDashboard()
    m.pendingHome = false
    m.homeVisible = true
    if m.emptyPanel <> invalid then m.emptyPanel.visible = false
    if m.choosePlaylistPanel <> invalid then m.choosePlaylistPanel.visible = false
    m.homePanel.visible = true
    sourceName = m.catalogueSourceName
    if sourceName = invalid or sourceName = "" then sourceName = "DRIFT"
    m.homeListLabel.text = "Current playlist: " + sourceName
    m.channelList.visible = false
    if m.categoryList <> invalid then m.categoryList.visible = false
    if m.previewTitle <> invalid then m.previewTitle.visible = false
    if m.previewGroup <> invalid then m.previewGroup.visible = false
    setHomeSetupVisible(false)
    m.homeLiveButton.SetFocus(true)
end sub

sub hideHomeDashboard()
    m.homeVisible = false
    m.homePanel.visible = false
    m.channelList.visible = true
    m.searchField.visible = true
    m.categoryFilter.visible = true
end sub

sub setHomeSetupVisible(visible as Boolean)
    m.urlField.visible = visible
    m.connectButton.visible = visible
    m.xtreamServer.visible = visible
    m.xtreamUsername.visible = visible
    m.xtreamPassword.visible = visible
    m.connectXtreamButton.visible = visible
    m.xmltvUrl.visible = visible
    m.nextSavedSourceButton.visible = visible
    m.clearSavedSourceButton.visible = visible
    m.helpButton.visible = visible
    m.languageButton.visible = visible
    m.testConnectionButton.visible = visible
    m.exportSourcesButton.visible = visible
    m.importSourcesButton.visible = visible
    m.guideButton.visible = visible
    m.autoRefreshButton.visible = visible
    m.loadSubtitleButton.visible = visible
    m.backupField.visible = visible
    m.subtitleUrl.visible = visible
    m.searchField.visible = visible
    m.categoryFilter.visible = visible
    if visible
        hideXtreamModeButtons()
    else
        m.liveCatalogueButton.visible = false
        m.moviesCatalogueButton.visible = false
        m.seriesCatalogueButton.visible = false
        m.radiosCatalogueButton.visible = false
    end if
end sub

sub onHomeLive()
    hideHomeDashboard()
    if m.xtreamServer.text <> invalid and m.xtreamServer.text <> ""
        onLiveCatalogue()
    else
        m.channelList.SetFocus(true)
    end if
end sub

sub onHomeMovies()
    hideHomeDashboard()
    if m.xtreamServer.text <> invalid and m.xtreamServer.text <> ""
        onMoviesCatalogue()
    else
        m.channelList.SetFocus(true)
    end if
end sub

sub onHomeSeries()
    hideHomeDashboard()
    if m.xtreamServer.text <> invalid and m.xtreamServer.text <> ""
        onSeriesCatalogue()
    else
        m.channelList.SetFocus(true)
    end if
end sub

sub onHomeRadios()
    hideHomeDashboard()
    onRadiosCatalogue()
end sub

sub onHomeRefresh()
    hideHomeDashboard()
    m.pendingHome = true
    if m.xtreamServer.text <> invalid and m.xtreamServer.text <> ""
        onXtreamConnect()
    else
        onConnect()
    end if
end sub

sub onHomeChange()
    hideHomeDashboard()
    m.homePanel.visible = false
    if m.emptyPanel <> invalid then m.emptyPanel.visible = false
    setHomeSetupVisible(true)
    m.urlField.SetFocus(true)
end sub

sub onLiveCatalogue()
    hideHomeDashboard()
    loadXtreamMode("live", "")
end sub

sub onMoviesCatalogue()
    hideHomeDashboard()
    loadXtreamMode("movie", "")
end sub

sub onSeriesCatalogue()
    hideHomeDashboard()
    loadXtreamMode("series", "")
end sub

sub onRadiosCatalogue()
    hideHomeDashboard()
    source = m.allChannels
    if source = invalid then source = []
    radios = []
    for each channel in source
        groupTitle = ""
        if channel.DoesExist("groupTitle") and channel.groupTitle <> invalid then groupTitle = channel.groupTitle
        haystack = LCase(channel.name + " " + groupTitle)
        if Instr(1, haystack, "radio") > 0 or Instr(1, haystack, "radyo") > 0
            radios.Push(channel)
        end if
    end for
    showChannels(radios, "Radios")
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
    m.status.text = rokuUiText("connectingXtream")
    m.xtreamTask = CreateObject("roSGNode", "XtreamTask")
    m.xtreamTask.uiLanguage = m.uiLanguage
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
    m.radiosCatalogueButton.visible = true
end sub

sub hideXtreamModeButtons()
    m.liveCatalogueButton.visible = false
    m.moviesCatalogueButton.visible = false
    m.seriesCatalogueButton.visible = false
    m.radiosCatalogueButton.visible = false
end sub

sub showChannels(channels as Dynamic, sourceName as String)
    if channels = invalid or channels.Count() = 0
        m.status.text = rokuUiText("noPlayable")
        return
    end if
    m.allChannels = channels
    m.catalogueSourceName = sourceName
    m.radiosCatalogueButton.visible = true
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
    if m.categoryList <> invalid
        categoryContent = CreateObject("roSGNode", "ContentNode")
        allItem = categoryContent.CreateChild("ContentNode")
        allItem.title = "All"
        seen = {}
        for each channel in m.allChannels
            groupTitle = ""
            if channel.DoesExist("groupTitle") and channel.groupTitle <> invalid then groupTitle = channel.groupTitle
            if groupTitle <> "" and not seen.DoesExist(groupTitle)
                seen[groupTitle] = true
                categoryItem = categoryContent.CreateChild("ContentNode")
                categoryItem.title = groupTitle
            end if
        end for
        m.categoryList.content = categoryContent
        m.categoryList.visible = true
    end if
    if m.previewTitle <> invalid then m.previewTitle.visible = true
    if m.previewGroup <> invalid then m.previewGroup.visible = true
    m.favoritesButton.visible = not m.showingEpisodes and not m.showingRecent and not m.showingContinue
    m.recentlyWatchedButton.visible = not m.showingEpisodes and not m.showingFavorites and not m.showingContinue
    m.continueWatchingButton.visible = not m.showingEpisodes and not m.showingFavorites and not m.showingRecent
    if m.showingFavorites
        m.favoritesButton.text = rokuUiText("allChannels")
    else
        m.favoritesButton.text = rokuUiText("favourites")
    end if
    if m.showingRecent
        m.recentlyWatchedButton.text = rokuUiText("allChannels")
    else
        m.recentlyWatchedButton.text = rokuUiText("recent")
    end if
    if m.showingContinue
        m.continueWatchingButton.text = rokuUiText("allVideos")
    else
        m.continueWatchingButton.text = rokuUiText("continue")
    end if
    updateFavoriteButton()
    if filteredCount = 0
        m.status.text = rokuUiText("noPlayable")
    else
        m.status.text = StrI(filteredCount) + " " + rokuUiText("ofWord") + " " + StrI(m.allChannels.Count()) + " " + m.catalogueSourceName + " " + rokuUiText("entriesSelect")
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
        m.status.text = rokuUiText("noFavourites")
        return
    end if
    showChannels(favorites, rokuUiText("favourites"))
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
        m.status.text = rokuUiText("noRecent")
        return
    end if
    showChannels(recent, rokuUiText("recentlyWatchedTitle"))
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
        m.status.text = rokuUiText("noContinue")
        return
    end if
    showChannels(resumable, rokuUiText("continue"))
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
        m.status.text = rokuUiText("selectFirst")
        return
    end if
    if m.favorites.DoesExist(m.selectedChannelId)
        m.favorites.Delete(m.selectedChannelId)
        m.status.text = rokuUiText("removedFavourite")
    else
        m.favorites[m.selectedChannelId] = true
        m.status.text = rokuUiText("addedFavourite")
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
        m.toggleFavoriteButton.text = rokuUiText("removeFavourite")
    else
        m.toggleFavoriteButton.text = rokuUiText("addFavourite")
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
        message = rokuUiText("playlistLoadFailed")
    end if
    m.status.text = message
end sub

sub onXtreamError()
    message = m.xtreamTask.error
    if message = invalid or message = ""
        message = rokuUiText("xtreamConnectFailed")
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
        m.status.text = rokuUiText("kidsHidden")
        return
    end if

    if contentType = "TV" then loadEpgForItem(item)
    streamUrl = item.url
    streamFormat = rokuStreamFormat(streamUrl)
    if streamFormat = ""
        m.status.text = rokuUiText("unsupportedFormat")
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
    m.epgNow.text = rokuUiText("loadingGuide")
    m.epgNext.text = ""
    m.epgTask = CreateObject("roSGNode", "EpgTask")
    m.epgTask.uiLanguage = m.uiLanguage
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
        m.epgNow.text = rokuUiText("guideLoaded")
        m.epgNext.text = ""
    end if
end sub

sub displayEpgForChannel(channelId as String)
    if m.epgGuide = invalid or not m.epgGuide.DoesExist(channelId)
        m.epgNow.text = rokuUiText("noProgrammeInfo")
        m.epgNext.text = ""
        return
    end if
    entry = m.epgGuide[channelId]
    if entry.currentTitle = ""
        m.epgNow.text = rokuUiText("noCurrentProgramme")
    else
        m.epgNow.text = rokuUiText("nowPrefix") + entry.currentTitle
        if entry.currentDescription <> invalid and entry.currentDescription <> ""
            m.epgNow.text = m.epgNow.text + " — " + entry.currentDescription
        end if
    end if
    if entry.nextTitle = ""
        m.epgNext.text = rokuUiText("noNextProgramme")
    else
        m.epgNext.text = rokuUiText("nextPrefix") + entry.nextTitle
        if entry.nextDescription <> invalid and entry.nextDescription <> ""
            m.epgNext.text = m.epgNext.text + " — " + entry.nextDescription
        end if
    end if
end sub

sub onEpgError()
    message = m.epgTask.error
    if message <> invalid and message <> ""
        m.epgNow.text = rokuUiText("guideUnavailable") + message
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
            m.status.text = rokuUiText("playbackFailed") + " (" + StrI(m.playbackRetryCount) + "/2)"
            m.playbackRetryTimer.duration = delaySeconds
            m.playbackRetryTimer.control = "start"
        else
            m.pendingRecentId = ""
            m.status.text = rokuUiText("playbackFailed")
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
        m.status.text = rokuUiText("noPlaybackSpeed")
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
        m.status.text = rokuUiText("seriesCatalogue")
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
    m.premiumDeviceId.text = rokuUiText("deviceIdRegistering")
    m.premiumStatus.text = rokuUiText("creatingRegistration")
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
        m.premiumStatus.text = rokuUiText("activationConfigUnavailable")
        return
    end if

    m.premiumTask = CreateObject("roSGNode", "LicensingTask")
    m.premiumTask.uiLanguage = m.uiLanguage
    m.premiumTask.action = action
    m.premiumTask.supabaseUrl = config.url
    m.premiumTask.anonKey = config.anonKey
    m.premiumTask.observeField("done", "onPremiumTaskDone")
    m.premiumTask.control = "RUN"
end sub

sub onPremiumTaskDone()
    if m.premiumTask = invalid or m.premiumTask.result = invalid then
        m.premiumStatus.text = rokuUiText("licensingNoResponse")
        return
    end if

    result = m.premiumTask.result
    if result.error <> invalid and result.error <> "" then
        m.premiumStatus.text = result.error
        return
    end if

    if result.deviceId <> invalid and result.deviceId <> "" then
        m.premiumDeviceId.text = rokuUiText("deviceIdPrefix") + result.deviceId
        if m.emptyDeviceLabel <> invalid then m.emptyDeviceLabel.text = "Your Device ID: " + result.deviceId
        if m.homeDeviceLabel <> invalid then m.homeDeviceLabel.text = "Your Device ID: " + result.deviceId
    end if
    if result.status <> invalid and result.status <> "" then
        m.premiumStatus.text = result.status
    end if
    if result.activationUrl <> invalid and result.activationUrl <> "" then
        m.premiumQr.text = result.activationUrl
        m.premiumQr.visible = true
        m.premiumActivationUrl.text = result.activationUrl
        m.premiumStatus.text = rokuUiText("scanQr")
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
    m.profilesStatus.text = rokuUiText("kidsPinHint")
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
    m.status.text = rokuUiText("profileSwitched")
end sub

function selectedCursorProfile() as Object
    if m.profileCursor < 0 or m.profileCursor >= m.profiles.Count() then return m.profiles[0]
    return m.profiles[m.profileCursor]
end function

sub requireKidsPin(action as String, profileId as String)
    if rokuLoadPinRecord() = invalid
        m.profilesStatus.text = rokuUiText("kidsPinRequired")
        m.pendingProfileAction = "savePin"
        return
    end if
    m.pendingProfileAction = action
    m.pendingProfileID = profileId
    m.profilesStatus.text = rokuUiText("enterKidsPin")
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
        m.profilesStatus.text = rokuUiText("profileLimit")
        return
    end if
    name = rokuValidatedProfileName(m.profileNameField.text)
    if name = ""
        m.profilesStatus.text = rokuUiText("profileNameInvalid")
        return
    end if
    profile = { id: rokuNewProfileId(), name: name, kids: false }
    m.profiles.Push(profile)
    rokuSaveProfiles(m.profiles)
    m.profileCursor = m.profiles.Count() - 1
    applyActiveProfile(profile.id)
    m.profilesStatus.text = rokuUiText("profileAdded")
end sub

sub onProfileRename()
    name = rokuValidatedProfileName(m.profileNameField.text)
    if name = ""
        m.profilesStatus.text = rokuUiText("profileNameInvalid")
        return
    end if
    profile = selectedCursorProfile()
    profile.name = name
    m.profiles[m.profileCursor] = profile
    rokuSaveProfiles(m.profiles)
    refreshProfilesSummary()
    m.profilesStatus.text = rokuUiText("profileRenamed")
end sub

sub onProfileDelete()
    profile = selectedCursorProfile()
    if profile.id = "default"
        m.profilesStatus.text = rokuUiText("defaultProfileLocked")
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
    m.profilesStatus.text = rokuUiText("profileDeleted")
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
    m.profilesStatus.text = rokuUiText("kidsEnabled")
end sub

sub onKidsPinSubmit()
    pin = trimWhitespace(m.kidsPinField.text)
    if m.pendingProfileAction = "" or m.pendingProfileAction = "savePin"
        existing = rokuLoadPinRecord()
        if existing <> invalid
            if not rokuVerifyPin(pin)
                m.profilesStatus.text = rokuUiText("needCurrentPin")
                return
            end if
            m.pendingProfileAction = "savePinConfirmed"
            m.kidsPinField.text = ""
            m.profilesStatus.text = rokuUiText("needNewPin")
            return
        end if
        if not rokuSavePinRecord(pin)
            m.profilesStatus.text = rokuUiText("pinInvalid")
            return
        end if
        m.kidsPinField.text = ""
        m.pendingProfileAction = ""
        m.profilesStatus.text = rokuUiText("pinSaved")
        return
    end if
    if m.pendingProfileAction = "savePinConfirmed"
        if not rokuSavePinRecord(pin)
            m.profilesStatus.text = rokuUiText("pinInvalid")
            return
        end if
        m.kidsPinField.text = ""
        m.pendingProfileAction = ""
        m.profilesStatus.text = rokuUiText("pinSaved")
        return
    end if
    if not rokuVerifyPin(pin)
        m.profilesStatus.text = rokuUiText("pinIncorrect")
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
        m.profilesStatus.text = rokuUiText("kidsDisabled")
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

sub applyUiLanguage()
    m.helpButton.text = rokuUiText("help")
    m.languageButton.text = rokuUiText("languagePrefix") + m.uiLanguage
    tagline = m.top.findNode("tagline")
    if tagline <> invalid then tagline.text = rokuUiText("tagline")
    if m.status <> invalid and (m.status.text = "" or m.status.text = "DRIFT is a player only. Add an M3U playlist or Xtream account you are authorised to use.") then m.status.text = rokuUiText("playerOnly")
    playlistUrl = m.top.findNode("playlistUrl")
    if playlistUrl <> invalid then playlistUrl.hintText = rokuUiText("hintPlaylist")
    xtreamServer = m.top.findNode("xtreamServer")
    if xtreamServer <> invalid then xtreamServer.hintText = rokuUiText("hintServer")
    xtreamUsername = m.top.findNode("xtreamUsername")
    if xtreamUsername <> invalid then xtreamUsername.hintText = rokuUiText("hintUsername")
    xtreamPassword = m.top.findNode("xtreamPassword")
    if xtreamPassword <> invalid then xtreamPassword.hintText = rokuUiText("hintPassword")
    xmltvUrl = m.top.findNode("xmltvUrl")
    if xmltvUrl <> invalid then xmltvUrl.hintText = rokuUiText("hintXmltv")
    backupField = m.top.findNode("backupField")
    if backupField <> invalid then backupField.hintText = rokuUiText("hintBackup")
    subtitleUrl = m.top.findNode("subtitleUrl")
    if subtitleUrl <> invalid then subtitleUrl.hintText = rokuUiText("hintSubtitle")
    searchField = m.top.findNode("catalogueSearch")
    if searchField <> invalid then searchField.hintText = rokuUiText("hintSearch")
    categoryFilter = m.top.findNode("categoryFilter")
    if categoryFilter <> invalid then categoryFilter.hintText = rokuUiText("hintCategory")
    m.testConnectionButton.text = rokuUiText("test")
    m.exportSourcesButton.text = rokuUiText("export")
    m.importSourcesButton.text = rokuUiText("import")
    m.guideButton.text = rokuUiText("guide")
    m.loadSubtitleButton.text = rokuUiText("subtitle")
    m.liveCatalogueButton.text = rokuUiText("live")
    m.moviesCatalogueButton.text = rokuUiText("movies")
    m.seriesCatalogueButton.text = rokuUiText("series")
    m.radiosCatalogueButton.text = "Radios"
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
    profilePrev = m.top.findNode("profilePrevButton")
    if profilePrev <> invalid then profilePrev.text = rokuUiText("previousProfile")
    profileNext = m.top.findNode("profileNextButton")
    if profileNext <> invalid then profileNext.text = rokuUiText("nextProfile")
    profileUse = m.top.findNode("profileUseButton")
    if profileUse <> invalid then profileUse.text = rokuUiText("useProfile")
    profileNameField = m.top.findNode("profileNameField")
    if profileNameField <> invalid then profileNameField.hintText = rokuUiText("profileNameHint")
    profileAdd = m.top.findNode("profileAddButton")
    if profileAdd <> invalid then profileAdd.text = rokuUiText("addProfile")
    profileRename = m.top.findNode("profileRenameButton")
    if profileRename <> invalid then profileRename.text = rokuUiText("rename")
    profileDelete = m.top.findNode("profileDeleteButton")
    if profileDelete <> invalid then profileDelete.text = rokuUiText("delete")
    profileKids = m.top.findNode("profileKidsButton")
    if profileKids <> invalid then profileKids.text = rokuUiText("toggleKids")
    kidsPinField = m.top.findNode("kidsPinField")
    if kidsPinField <> invalid then kidsPinField.hintText = rokuUiText("kidsPinField")
    kidsPinSave = m.top.findNode("kidsPinSaveButton")
    if kidsPinSave <> invalid then kidsPinSave.text = rokuUiText("saveUnlockPin")
    profilesClose = m.top.findNode("profilesCloseButton")
    if profilesClose <> invalid then profilesClose.text = rokuUiText("close")
    premiumTitle = m.top.findNode("premiumTitle")
    if premiumTitle <> invalid then premiumTitle.text = rokuUiText("premiumTitle")
    premiumCreate = m.top.findNode("premiumCreateQrButton")
    if premiumCreate <> invalid then premiumCreate.text = rokuUiText("showQr")
    premiumRefresh = m.top.findNode("premiumRefreshButton")
    if premiumRefresh <> invalid then premiumRefresh.text = rokuUiText("refreshLicence")
    premiumClose = m.top.findNode("premiumCloseButton")
    if premiumClose <> invalid then premiumClose.text = rokuUiText("close")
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
            m.status.text = rokuUiText("testFailed")
        else if Instr(1, body, "#EXTM3U") = 0 and Instr(1, LCase(body), "#extinf") = 0
            m.status.text = rokuUiText("testUnusable")
        else
            m.status.text = rokuUiText("testPlaylistOk")
        end if
        return
    end if
    if isHttpUrl(server)
        username = trimWhitespace(m.xtreamUsername.text)
        password = m.xtreamPassword.text
        if username = "" or password = ""
            m.status.text = rokuUiText("needXtreamCreds")
            return
        end if
        transfer = CreateObject("roUrlTransfer")
        transfer.SetUrl(server + "/player_api.php?username=" + transfer.Escape(username) + "&password=" + transfer.Escape(password) + "&action=get_live_streams")
        transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
        body = transfer.GetToString()
        code = transfer.GetResponseCode()
        if body = invalid or code < 200 or code >= 300
            m.status.text = rokuUiText("testXtreamFailed")
        else
            m.status.text = rokuUiText("testXtreamOk")
        end if
        return
    end if
    m.status.text = rokuUiText("testNeedSource")
end sub

sub onExportSources()
    exported = []
    for each source in m.savedSources
        record = { name: rokuUiText("savedSourceName"), type: "m3u" }
        if source.DoesExist("sourceType") and source.sourceType = "Xtream"
            record = {
                name: rokuUiText("xtreamSourceName")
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
    m.status.text = rokuUiText("backupReady")
end sub

sub onImportSources()
    parsed = ParseJson(m.backupField.text)
    if parsed = invalid or type(parsed) <> "roAssociativeArray" or parsed.format <> "drift-source-backup"
        m.status.text = rokuUiText("backupInvalid")
        return
    end if
    if parsed.sources = invalid or type(parsed.sources) <> "roArray" or parsed.sources.Count() = 0
        m.status.text = rokuUiText("backupInvalid")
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
    m.status.text = rokuUiText("backupReady")
end sub

sub onShowGuide()
    if m.selectedEpgChannelId = "" or m.epgGuide = invalid or not m.epgGuide.DoesExist(m.selectedEpgChannelId)
        m.status.text = rokuUiText("needGuideChannel")
        return
    end if
    upcoming = m.epgGuide[m.selectedEpgChannelId].upcoming
    if upcoming = invalid or upcoming.Count() = 0
        m.status.text = rokuUiText("noUpcoming")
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
    m.status.text = rokuUiText("guide") + ": " + lines.Join(" | ")
end sub

sub onToggleAutoRefresh()
    m.autoRefreshEnabled = not m.autoRefreshEnabled
    rokuSaveAutoRefresh(m.autoRefreshEnabled)
    updateAutoRefreshButton()
    if m.autoRefreshEnabled
        m.autoRefreshTimer.control = "start"
        m.status.text = rokuUiText("autoOnStatus")
    else
        m.autoRefreshTimer.control = "stop"
        m.status.text = rokuUiText("autoOffStatus")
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
        m.status.text = rokuUiText("needSubtitleUrl")
        return
    end if
    transfer = CreateObject("roUrlTransfer")
    transfer.SetUrl(url)
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    body = transfer.GetToString()
    code = transfer.GetResponseCode()
    if body = invalid or body = "" or code < 200 or code >= 300
        m.status.text = rokuUiText("subtitleFailed")
        return
    end if
    m.subtitleCues = parseSubtitleCues(body)
    if m.subtitleCues.Count() = 0
        m.status.text = rokuUiText("subtitleFailed")
        return
    end if
    m.subtitleCueTimer.control = "start"
    m.externalSubtitleLabel.visible = true
    m.status.text = rokuUiText("subtitleLoaded")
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

