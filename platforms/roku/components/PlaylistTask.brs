function init()
    m.top.functionName = "loadPlaylist"
end function

sub loadPlaylist()
    transfer = CreateObject("roUrlTransfer")
    transfer.SetConnectionTimeout(15)
    transfer.SetUrl(m.top.url)
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.InitClientCertificates()

    body = transfer.GetToString()
    responseCode = transfer.GetResponseCode()
    if body = invalid or body = "" or responseCode < 200 or responseCode >= 300
        m.top.error = "The playlist server returned an unsuccessful response. Check the URL and network connection."
        return
    end if

    normalizedBody = body
    bom = Chr(239) + Chr(187) + Chr(191)
    if Left(normalizedBody, 3) = bom
        normalizedBody = Mid(normalizedBody, 4)
    end if
    if LCase(Left(trimWhitespace(normalizedBody), 7)) <> "#extm3u"
        m.top.error = "The response is not a valid M3U playlist."
        return
    end if

    channels = parseM3u(normalizedBody)
    if channels.Count() = 0
        m.top.error = "No playable entries were found in this M3U playlist."
        return
    end if
    m.top.error = ""
    m.top.channels = channels
end sub

function parseM3u(content as String) as Object
    result = []
    seenIds = {}
    pending = invalid
    groupFromExtGrp = ""

    for each rawLine in content.Tokenize(Chr(10))
        line = trimWhitespace(rawLine)
        if line <> ""
        if LCase(Left(line, 7)) = "#extinf"
            comma = findNameSeparator(line)
            if comma > 0
                header = Left(line, comma - 1)
                name = trimWhitespace(Mid(line, comma + 1))
            else
                header = line
                name = ""
            end if

            pending = {
                name: name
                tvgId: extractAttribute(header, "tvg-id")
                logoUrl: extractAttribute(header, "tvg-logo")
                groupTitle: extractAttribute(header, "group-title")
            }
            groupFromExtGrp = ""
        else if Left(line, 8) = "#EXTGRP:"
            groupFromExtGrp = trimWhitespace(Mid(line, 9))
        else if Left(line, 1) <> "#" and pending <> invalid
            groupTitle = pending.groupTitle
            if groupTitle = "" then groupTitle = groupFromExtGrp

            channelId = pending.tvgId
            if channelId = "" then channelId = "roku-" + StrI(result.Count())
            baseId = channelId
            duplicateIndex = 2
            while seenIds.DoesExist(channelId)
                channelId = baseId + "#" + StrI(duplicateIndex)
                duplicateIndex = duplicateIndex + 1
            end while
            seenIds[channelId] = true

            channelName = pending.name
            if channelName = "" then channelName = "Channel " + StrI(result.Count() + 1)

            result.Push({
                id: channelId
                name: channelName
                url: line
                logoUrl: pending.logoUrl
                groupTitle: groupTitle
                tvgId: pending.tvgId
                contentType: contentTypeForUrl(line)
            })

            pending = invalid
            groupFromExtGrp = ""
        end if
        end if
    end for

    return result
end function


' Finds the first comma outside quoted EXTINF attributes. group-title values may
' legally contain commas, so a plain Instr() would truncate the channel name.
function findNameSeparator(line as String) as Integer
    inQuotes = false
    quote = Chr(34)
    for index = 1 to Len(line)
        character = Mid(line, index, 1)
        if character = quote
            inQuotes = not inQuotes
        else if character = "," and not inQuotes
            return index
        end if
    end for
    return 0
end function

function contentTypeForUrl(url as String) as String
    path = LCase(url)
    queryIndex = Instr(1, path, "?")
    if queryIndex > 0 then path = Left(path, queryIndex - 1)
    fragmentIndex = Instr(1, path, "#")
    if fragmentIndex > 0 then path = Left(path, fragmentIndex - 1)
    if Instr(1, path, "/movie/") > 0 then return "MOVIE"
    if Instr(1, path, "/series/") > 0 then return "SERIES"
    return "TV"
end function

function extractAttribute(line as String, key as String) as String
    search = key + "="
    startIndex = Instr(1, line, search)
    if startIndex = 0 then return ""

    valueStart = startIndex + Len(search)
    quote = Chr(34)
    quoteStart = Instr(valueStart, line, quote)
    if quoteStart = 0 then return ""

    valueStart = quoteStart + 1
    quoteEnd = Instr(valueStart, line, quote)
    if quoteEnd = 0 then return ""

    return Mid(line, valueStart, quoteEnd - valueStart)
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
