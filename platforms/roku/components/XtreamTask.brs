function init()
    m.top.functionName = "loadXtreamCatalogue"
end function

sub loadXtreamCatalogue()
    server = trimWhitespace(m.top.server)
    username = trimWhitespace(m.top.username)
    password = m.top.password
    mode = LCase(trimWhitespace(m.top.mode))
    if mode = "" then mode = "live"

    if not isValidXtreamServer(server)
        m.top.error = rokuUiText("xtreamServerInvalid")
        return
    end if
    if username = "" or password = ""
        m.top.error = rokuUiText("needXtreamCreds")
        return
    end if

    while Right(server, 1) = "/"
        server = Left(server, Len(server) - 1)
    end while

    encodedUser = encodeSegment(username)
    encodedPassword = encodeSegment(password)

    accountUrl = server + "/player_api.php?username=" + encodedUser + "&password=" + encodedPassword
    accountBody = fetchUrl(accountUrl, "account")
    if accountBody = invalid then return
    accountError = xtreamAccountError(accountBody)
    if accountError <> ""
        m.top.error = accountError
        return
    end if

    if mode = "episodes"
        loadSeriesEpisodes(server, encodedUser, encodedPassword, valueToString(m.top.seriesId))
        return
    end if

    action = "get_live_streams"
    categoryAction = "get_live_categories"
    if mode = "movie"
        action = "get_vod_streams"
        categoryAction = "get_vod_categories"
    else if mode = "series"
        action = "get_series"
        categoryAction = "get_series_categories"
    else
        mode = "live"
    end if

    categories = loadCategories(server, encodedUser, encodedPassword, categoryAction)
    apiUrl = server + "/player_api.php?username=" + encodedUser + "&password=" + encodedPassword + "&action=" + action
    body = fetchUrl(apiUrl, "catalogue")
    if body = invalid then return

    rows = ParseJson(body)
    if rows = invalid or type(rows) <> "roArray"
        m.top.error = rokuUiText("xtreamInvalidCatalogue")
        return
    end if

    result = []
    for each row in rows
        if row <> invalid
            itemId = ""
            if mode = "series"
                if row.DoesExist("series_id") then itemId = valueToString(row.series_id)
            else
                if row.DoesExist("stream_id") then itemId = valueToString(row.stream_id)
            end if

            if itemId <> ""
                categoryId = ""
                if row.DoesExist("category_id") and row.category_id <> invalid
                    categoryId = valueToString(row.category_id)
                end if
                groupTitle = ""
                if categoryId <> "" and categories.DoesExist(categoryId)
                    groupTitle = categories[categoryId]
                end if

                itemName = "Channel " + itemId
                if mode = "movie" then itemName = "Movie " + itemId
                if mode = "series" then itemName = "Series " + itemId
                if row.DoesExist("name") and row.name <> invalid
                    itemName = trimWhitespace(row.name)
                end if

                logoUrl = ""
                if mode = "series" and row.DoesExist("cover") and row.cover <> invalid
                    logoUrl = row.cover
                else if row.DoesExist("stream_icon") and row.stream_icon <> invalid
                    logoUrl = row.stream_icon
                end if

                extension = "ts"
                streamUrl = ""
                contentType = "TV"
                if mode = "movie"
                    extension = "mp4"
                    if row.DoesExist("container_extension") and row.container_extension <> invalid
                        extension = LCase(trimWhitespace(row.container_extension))
                    end if
                    if extension = "" then extension = "mp4"
                    streamUrl = server + "/movie/" + encodedUser + "/" + encodedPassword + "/" + itemId + "." + extension
                    contentType = "MOVIE"
                else if mode = "series"
                    contentType = "SERIES"
                else
                    if row.DoesExist("container_extension") and row.container_extension <> invalid
                        extension = LCase(trimWhitespace(row.container_extension))
                    end if
                    if extension = "" then extension = "ts"
                    streamUrl = server + "/live/" + encodedUser + "/" + encodedPassword + "/" + itemId + "." + extension
                end if

                epgChannelId = ""
                if mode = "live"
                    if row.DoesExist("epg_channel_id") and row.epg_channel_id <> invalid
                        epgChannelId = valueToString(row.epg_channel_id)
                    else if row.DoesExist("tvg_id") and row.tvg_id <> invalid
                        epgChannelId = valueToString(row.tvg_id)
                    end if
                end if

                result.Push({
                    id: "xtream-" + mode + "-" + itemId
                    name: itemName
                    url: streamUrl
                    logoUrl: logoUrl
                    groupTitle: groupTitle
                    epgChannelId: epgChannelId
                    contentType: contentType
                    seriesId: itemId
                })
            end if
        end if
    end for

    if result.Count() = 0
        m.top.error = rokuUiText("xtreamNoEntries")
        return
    end if
    m.top.error = ""
    m.top.channels = result
end sub

function loadCategories(server as String, username as String, password as String, action as String) as Object
    result = {}
    apiUrl = server + "/player_api.php?username=" + username + "&password=" + password + "&action=" + action
    body = fetchUrl(apiUrl, "category list")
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

