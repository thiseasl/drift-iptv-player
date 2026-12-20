function rokuTrimWhitespace(value as String) as String
    if value = invalid then return ""
    return value.Trim()
end function

function rokuDefaultProfiles() as Object
    return [{ id: "default", name: "Default", kids: false }]
end function

function rokuLoadProfiles() as Object
    section = CreateObject("roRegistrySection", "DRIFT")
    profiles = rokuDefaultProfiles()
    if section = invalid then return profiles
    stored = section.Read("profilesV1")
    if stored <> invalid and stored <> ""
        parsed = ParseJson(stored)
        if parsed <> invalid and type(parsed) = "roArray" and parsed.Count() > 0
            profiles = []
            seen = {}
            for each item in parsed
                if item <> invalid and item.DoesExist("id") and item.DoesExist("name")
                    profileId = item.id
                    profileName = rokuValidatedProfileName(item.name)
                    if profileId <> invalid and profileId <> "" and profileName <> "" and not seen.DoesExist(profileId) and profiles.Count() < 8
                        kids = false
                        if item.DoesExist("kids") and item.kids = true then kids = true
                        if profileId = "kids" then kids = true
                        profiles.Push({ id: profileId, name: profileName, kids: kids })
                        seen[profileId] = true
                    end if
                end if
            end for
            if profiles.Count() = 0 then profiles = rokuDefaultProfiles()
        end if
    end if

    active = rokuLoadActiveProfileID(profiles)
    if active = "kids"
        hasKids = false
        for each profile in profiles
            if profile.id = "kids" then hasKids = true
        end for
        if not hasKids and profiles.Count() < 8
            profiles.Push({ id: "kids", name: "Kids Mode", kids: true })
        end if
    end if
    rokuSaveProfiles(profiles)
    return profiles
end function

sub rokuSaveProfiles(profiles as Object)
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return
    section.Write("profilesV1", FormatJson(profiles))
    section.Flush()
end sub

function rokuValidatedProfileName(raw as Dynamic) as String
    if raw = invalid then return ""
    name = rokuTrimWhitespace(raw.ToStr())
    if name = "" or Len(name) > 24 then return ""
    return name
end function

function rokuLoadActiveProfileID(profiles as Object) as String
    section = CreateObject("roRegistrySection", "DRIFT")
    if section <> invalid
        stored = section.Read("activeProfileV1")
        if stored <> invalid and stored <> ""
            for each profile in profiles
                if profile.id = stored then return stored
            end for
        end if
    end if
    return "default"
end function

sub rokuSaveActiveProfileID(profileId as String)
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return
    section.Write("activeProfileV1", profileId)
    section.Flush()
end sub

function rokuFindProfile(profiles as Object, profileId as String) as Object
    for each profile in profiles
        if profile.id = profileId then return profile
    end for
    return invalid
end function

function rokuIsKidsProfile(profiles as Object, profileId as String) as Boolean
    profile = rokuFindProfile(profiles, profileId)
    if profile = invalid then return profileId = "kids"
    return profile.kids = true
end function

function rokuLibraryKey(kind as String, sourceKey as String, profileId as String) as String
    return kind + "." + sourceKey + "." + profileId
end function

function rokuIsAdultContent(title as Dynamic, category as Dynamic) as Boolean
    text = ""
    if title <> invalid then text = text + " " + title.ToStr()
    if category <> invalid then text = text + " " + category.ToStr()
    lower = LCase(text)
    labels = ["adult", "xxx", "porn", "pornography", "erotic", "18+"]
    for each label in labels
        if Instr(1, lower, label) > 0 then return true
    end for
    return false
end function

function rokuPinIsValid(pin as String) as Boolean
    if Len(pin) < 6 or Len(pin) > 12 then return false
    digits = "0123456789"
    for i = 1 to Len(pin)
        if Instr(1, digits, Mid(pin, i, 1)) = 0 then return false
    end for
    return true
end function

function rokuHashPin(salt as String, pin as String) as String
    bytes = CreateObject("roByteArray")
    bytes.FromAsciiString(salt + ":" + pin)
    digest = CreateObject("roEVPDigest")
    if digest.Setup("sha256") <> 0 then return ""
    hash = digest.Process(bytes)
    if hash = invalid then return ""
    return LCase(hash)
end function

function rokuLoadPinRecord() as Object
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return invalid
    stored = section.Read("kidsPinV1")
    if stored = invalid or stored = "" then return invalid
    parsed = ParseJson(stored)
    if parsed = invalid or type(parsed) <> "roAssociativeArray" then return invalid
    if not parsed.DoesExist("salt") or not parsed.DoesExist("hash") then return invalid
    return parsed
end function

function rokuSavePinRecord(pin as String) as Boolean
    if not rokuPinIsValid(pin) then return false
    salt = CreateObject("roDeviceInfo").GetRandomUUID()
    if salt = invalid or salt = "" then return false
    hash = rokuHashPin(salt, pin)
    if hash = "" then return false
    section = CreateObject("roRegistrySection", "DRIFT")
    if section = invalid then return false
    section.Write("kidsPinV1", FormatJson({ salt: salt, hash: hash }))
    section.Flush()
    return true
end function

function rokuVerifyPin(pin as String) as Boolean
    record = rokuLoadPinRecord()
    if record = invalid or not rokuPinIsValid(pin) then return false
    return rokuHashPin(record.salt, pin) = record.hash
end function

function rokuNewProfileId() as String
    uuid = CreateObject("roDeviceInfo").GetRandomUUID()
    if uuid = invalid or uuid = "" then return "p" + StrI(Rnd(1000000000)).Trim()
    cleaned = ""
    lower = LCase(uuid)
    for i = 1 to Len(lower)
        character = Mid(lower, i, 1)
        if character <> "-" then cleaned = cleaned + character
    end for
    return "p" + cleaned
end function
