function init()
    m.top.functionName = "loadXtreamLive"
end function

sub loadXtreamLive()
    server = trimWhitespace(m.top.server)
    username = trimWhitespace(m.top.username)
    password = m.top.password

    if not isHttpUrl(server)
        m.top.error = "Enter a valid HTTP or HTTPS Xtream server URL."
        return
    end if
    if username = "" or password = ""
        m.top.error = "Enter both your Xtream username and password."
        return
    end if

    while Right(server, 1) = "/"
        server = Left(server, Len(server) - 1)
    end while

    encodedUser = encodeSegment(username)
    encodedPassword = encodeSegment(password)
    categories = loadLiveCategories(server, encodedUser, encodedPassword)

    apiUrl = server + "/player_api.php?username=" + encodedUser + "&password=" + encodedPassword + "&action=get_live_streams"
    body = fetchUrl(apiUrl, "live channel catalogue")
    if body = invalid then return

    streams = ParseJson(body)
    if streams = invalid or type(streams) <> "roArray"
        m.top.error = "The Xtream provider returned an invalid live-channel response."
        return
    end if

    result = []
    for each stream in streams
        if stream <> invalid and stream.DoesExist("stream_id")
            streamId = valueToString(stream.stream_id)
            if streamId <> ""
                extension = "ts"
                if stream.DoesExist("container_extension") and stream.container_extension <> invalid
                    extension = LCase(trimWhitespace(stream.container_extension))
                end if
                if extension = "" then extension = "ts"

                categoryId = ""
                if stream.DoesExist("category_id") and stream.category_id <> invalid
                    categoryId = valueToString(stream.category_id)
                end if
                groupTitle = categoryId
                if categoryId <> "" and categories.DoesExist(categoryId)
                    groupTitle = categories[categoryId]
                end if

                channelName = "Channel " + streamId
                if stream.DoesExist("name") and stream.name <> invalid
                    channelName = trimWhitespace(stream.name)
                end if

                logoUrl = ""
                if stream.DoesExist("stream_icon") and stream.stream_icon <> invalid
                    logoUrl = stream.stream_icon
                end if

                result.Push({
                    id: "xtream-live-" + streamId
                    name: channelName
                    url: server + "/live/" + encodedUser + "/" + encodedPassword + "/" + streamId + "." + extension
                    logoUrl: logoUrl
                    groupTitle: groupTitle
                    contentType: "TV"
                })
            end if
        end if
    end for

    if result.Count() = 0
        m.top.error = "The Xtream provider returned no live channels."
        return
    end if
    m.top.error = ""
    m.top.channels = result
end sub

function loadLiveCategories(server as String, username as String, password as String) as Object
    result = {}
    apiUrl = server + "/player_api.php?username=" + username + "&password=" + password + "&action=get_live_categories"
    body = fetchUrl(apiUrl, "live category list")
    if body = invalid then return result

    categories = ParseJson(body)
    if categories = invalid or type(categories) <> "roArray" then return result

    for each category in categories
        if category <> invalid and category.DoesExist("category_id") and category.DoesExist("category_name")
            categoryId = valueToString(category.category_id)
            categoryName = trimWhitespace(category.category_name)
            if categoryId <> "" and categoryName <> ""
                result[categoryId] = categoryName
            end if
        end if
    end for
    return result
end function

function fetchUrl(url as String, description as String) as Dynamic
    transfer = CreateObject("roUrlTransfer")
    transfer.SetUrl(url)
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.InitClientCertificates()
    transfer.SetRequest("GET")

    body = transfer.GetToString()
    responseCode = transfer.GetResponseCode()
    if body = invalid or body = "" or responseCode < 200 or responseCode >= 300
        m.top.error = "Could not load the Xtream " + description + ". Check the server, credentials and network connection."
        return invalid
    end if
    return body
end function

function encodeSegment(value as String) as String
    transfer = CreateObject("roUrlTransfer")
    return transfer.Escape(value)
end function

function valueToString(value as Dynamic) as String
    if value = invalid then return ""
    if type(value) = "String" or type(value) = "roString" then return value
    return trimWhitespace(StrI(value))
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
