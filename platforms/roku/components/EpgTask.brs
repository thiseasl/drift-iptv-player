function init()
    m.top.functionName = "loadEpg"
end function

sub loadEpg()
    feedUrl = trimWhitespace(m.top.url)
    channelId = trimWhitespace(m.top.channelId)
    if not isHttpUrl(feedUrl) or channelId = ""
        m.top.error = "Enter an XMLTV URL and select a channel with a TV guide ID."
        return
    end if

    transfer = CreateObject("roUrlTransfer")
    transfer.SetUrl(feedUrl)
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.InitClientCertificates()
    body = transfer.GetToString()
    responseCode = transfer.GetResponseCode()
    if body = invalid or body = "" or responseCode < 200 or responseCode >= 300
        m.top.error = "Could not load the TV guide. Check the XMLTV URL and network connection."
        return
    end if

    xml = CreateObject("roXMLElement")
    if not xml.Parse(body)
        m.top.error = "The TV guide returned invalid XML."
        return
    end if

    now = CreateObject("roDateTime").AsSeconds()
    currentStart = -1
    nextStart = 2147483647
    currentTitle = ""
    currentDescription = ""
    nextTitle = ""
    nextDescription = ""

    for each programme in xml.GetChildElements()
        if LCase(programme.GetName()) = "programme"
            attributes = programme.GetAttributes()
            programmeChannel = ""
            startValue = ""
            stopValue = ""
            if attributes <> invalid
                if attributes.DoesExist("channel") then programmeChannel = attributes.channel
                if attributes.DoesExist("start") then startValue = attributes.start
                if attributes.DoesExist("stop") then stopValue = attributes.stop
            end if
            if programmeChannel = channelId
                startSeconds = xmltvDateToSeconds(startValue)
                stopSeconds = xmltvDateToSeconds(stopValue)
                title = getProgrammeChildText(programme, "title")
                description = getProgrammeChildText(programme, "desc")
                if startSeconds <> invalid and stopSeconds <> invalid
                    if startSeconds <= now and stopSeconds > now and startSeconds >= currentStart
                        currentStart = startSeconds
                        currentTitle = title
                        currentDescription = description
                    else if startSeconds > now and startSeconds < nextStart
                        nextStart = startSeconds
                        nextTitle = title
                        nextDescription = description
                    end if
                end if
            end if
        end if
    end for

    m.top.currentTitle = currentTitle
    m.top.currentDescription = currentDescription
    m.top.nextTitle = nextTitle
    m.top.nextDescription = nextDescription
    m.top.error = ""
end sub

function getProgrammeChildText(programme as Object, childName as String) as String
    for each child in programme.GetChildElements()
        if LCase(child.GetName()) = LCase(childName)
            return trimWhitespace(child.GetText())
        end if
    end for
    return ""
end function

function xmltvDateToSeconds(value as String) as Dynamic
    if Len(value) < 14 then return invalid
    stamp = Left(value, 14)
    iso = Mid(stamp, 1, 4) + "-" + Mid(stamp, 5, 2) + "-" + Mid(stamp, 7, 2) + "T" + Mid(stamp, 9, 2) + ":" + Mid(stamp, 11, 2) + ":" + Mid(stamp, 13, 2)
    zone = trimWhitespace(Mid(value, 15))
    if zone = ""
        iso = iso + "Z"
    else if Len(zone) = 5 and (Left(zone, 1) = "+" or Left(zone, 1) = "-")
        iso = iso + Left(zone, 3) + ":" + Right(zone, 2)
    else
        return invalid
    end if
    dateTime = CreateObject("roDateTime")
    dateTime.FromISO8601String(iso)
    return dateTime.AsSeconds()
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
