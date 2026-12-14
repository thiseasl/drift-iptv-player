function init()
    m.top.functionName = "loadPlaylist"
end function

sub loadPlaylist()
    transfer = CreateObject("roUrlTransfer")
    transfer.SetUrl(m.top.url)
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.InitClientCertificates()

    body = transfer.GetToString()
    if body = invalid or body = ""
        m.top.error = "The playlist server returned no data. Check the URL and network connection."
        return
    end if

    channels = parseM3u(body)
    m.top.channels = channels
end sub

function parseM3u(content as String) as Object
    result = []
    pending = invalid
    groupFromExtGrp = ""

    for each rawLine in content.Tokenize(Chr(10))
        line = Trim(rawLine)
        if line = "" then continue for

        if Left(line, 7) = "#EXTINF"
            comma = Instr(1, line, ",")
            if comma > 0
                header = Left(line, comma - 1)
                name = Trim(Mid(line, comma + 1))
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
            groupFromExtGrp = Trim(Mid(line, 9))
        else if Left(line, 1) <> "#" and pending <> invalid
            groupTitle = pending.groupTitle
            if groupTitle = "" then groupTitle = groupFromExtGrp

            channelId = pending.tvgId
            if channelId = "" then channelId = "roku-" + StrI(result.Count())

            channelName = pending.name
            if channelName = "" then channelName = "Channel " + StrI(result.Count() + 1)

            result.Push({
                id: channelId
                name: channelName
                url: line
                logoUrl: pending.logoUrl
                groupTitle: groupTitle
            })

            pending = invalid
            groupFromExtGrp = ""
        end if
    end for

    return result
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
