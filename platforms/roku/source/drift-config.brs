function getDriftSupabaseConfig() as Object
    ' Public client configuration only. Never include a service-role key.
    ' Signed builds inject these values through pkg:/data/drift-config.json.
    config = {
        url: ""
        anonKey: ""
    }
    raw = ReadAsciiFile("pkg:/data/drift-config.json")
    if raw <> invalid and raw <> "" then
        parsed = ParseJson(raw)
        if parsed <> invalid then
            if parsed.url <> invalid then config.url = parsed.url
            if parsed.anonKey <> invalid then config.anonKey = parsed.anonKey
        end if
    end if
    if config.url = invalid then config.url = ""
    if config.anonKey = invalid then config.anonKey = ""
    if Instr(1, config.url, "YOUR_PROJECT_REF") > 0 then config.url = ""
    if config.anonKey = "YOUR_SUPABASE_ANON_KEY" then config.anonKey = ""
    return config
end function
