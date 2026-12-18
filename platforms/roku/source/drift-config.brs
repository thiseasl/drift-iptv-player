function getDriftSupabaseConfig() as Object
    ' Replace these placeholders for the signed Roku build.
    ' The anon key is public client configuration. Never include a service-role key.
    return {
        url: "https://YOUR_PROJECT_REF.supabase.co"
        anonKey: "YOUR_SUPABASE_ANON_KEY"
    }
end function