sub loadSeriesEpisodes(server as String, username as String, password as String, seriesId as String)
    if seriesId = ""
        m.top.error = rokuUiText("selectSeries")
        return
    end if

    apiUrl = server + "/player_api.php?username=" + username + "&password=" + password + "&action=get_series_info&series_id=" + encodeSegment(seriesId)
    body = fetchUrl(apiUrl, "series episodes")
    if body = invalid then return

    details = ParseJson(body)
    if details = invalid or type(details) <> "roAssociativeArray" or not details.DoesExist("episodes") or details.episodes = invalid
        m.top.error = rokuUiText("noEpisodeCatalogue")
        return
    end if

    episodeGroups = details.episodes
    if type(episodeGroups) <> "roAssociativeArray"
        m.top.error = rokuUiText("invalidEpisodeCatalogue")
        return
    end if
    result = []
    for each seasonKey in episodeGroups.GetFields()
        seasonEpisodes = episodeGroups[seasonKey]
        if seasonEpisodes <> invalid and type(seasonEpisodes) = "roArray"
            for each episode in seasonEpisodes
                if episode <> invalid and episode.DoesExist("id")
                    episodeId = valueToString(episode.id)
                    if episodeId <> ""
                        extension = "mp4"
                        if episode.DoesExist("container_extension") and episode.container_extension <> invalid
                            extension = LCase(trimWhitespace(episode.container_extension))
                        end if
                        if extension = "" then extension = "mp4"

                        episodeName = rokuUiText("unnamedEpisode") + episodeId
                        if episode.DoesExist("title") and episode.title <> invalid
                            episodeName = trimWhitespace(episode.title)
                        end if
                        episodeNumber = ""
                        if episode.DoesExist("episode_num") and episode.episode_num <> invalid
                            episodeNumber = valueToString(episode.episode_num)
                        end if
                        seasonLabel = rokuUiText("seasonPrefix") + seasonKey
                        if episodeNumber <> "" then seasonLabel = seasonLabel + rokuUiText("episodeInfix") + episodeNumber

                        result.Push({
                            id: "xtream-episode-" + episodeId
                            name: episodeName
                            url: server + "/series/" + username + "/" + password + "/" + episodeId + "." + extension
                            logoUrl: ""
                            groupTitle: seasonLabel
                            contentType: "MOVIE"
                            seriesId: ""
                        })
                    end if
                end if
            end for
        end if
    end for

    if result.Count() = 0
        m.top.error = rokuUiText("noEpisodes")
        return
    end if
    m.top.error = ""
    m.top.channels = result
end sub

function fetchUrl(url as String, description as String) as Dynamic
    transfer = CreateObject("roUrlTransfer")
    transfer.SetConnectionTimeout(15)
    transfer.SetUrl(url)
    transfer.SetCertificatesFile("common:/certs/ca-bundle.crt")
    transfer.InitClientCertificates()
    transfer.SetRequest("GET")

    body = transfer.GetToString()
    responseCode = transfer.GetResponseCode()
    if body = invalid or body = "" or responseCode < 200 or responseCode >= 300
        m.top.error = rokuUiText("xtreamLoadFailed")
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

function xtreamAccountError(body as String) as String
    parsed = ParseJson(body)
    if parsed = invalid or type(parsed) <> "roAssociativeArray" then return "The Xtream username or password was rejected."
    userInfo = parsed
    if parsed.DoesExist("user_info") and parsed.user_info <> invalid and type(parsed.user_info) = "roAssociativeArray"
        userInfo = parsed.user_info
    end if
    authValue = ""
    if userInfo.DoesExist("auth") and userInfo.auth <> invalid then authValue = LCase(valueToString(userInfo.auth))
    if authValue <> "1" and authValue <> "true"
        return "The Xtream username or password was rejected."
    end if
    statusValue = ""
    if userInfo.DoesExist("status") and userInfo.status <> invalid then statusValue = LCase(valueToString(userInfo.status))
    if Instr(1, statusValue, "expired") > 0 or Instr(1, statusValue, "disabled") > 0 or Instr(1, statusValue, "banned") > 0
        return "This Xtream account has expired. Renew it with your provider, then reconnect."
    end if
    if userInfo.DoesExist("exp_date") and userInfo.exp_date <> invalid
        expirySeconds = Val(valueToString(userInfo.exp_date))
        if expirySeconds > 0
            nowSeconds = CreateObject("roDateTime").AsSeconds()
            if expirySeconds <= nowSeconds
                return "This Xtream account has expired. Renew it with your provider, then reconnect."
            end if
        end if
    end if
    return ""
end function

function isValidXtreamServer(value as String) as Boolean
    lowerValue = LCase(value)
    if Left(lowerValue, 7) <> "http://" and Left(lowerValue, 8) <> "https://" then return false
    if Instr(1, value, "?") > 0 or Instr(1, value, "#") > 0 then return false

    authorityStart = Instr(1, value, "://") + 3
    authority = Mid(value, authorityStart)
    slashIndex = Instr(1, authority, "/")
    if slashIndex > 0 then authority = Left(authority, slashIndex - 1)
    if authority = "" or Instr(1, authority, "@") > 0 then return false
    return true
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
