sub init()
    m.urlField = m.top.findNode("playlistUrl")
    m.connectButton = m.top.findNode("connectButton")
    m.status = m.top.findNode("status")
    m.channelList = m.top.findNode("channelList")
    m.video = m.top.findNode("video")

    m.connectButton.observeField("buttonSelected", "onConnect")
    m.channelList.observeField("itemSelected", "onChannelSelected")
    m.video.observeField("state", "onVideoStateChanged")

    m.top.setFocus(true)
    m.urlField.setFocus(true)
end sub

sub onConnect()
    url = trimWhitespace(m.urlField.text)
    if not isHttpUrl(url)
        m.status.text = "Enter a valid HTTP or HTTPS playlist URL."
        return
    end if

    m.status.text = "Loading playlist…"
    m.channelList.content = CreateObject("roSGNode", "ContentNode")

    m.playlistTask = CreateObject("roSGNode", "PlaylistTask")
    m.playlistTask.url = url
    m.playlistTask.observeField("channels", "onPlaylistLoaded")
    m.playlistTask.observeField("error", "onPlaylistError")
    m.playlistTask.control = "RUN"
end sub

sub onPlaylistLoaded()
    channels = m.playlistTask.channels
    if channels = invalid or channels.Count() = 0
        m.status.text = "No playlist entries were found."
        return
    end if

    content = CreateObject("roSGNode", "ContentNode")
    for each channel in channels
        item = content.CreateChild("ContentNode")
        item.title = channel.name
        item.description = channel.groupTitle
        item.url = channel.url
        item.hdPosterUrl = channel.logoUrl
    end for

    m.channelList.content = content
    m.channelList.SetFocus(true)
    m.status.text = StrI(channels.Count()) + " playlist entries loaded. Select a playable channel."
end sub

sub onPlaylistError()
    message = m.playlistTask.error
    if message = invalid or message = ""
        message = "Could not load this playlist."
    end if
    m.status.text = message
end sub

sub onChannelSelected()
    index = m.channelList.itemSelected
    if index < 0 then return

    item = m.channelList.content.GetChild(index)
    if item = invalid or item.url = invalid then return

    streamUrl = item.url
    lowerUrl = LCase(streamUrl)
    streamFormat = ""

    if Instr(1, lowerUrl, ".m3u8") > 0
        streamFormat = "hls"
    else if Instr(1, lowerUrl, ".mp4") > 0
        streamFormat = "mp4"
    else if Instr(1, lowerUrl, ".mpd") > 0
        streamFormat = "dash"
    else
        m.status.text = "This initial Roku player supports HLS, MP4 and DASH URLs. This stream needs a platform-specific format adapter."
        return
    end if

    videoContent = CreateObject("roSGNode", "ContentNode")
    videoContent.url = streamUrl
    videoContent.title = item.title
    videoContent.streamFormat = streamFormat

    m.video.content = videoContent
    m.video.visible = true
    m.video.control = "play"
    m.video.SetFocus(true)
end sub

sub onVideoStateChanged()
    if m.video.state = "error"
        m.status.text = "Roku could not play this stream. Check the URL, codec and device support."
    else if m.video.state = "finished"
        m.video.visible = false
        m.channelList.SetFocus(true)
    end if
end sub

function onKeyEvent(key as String, press as Boolean) as Boolean
    if press and key = "back" and m.video.visible
        m.video.control = "stop"
        m.video.visible = false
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
