import CryptoKit
import Foundation

/// Apple does not expose the hardware MAC to iOS, iPadOS, or tvOS apps.
/// DRIFT shows a stable app MAC derived once from Device ID and stored in Keychain.
/// Licensing continues to use Device ID.

enum DriftEntitlementGate {
    static func playbackAllowed(
        licensingConfigured: Bool,
        active: Bool?,
        expiresAt: Date?
    ) -> Bool {
        guard licensingConfigured else { return true }
        guard let active else { return true }
        if !active { return false }
        if let expiresAt, expiresAt <= Date() { return false }
        return true
    }

    static func parseExpiry(_ raw: String?) -> Date? {
        guard let raw, !raw.isEmpty else { return nil }
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: raw) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: raw)
    }
}

enum DriftDeviceIdentity {
    static let macFieldTitle = "MAC"
    static let keychainAccount = "drift-app-mac"
    static let hardwareUnavailableDetail = "Apple does not expose the hardware MAC on this device. This is the DRIFT app MAC derived from Device ID."

    static func isMACAddress(_ value: String) -> Bool {
        value.range(of: #"^[0-9a-f]{2}(:[0-9a-f]{2}){5}$"#, options: .regularExpression) != nil
    }

    static func macAddress(from seed: String) -> String {
        let digest = SHA256.hash(data: Data(seed.utf8))
        var bytes = Array(digest.prefix(6))
        bytes[0] = (bytes[0] | 0x02) & 0xFE
        return bytes.map { String(format: "%02x", $0) }.joined(separator: ":")
    }
}

/// Accepts only a real http(s) trailer URL, or an 11-character YouTube id.
/// Empty, placeholder, and non-web values are rejected so the UI can omit Trailer.
enum DriftTrailerURL {
    static func normalized(_ raw: String?) -> URL? {
        guard var value = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty else { return nil }
        let lowered = value.lowercased()
        if ["n/a", "na", "none", "null", "undefined", "0", "-"].contains(lowered) { return nil }
        if value.range(of: #"^[A-Za-z0-9_-]{11}$"#, options: .regularExpression) != nil {
            value = "https://www.youtube.com/watch?v=\(value)"
        }
        guard let url = URL(string: value),
              let scheme = url.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              let host = url.host, !host.isEmpty else { return nil }
        return url
    }

    static func fromMetadata(_ metadata: [String: String]) -> URL? {
        for key in ["trailer", "tvg-trailer", "youtube_trailer", "youtube-trailer", "trailer_url"] {
            if let url = normalized(metadata[key]) { return url }
        }
        return nil
    }
}

struct DriftBackupSource: Codable, Equatable {
    var name: String
    var type: String
    var playlistUrl: String?
    var host: String?
    var username: String?
    var xmltvUrl: String?
}

struct DriftSourceBackupDocument: Codable {
    var format: String
    var version: Int
    var sources: [DriftBackupSource]
}

enum DriftSourceBackup {
    static let format = "drift-source-backup"
    static let version = 1
    static let maximumSources = 8

    static func serialize(_ sources: [DriftBackupSource]) -> String {
        let document = DriftSourceBackupDocument(
            format: format,
            version: version,
            sources: Array(sources.compactMap(validated).prefix(maximumSources))
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(document),
              let text = String(data: data, encoding: .utf8) else {
            return "{\"format\":\"drift-source-backup\",\"version\":1,\"sources\":[]}"
        }
        return text
    }

    static func parse(_ raw: String) -> [DriftBackupSource] {
        guard let data = raw.data(using: .utf8),
              let document = try? JSONDecoder().decode(DriftSourceBackupDocument.self, from: data),
              document.format == format,
              document.version == version else {
            return []
        }
        return Array(document.sources.compactMap(validated).prefix(maximumSources))
    }

    private static func validated(_ source: DriftBackupSource) -> DriftBackupSource? {
        let name = source.name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 80 else { return nil }
        if source.type == "m3u" {
            let url = source.playlistUrl?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !url.isEmpty else { return nil }
            return DriftBackupSource(name: String(name.prefix(80)), type: "m3u", playlistUrl: url, xmltvUrl: cleaned(source.xmltvUrl))
        }
        if source.type == "xtream" {
            let host = source.host?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let username = source.username?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            guard !host.isEmpty, !username.isEmpty else { return nil }
            return DriftBackupSource(name: String(name.prefix(80)), type: "xtream", host: host, username: username, xmltvUrl: cleaned(source.xmltvUrl))
        }
        return nil
    }

    private static func cleaned(_ value: String?) -> String? {
        let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? nil : trimmed
    }
}

enum DriftSubtitleParser {
    struct Cue {
        let start: Double
        let end: Double
        let text: String
    }

    static func parse(_ raw: String) -> [Cue] {
        let normalized = raw.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let blocks = normalized.components(separatedBy: "\n\n")
        var cues: [Cue] = []
        for block in blocks {
            let lines = block.split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
            guard let timingIndex = lines.firstIndex(where: { $0.contains("-->") }) else { continue }
            let parts = lines[timingIndex].components(separatedBy: "-->")
            guard parts.count == 2,
                  let start = timestamp(parts[0]),
                  let end = timestamp(parts[1]) else { continue }
            let text = lines.suffix(from: timingIndex + 1)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
                .joined(separator: "\n")
            if !text.isEmpty { cues.append(Cue(start: start, end: end, text: text)) }
        }
        return cues
    }

    static func text(at seconds: Double, in cues: [Cue]) -> String? {
        cues.first { seconds >= $0.start && seconds < $0.end }?.text
    }

    private static func timestamp(_ raw: String) -> Double? {
        let cleaned = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
            .split(separator: " ").first.map(String.init) ?? ""
        let parts = cleaned.split(separator: ":")
        guard parts.count == 2 || parts.count == 3 else { return nil }
        let seconds = Double(parts.last ?? "") ?? -1
        let minutes = Double(parts[parts.count - 2]) ?? -1
        let hours = parts.count == 3 ? (Double(parts[0]) ?? -1) : 0
        guard seconds >= 0, minutes >= 0, hours >= 0 else { return nil }
        return hours * 3600 + minutes * 60 + seconds
    }
}

enum DriftUILanguage {
    static let storageKey = "drift.ui.language"
    static let choices = [
        ("en", "English"),
        ("el", "Ελληνικά"),
        ("es", "Español"),
        ("fr", "Français"),
        ("de", "Deutsch"),
    ]

    static func current() -> String {
        let stored = UserDefaults.standard.string(forKey: storageKey) ?? "en"
        return choices.contains(where: { $0.0 == stored }) ? stored : "en"
    }

    static func set(_ code: String) {
        UserDefaults.standard.set(choices.contains(where: { $0.0 == code }) ? code : "en", forKey: storageKey)
    }

    static func text(_ key: String) -> String {
        packs[current()]?[key] ?? extra[current()]?[key] ?? packs["en"]?[key] ?? extra["en"]?[key] ?? key
    }

    static func format(_ key: String, _ arguments: CVarArg...) -> String {
        String(format: text(key), arguments: arguments)
    }

    private static let packs: [String: [String: String]] = [
        "en": [
            "help": "Help", "settings": "Settings", "language": "App language",
            "export": "Export sources", "import": "Import sources", "test": "Test connection",
            "guide": "TV guide", "refresh": "Refresh catalogue", "subtitle": "Load subtitle file",
            "live": "Live TV", "movies": "Movies", "series": "Series", "radios": "Radios", "search": "Search",
            "favourites": "Favourites", "continue": "Continue Watching", "recent": "Recently watched",
            "connect": "Save and connect", "close": "Close", "changeSource": "Change source",
            "savedSources": "Saved sources", "sourceName": "Source name", "forgetSource": "Forget saved source",
            "sourceType": "Source type", "username": "Username", "password": "Password",
            "serverUrl": "Server URL", "playlistUrl": "Playlist URL", "xmltvUrl": "XMLTV guide URL (optional)",
            "loadMovies": "Load movies", "loadSeries": "Load series", "premium": "Premium",
            "autoRefresh": "Automatic catalogue refresh", "helpBody": "Add an authorised M3U or Xtream source, then browse Live TV, Movies and Series. Use Search, Favourites and Continue Watching. Premium activation uses the DRIFT Device ID. DRIFT does not sell channels or playlists.",
            "previous": "Previous", "next": "Next", "restart": "Restart", "pause": "Pause", "play": "Play",
            "audio": "Audio track", "subtitles": "Subtitles", "aspect": "Aspect ratio", "speed": "Speed",
        ],
        "el": [
            "help": "Βοήθεια", "settings": "Ρυθμίσεις", "language": "Γλώσσα εφαρμογής",
            "export": "Εξαγωγή πηγών", "import": "Εισαγωγή πηγών", "test": "Δοκιμή σύνδεσης",
            "guide": "Οδηγός TV", "refresh": "Ανανέωση καταλόγου", "subtitle": "Φόρτωση υποτίτλων",
            "live": "Ζωντανή TV", "movies": "Ταινίες", "series": "Σειρές", "radios": "Ραδιόφωνο", "search": "Αναζήτηση",
            "favourites": "Αγαπημένα", "continue": "Συνέχιση παρακολούθησης", "recent": "Πρόσφατα προβληθέντα",
            "connect": "Αποθήκευση και σύνδεση", "close": "Κλείσιμο", "changeSource": "Αλλαγή πηγής",
            "savedSources": "Αποθηκευμένες πηγές", "sourceName": "Όνομα πηγής", "forgetSource": "Διαγραφή αποθηκευμένης πηγής",
            "sourceType": "Τύπος πηγής", "username": "Όνομα χρήστη", "password": "Κωδικός",
            "serverUrl": "Διεύθυνση διακομιστή", "playlistUrl": "Διεύθυνση λίστας", "xmltvUrl": "Διεύθυνση οδηγού XMLTV (προαιρετικό)",
            "loadMovies": "Φόρτωση ταινιών", "loadSeries": "Φόρτωση σειρών", "premium": "Premium",
            "autoRefresh": "Αυτόματη ανανέωση καταλόγου", "helpBody": "Προσθέστε μια εξουσιοδοτημένη πηγή M3U ή Xtream και περιηγηθείτε σε Ζωντανή TV, Ταινίες και Σειρές. Χρησιμοποιήστε Αναζήτηση, Αγαπημένα και Συνέχιση παρακολούθησης. Η ενεργοποίηση Premium χρησιμοποιεί το DRIFT Device ID. Το DRIFT δεν πουλά κανάλια ή λίστες.",
            "previous": "Προηγούμενο", "next": "Επόμενο", "restart": "Επανεκκίνηση", "pause": "Παύση", "play": "Αναπαραγωγή",
            "audio": "Κανάλι ήχου", "subtitles": "Υπότιτλοι", "aspect": "Αναλογία εικόνας", "speed": "Ταχύτητα",
        ],
        "es": [
            "help": "Ayuda", "settings": "Ajustes", "language": "Idioma de la aplicación",
            "export": "Exportar fuentes", "import": "Importar fuentes", "test": "Probar conexión",
            "guide": "Guía de TV", "refresh": "Actualizar catálogo", "subtitle": "Cargar subtítulos",
            "live": "TV en directo", "movies": "Películas", "series": "Series", "radios": "Radios", "search": "Buscar",
            "favourites": "Favoritos", "continue": "Continuar viendo", "recent": "Vistos recientemente",
            "connect": "Guardar y conectar", "close": "Cerrar", "changeSource": "Cambiar fuente",
            "savedSources": "Fuentes guardadas", "sourceName": "Nombre de la fuente", "forgetSource": "Olvidar fuente guardada",
            "sourceType": "Tipo de fuente", "username": "Usuario", "password": "Contraseña",
            "serverUrl": "URL del servidor", "playlistUrl": "URL de la lista", "xmltvUrl": "URL de guía XMLTV (opcional)",
            "loadMovies": "Cargar películas", "loadSeries": "Cargar series", "premium": "Premium",
            "autoRefresh": "Actualización automática del catálogo", "helpBody": "Añada una fuente M3U o Xtream autorizada y explore TV en directo, películas y series. Use Buscar, Favoritos y Continuar viendo. La activación Premium usa el ID de dispositivo DRIFT. DRIFT no vende canales ni listas.",
            "previous": "Anterior", "next": "Siguiente", "restart": "Reiniciar", "pause": "Pausa", "play": "Reproducir",
            "audio": "Pista de audio", "subtitles": "Subtítulos", "aspect": "Relación de aspecto", "speed": "Velocidad",
        ],
        "fr": [
            "help": "Aide", "settings": "Réglages", "language": "Langue de l’application",
            "export": "Exporter les sources", "import": "Importer les sources", "test": "Tester la connexion",
            "guide": "Guide TV", "refresh": "Actualiser le catalogue", "subtitle": "Charger des sous-titres",
            "live": "TV en direct", "movies": "Films", "series": "Séries", "radios": "Radios", "search": "Recherche",
            "favourites": "Favoris", "continue": "Reprendre", "recent": "Vus récemment",
            "connect": "Enregistrer et connecter", "close": "Fermer", "changeSource": "Changer de source",
            "savedSources": "Sources enregistrées", "sourceName": "Nom de la source", "forgetSource": "Oublier la source enregistrée",
            "sourceType": "Type de source", "username": "Identifiant", "password": "Mot de passe",
            "serverUrl": "URL du serveur", "playlistUrl": "URL de la liste", "xmltvUrl": "URL du guide XMLTV (facultatif)",
            "loadMovies": "Charger les films", "loadSeries": "Charger les séries", "premium": "Premium",
            "autoRefresh": "Actualisation automatique du catalogue", "helpBody": "Ajoutez une source M3U ou Xtream autorisée, puis parcourez la TV en direct, les films et les séries. Utilisez Recherche, Favoris et Reprendre. L’activation Premium utilise l’identifiant d’appareil DRIFT. DRIFT ne vend pas de chaînes ni de listes.",
            "previous": "Précédent", "next": "Suivant", "restart": "Recommencer", "pause": "Pause", "play": "Lecture",
            "audio": "Piste audio", "subtitles": "Sous-titres", "aspect": "Format d’image", "speed": "Vitesse",
        ],
        "de": [
            "help": "Hilfe", "settings": "Einstellungen", "language": "App-Sprache",
            "export": "Quellen exportieren", "import": "Quellen importieren", "test": "Verbindung testen",
            "guide": "TV-Guide", "refresh": "Katalog aktualisieren", "subtitle": "Untertitel laden",
            "live": "Live-TV", "movies": "Filme", "series": "Serien", "radios": "Radios", "search": "Suche",
            "favourites": "Favoriten", "continue": "Weiterschauen", "recent": "Zuletzt gesehen",
            "connect": "Speichern und verbinden", "close": "Schließen", "changeSource": "Quelle wechseln",
            "savedSources": "Gespeicherte Quellen", "sourceName": "Quellenname", "forgetSource": "Gespeicherte Quelle vergessen",
            "sourceType": "Quellentyp", "username": "Benutzername", "password": "Passwort",
            "serverUrl": "Server-URL", "playlistUrl": "Playlist-URL", "xmltvUrl": "XMLTV-Guide-URL (optional)",
            "loadMovies": "Filme laden", "loadSeries": "Serien laden", "premium": "Premium",
            "autoRefresh": "Katalog automatisch aktualisieren", "helpBody": "Fügen Sie eine autorisierte M3U- oder Xtream-Quelle hinzu und durchsuchen Sie Live-TV, Filme und Serien. Nutzen Sie Suche, Favoriten und Weiterschauen. Die Premium-Aktivierung verwendet die DRIFT-Geräte-ID. DRIFT verkauft keine Sender oder Listen.",
            "previous": "Zurück", "next": "Als Nächstes", "restart": "Neu starten", "pause": "Pause", "play": "Abspielen",
            "audio": "Audiospur", "subtitles": "Untertitel", "aspect": "Seitenverhältnis", "speed": "Geschwindigkeit",
        ],
    ]

    private static let extra: [String: [String: String]] = [
        "en": [
            "tagline": "Your entertainment, organised.", "library": "Library", "source": "Source",
            "profile": "Profile", "newProfile": "New profile name", "add": "Add", "rename": "Rename",
            "remove": "Remove", "cancel": "Cancel", "save": "Save", "delete": "Delete",
            "profileLimit": "Maximum of eight profiles on this Mac.", "playlistUrlMac": "M3U playlist URL",
            "load": "Load", "importFile": "Import M3U File…", "forgetLocal": "Forget saved local playlist",
            "localRemoved": "Saved local playlist access removed.", "guideUrl": "XMLTV guide URL",
            "connectXtream": "Connect Xtream", "testing": "Testing…", "recentSearches": "Recent searches",
            "category": "Category", "kidsOn": "Kids Mode: On", "kidsOff": "Kids Mode: Off",
            "setKidsPin": "Set Kids Mode PIN", "backToSeries": "Back to series",
            "emptyCatalogue": "No items in this catalogue.", "noResults": "No matching results.",
            "chooseTitle": "Choose a title", "fit": "Fit", "fill": "Fill", "fullscreen": "Fullscreen",
            "nextEpisode": "Next episode", "off": "Off", "player": "Player", "backupTitle": "Source backup",
            "disableKids": "Disable Kids Mode", "confirmPin": "Confirm PIN", "savePin": "Save PIN",
            "unlock": "Unlock", "pinHintSetup": "Create a 6–12 digit PIN. You will need it to turn Kids Mode off.",
            "pinHintUnlock": "Enter the Kids Mode PIN to turn parental filtering off.",
            "pinInvalid": "Use a matching PIN containing 6–12 digits.",
            "pinSaveFailed": "Could not securely save the PIN. Try again.", "pinIncorrect": "Incorrect PIN.",
            "loadFailed": "Unable to load playlist", "unknownError": "Unknown error",
            "backupInvalid": "This file is not a valid DRIFT source backup.",
            "backupUnreadable": "Could not read this source backup.",
            "backupImported": "Imported sources. Enter Xtream passwords before connecting.",
            "profiles": "Profiles", "addProfile": "Add profile", "renameProfile": "Rename current profile",
            "deleteProfile": "Delete current profile", "profileName": "Profile name",
            "create": "Create", "done": "Done", "watch": "Watch", "retry": "Retry playback",
            "stretch": "Stretch", "all": "All", "allCategories": "All categories",
            "pasteBackup": "Paste source backup JSON to import, or review an export",
            "subtitleUrl": "Subtitle URL", "noGuide": "No programme data",
            "renamePlaylist": "Rename active playlist", "deletePlaylist": "Delete active playlist", "activePlaylist": "Active playlist", "activeProfile": "Active profile", "enableKids": "Enable Kids Mode", "changeKidsPin": "Change Kids Mode PIN", "m3uUrl": "M3U URL", "m3uFile": "M3U file", "xtreamCodes": "Xtream Codes", "connecting": "Connecting…", "clear": "Clear", "favouritesOnly": "Favourites only", "contentType": "Content type", "itemsCount": "items", "continueSeries": "Continue series", "seasonEpisode": "Season %d · Episode %d", "watchedPercent": "%d%% watched", "nowPrefix": "NOW", "nextPrefix": "NEXT", "playerOnlyIos": "DRIFT is a player only. Add an M3U playlist you are authorised to use.", "createProfile": "Create profile", "renameProfileTitle": "Rename profile", "profileStorageHint": "Favourites and watch progress are stored separately on this device for each profile.", "chooseProfileName": "Choose a name for this profile.", "deleteProfileData": "Delete profile and its local data", "deleteProfileBody": "This permanently deletes this profile's favourites and watch progress from this device. The Default profile cannot be deleted.", "renamePlaylistTitle": "Rename playlist", "playlistName": "Playlist name", "choosePlaylistName": "Choose a name for this saved playlist.", "deletePlaylistBody": "This removes the saved source from this device. The imported local file is deleted only when no other saved playlist uses it.", "enterKidsPin": "Enter Kids Mode PIN", "pinKeychainHint": "Create a 6–12 digit PIN. It is stored as a hash in the Keychain and is required to turn Kids Mode off.", "kidsStayOn": "Kids Mode stays on until the PIN is entered.", "playbackPosition": "Playback position", "rewind10": "Rewind 10 seconds", "forward30": "Forward 30 seconds", "pip": "Picture in Picture", "restartPlayback": "Restart playback", "premiumTitle": "DRIFT Premium", "premiumBody": "Your free seven-day trial starts when this device is first registered. It does not collect payment details or automatically renew. Premium unlocks the DRIFT player software only; it does not include playlists, channels or streaming content.", "deviceId": "DRIFT Device ID", "generatedId": "This is a DRIFT-generated device identifier, not your Wi-Fi or Ethernet MAC address.", "pleaseWait": "Please wait…", "showQr": "Show activation QR", "refreshLicence": "Refresh licence", "openActivation": "Open official activation website", "boundLicence": "A licence is permanently bound to this installation. It cannot be transferred to another device.", "deviceActivation": "Device & Activation", "copyDeviceId": "Copy Device ID", "shareActivation": "Share activation link", "copied": "Copied", "deviceIdCopied": "Your DRIFT Device ID has been copied.", "localUnavailable": "The saved local playlist is unavailable. Re-import the file to restore access.", "localRestored": "Restored saved local playlist.", "localRestoreFailed": "Could not restore the saved local playlist", "keychainSaveFailed": "Source loaded, but macOS Keychain could not save it. Re-enter the details next time.", "sourceRemovedNext": "Selected saved source removed. Another saved source is ready to connect.", "sourceRemoved": "Saved provider details removed from this Mac.", "sourceRemoveFailed": "Could not remove saved provider details", "kidsPinRequired": "Set a Kids Mode PIN before disabling parental filtering.", "playbackFailed": "Playback could not continue. Try another stream or check your provider.", "epgName": "EPG name", "languageLabel": "Language", "country": "Country", "invalidUrl": "Enter a valid HTTP or HTTPS address without embedded credentials.", "badResponse": "The server returned an unsuccessful response.", "tooLarge": "The download exceeds the import limit.", "connectSource": "Connect a source", "playerOnlyTv": "DRIFT is a player only. Add an authorised HTTPS M3U playlist or Xtream account.", "profilesBody": "Each profile keeps its own favourites, recently watched items and resume positions. Kids Mode hides provider-labelled adult titles; it is not a ratings authority.", "pinKeychainTv": "Create a 6–12 digit PIN. It is stored as a hash in the Keychain and is required to turn Kids Mode off or leave a Kids Mode profile.", "backToSeriesNamed": "Back to series", "favouritesOn": "Favourites: On", "favouritesOff": "Favourites: Off", "recentOn": "Recently watched: On", "recentOff": "Recently watched: Off", "categoryLabel": "Category", "chooseM3uFile": "Choose M3U / M3U8 file", "selectedFile": "Selected", "connectLive": "Connect live TV", "saveAsNew": "Save as a new playlist (optional)", "playlistLimitHint": "Update the active source or delete a playlist to add another.", "playlistNameHint": "Leave the name blank to update the active playlist, or enter a name to save a new one.", "loadingGuide": "Loading TV guide…", "refreshGuide": "Refresh TV guide", "emptyCatalogueIos": "No items in this catalogue", "noResultsIos": "No matching results", "connectOrFilter": "Connect a source or change the current filters.", "trySearch": "Try a different search or clear the current filters.", "removeFavourite": "Remove favourite", "addFavourite": "Add favourite", "connectPlaylist": "Connect your playlist", "loadingEpisodes": "Loading episodes…", "unableEpisodes": "Unable to load episodes", "episodes": "Episodes", "provider": "Provider", "catalogue": "Catalogue", "continueOn": "Continue Watching: On", "continueOff": "Continue Watching: Off", "unablePlay": "Unable to play stream",
            "kidsPinUnreadable": "The Kids Mode PIN could not be read from the Keychain.",
            "kidsPinRequiredOff": "Set a Kids Mode PIN before turning parental filtering off.",
            "pinIncorrectKids": "Incorrect Kids Mode PIN.",
            "playlistLimitReached": "Eight playlists are saved. Update the active source or delete a playlist to add another.",
            "importedSources": "Imported %d sources. Enter Xtream passwords before connecting.",
            "connectionLive": "Connection succeeded. %d live channels are available.",
            "connectionChannels": "Connection succeeded. %d channels are available.",
            "playlistEmptyDownload": "The playlist downloaded, but no channels were found.",
            "chooseLocalFirst": "Choose a local playlist file first.",
            "localReady": "Local playlist %@ is ready to load.",
            "xtreamSaveFailed": "Connected, but DRIFT could not securely save all account details. You may need to enter them again next time.",
            "moviesSaveFailed": "Movies loaded, but DRIFT could not securely save all account details.",
            "seriesSaveFailed": "Series loaded, but DRIFT could not securely save all account details.",
            "enterProfileName": "Enter a profile name.",
            "profileNameLimit": "Profile names must be 24 characters or fewer.",
            "profileLimitDevice": "DRIFT supports up to eight profiles on this device.",
            "profileNameExists": "A profile with that name already exists.",
            "invalidPlaylistUrl": "Enter a valid HTTP or HTTPS playlist URL.",
            "playlistUrlSaveFailed": "Playlist connected, but DRIFT could not save its URL securely. You may need to enter it again next time.",
            "xmltvSaveFailed": "Playlist connected, but DRIFT could not securely save the XMLTV guide URL.",
            "xtreamDetailsInvalid": "The Xtream connection details are invalid.",
            "invalidXmltvUrl": "Enter a valid HTTP or HTTPS XMLTV guide URL.",
            "noTvgIds": "This playlist has no tvg-id values to match with the guide.",
            "noEpgIds": "This catalogue has no EPG channel IDs.",
            "noMatchingGuide": "The provider returned no matching TV guide entries.",
            "playbackFailedCheck": "Playback failed. Check the stream and your connection.",
            "streamStalled": "The stream stalled. Check your connection or retry playback.",
            "retryingInterrupted": "Connection interrupted. Retrying automatically (%d/%d)…",
            "invalidUtf8Playlist": "The playlist is not valid UTF-8 text.",
            "invalidM3uFile": "The selected file is not a valid UTF-8 M3U playlist.",
            "playlistTooLarge50": "Playlist files must be 50 MB or smaller.",
            "missingLocalFile": "The imported playlist file is missing. Please select it again.",
            "securePlaylistRefFailed": "DRIFT could not securely save the imported playlist reference.",
            "emptyPlaylist": "No playable entries were found in this playlist.",
            "playlistLimit50": "The playlist exceeds the 50 MB import limit.",
            "xtreamInvalidServer": "Enter a valid Xtream server address using HTTP or HTTPS.",
            "xtreamNeedCreds": "Enter your Xtream username and password.",
            "xtreamUnauthorized": "The Xtream server rejected these credentials.",
            "xtreamBadResponse": "The Xtream server returned an unexpected response.",
            "xtreamEmptyLive": "The Xtream account connected, but no live channels were returned.",
            "xtreamEmptyMovies": "The Xtream account connected, but no movies were returned.",
            "xtreamEmptySeries": "The Xtream account connected, but no series were returned.",
            "xtreamEmptyEpisodes": "No playable episodes were returned for this series.",
            "xmltvBadResponse": "The XMLTV server returned an unsuccessful response.",
            "xmltvParseFailed": "The XMLTV feed could not be parsed. Check that the URL points to an XML feed.",
            "xmltvTooLarge": "The XMLTV feed exceeds the 100 MB download limit.",
            "xmltvProgrammeLimit": "The XMLTV feed exceeds the maximum of 250,000 programmes.",
            "playlistNameRequired": "Enter a name for this playlist.",
            "playlistNameTooLong": "Playlist names must be 80 characters or fewer.",
            "playlistNameExists": "A playlist with this name already exists.",
            "playlistLimitEight": "DRIFT supports up to eight saved playlists.",
            "playlistKeepOne": "At least one saved playlist must remain.",
            "playlistNotFound": "The selected playlist could not be found.",
            "playlistSecureSaveFailed": "DRIFT could not securely save the playlist details.",
            "playlistMetadataFailed": "DRIFT could not save the playlist list. Your previous playlists were preserved.",
            "licensingUnregistered": "Not registered",
            "licensingConnect": "Connect to register this installation.",
            "licensingUnconfigured": "Licensing is not configured. Set DRIFT_SUPABASE_URL and DRIFT_SUPABASE_ANON_KEY in the app build environment.",
            "licensingScanQr": "Scan the QR code with your phone. The pairing link expires in ten minutes.",
            "trialActive": "Your seven-day free DRIFT Premium trial is active. No payment is taken during the trial.",
            "premiumActive": "DRIFT Premium active — %@.",
            "freeTier": "This device is currently on the free player tier.",
            "licensingInvalidResponse": "The DRIFT licensing service returned an invalid response.",
            "licensingInvalidUrl": "The DRIFT licensing service URL is invalid.",
            "licensingSecureFailed": "DRIFT could not securely store this device identity or sign-in session.",
            "licensingSecureUnlock": "DRIFT could not access its secure licensing storage. Unlock the device and try again; do not reinstall the app.",
            "licensingSessionUnreadable": "The saved DRIFT licensing session is unreadable. Do not reinstall the app; contact DRIFT support to protect your device licence.",
            "httpsXtreamOnly": "Enter a valid HTTP or HTTPS Xtream server address without embedded credentials or a fragment.",
            "httpsPlaylistOnly": "Enter a valid HTTP or HTTPS playlist URL without embedded credentials or a fragment.",
            "httpsXmltvRequired": "Playlist connected, but the XMLTV guide URL must be a safe HTTP or HTTPS URL.",
            "httpsXmltvOnly": "Enter a valid HTTP or HTTPS XMLTV guide URL.",
            "xmltvNoProgrammes": "Playlist connected, but the XMLTV guide contained no usable programmes.",
            "guideLoadFailed": "Playlist connected, but the TV guide could not be loaded: %@",
            "httpsPlaylistInvalid": "Enter a valid HTTP or HTTPS playlist URL.",
            "backupShown": "Source backup is shown above. Passwords are not included.",
            "pasteBackupFirst": "Paste a valid DRIFT source backup first.",
            "httpsSubtitleOnly": "Enter a valid HTTP or HTTPS subtitle URL.",
            "subtitleUtf8": "The subtitle file is not valid UTF-8.",
            "profileNameRange": "Profile names must be 1–24 characters.",
            "xtreamCredsInvalid": "Xtream credentials could not be saved because the server or credentials are invalid.",
            "xtreamKeychainFailed": "Xtream credentials could not be saved securely to the device Keychain.",
            "guideBadResponse": "The guide server returned an unsuccessful response.",
            "playlistLimit25": "The playlist exceeds the 25 MB import limit.",
            "playlistUtf8": "The playlist is not valid UTF-8.",
            "httpsPlayableEmpty": "No HTTP or HTTPS playable entries were found in this playlist.",
            "xmltvLimit25": "The XMLTV guide exceeds the 25 MB import limit.",
            "xmltvMalformed": "The XMLTV guide is malformed or could not be parsed.",
            "guideLoadFailedMac": "The library loaded, but the XMLTV guide could not be loaded: %@",
            "channelsGuideFailed": "Channels loaded, but the XMLTV guide could not be loaded: %@",
            "invalidM3uMac": "The selected file is not a valid M3U playlist.",
            "playlistEntryLimit": "The playlist exceeds the maximum of %d entries.",
            "programmeLimit": "The XMLTV guide exceeds the programme safety limit.",
            "ok": "OK",
            "kidsHidden": "This item is hidden by Kids Mode.",
            "myPlaylist": "My playlist",
            "playlistFallback": "Playlist",
            "xtreamFallback": "Xtream",
            "playlists": "Playlists",
            "deleteNamedProfile": "Delete %@?",
            "deleteNamedPlaylist": "Delete %@?",
            "skippedInvalid": "Skipped %d invalid entries.",
            "skippedDuplicates": "Skipped %d duplicate streams.",
            "seasonLabel": "Season %@",
            "unnamedChannel": "Channel %d",
            "seasonEpisodeName": "S%@ E%@ · %@",
        ],
        "el": [
            "tagline": "Η ψυχαγωγία σας, οργανωμένη.", "library": "Βιβλιοθήκη", "source": "Πηγή",
            "profile": "Προφίλ", "newProfile": "Νέο όνομα προφίλ", "add": "Προσθήκη", "rename": "Μετονομασία",
            "remove": "Αφαίρεση", "cancel": "Ακύρωση", "save": "Αποθήκευση", "delete": "Διαγραφή",
            "profileLimit": "Έως οκτώ προφίλ σε αυτό το Mac.", "playlistUrlMac": "Διεύθυνση λίστας M3U",
            "load": "Φόρτωση", "importFile": "Εισαγωγή αρχείου M3U…", "forgetLocal": "Διαγραφή τοπικής λίστας",
            "localRemoved": "Η πρόσβαση στην τοπική λίστα αφαιρέθηκε.", "guideUrl": "Διεύθυνση οδηγού XMLTV",
            "connectXtream": "Σύνδεση Xtream", "testing": "Δοκιμή…", "recentSearches": "Πρόσφατες αναζητήσεις",
            "category": "Κατηγορία", "kidsOn": "Παιδική λειτουργία: Ναι", "kidsOff": "Παιδική λειτουργία: Όχι",
            "setKidsPin": "Ορισμός PIN παιδικής λειτουργίας", "backToSeries": "Πίσω στις σειρές",
            "emptyCatalogue": "Δεν υπάρχουν στοιχεία σε αυτόν τον κατάλογο.", "noResults": "Δεν βρέθηκαν αποτελέσματα.",
            "chooseTitle": "Επιλέξτε τίτλο", "fit": "Προσαρμογή", "fill": "Γέμισμα", "fullscreen": "Πλήρης οθόνη",
            "nextEpisode": "Επόμενο επεισόδιο", "off": "Ανενεργό", "player": "Αναπαραγωγή", "backupTitle": "Αντίγραφο πηγών",
            "disableKids": "Απενεργοποίηση παιδικής λειτουργίας", "confirmPin": "Επιβεβαίωση PIN", "savePin": "Αποθήκευση PIN",
            "unlock": "Ξεκλείδωμα", "pinHintSetup": "Δημιουργήστε PIN 6–12 ψηφίων. Θα το χρειαστείτε για να απενεργοποιήσετε την παιδική λειτουργία.",
            "pinHintUnlock": "Εισαγάγετε το PIN παιδικής λειτουργίας για να απενεργοποιήσετε το γονικό φίλτρο.",
            "pinInvalid": "Χρησιμοποιήστε ίδιο PIN 6–12 ψηφίων.",
            "pinSaveFailed": "Δεν ήταν δυνατή η ασφαλής αποθήκευση του PIN. Δοκιμάστε ξανά.", "pinIncorrect": "Λανθασμένο PIN.",
            "loadFailed": "Αδυναμία φόρτωσης λίστας", "unknownError": "Άγνωστο σφάλμα",
            "backupInvalid": "Αυτό το αρχείο δεν είναι έγκυρο αντίγραφο πηγών DRIFT.",
            "backupUnreadable": "Δεν ήταν δυνατή η ανάγνωση αυτού του αντιγράφου πηγών.",
            "backupImported": "Οι πηγές εισήχθησαν. Συμπληρώστε κωδικούς Xtream πριν τη σύνδεση.",
            "profiles": "Προφίλ", "addProfile": "Προσθήκη προφίλ", "renameProfile": "Μετονομασία τρέχοντος προφίλ",
            "deleteProfile": "Διαγραφή τρέχοντος προφίλ", "profileName": "Όνομα προφίλ",
            "create": "Δημιουργία", "done": "Τέλος", "watch": "Παρακολούθηση", "retry": "Επανάληψη αναπαραγωγής",
            "stretch": "Τέντωμα", "all": "Όλα", "allCategories": "Όλες οι κατηγορίες",
            "pasteBackup": "Επικολλήστε JSON αντιγράφου πηγών για εισαγωγή ή ελέγξτε μια εξαγωγή",
            "subtitleUrl": "Διεύθυνση υποτίτλων", "noGuide": "Δεν υπάρχουν δεδομένα προγράμματος",
            "renamePlaylist": "Μετονομασία ενεργής λίστας", "deletePlaylist": "Διαγραφή ενεργής λίστας", "activePlaylist": "Ενεργή λίστα", "activeProfile": "Ενεργό προφίλ", "enableKids": "Ενεργοποίηση παιδικής λειτουργίας", "changeKidsPin": "Αλλαγή PIN παιδικής λειτουργίας", "m3uUrl": "Διεύθυνση M3U", "m3uFile": "Αρχείο M3U", "xtreamCodes": "Xtream Codes", "connecting": "Σύνδεση…", "clear": "Καθαρισμός", "favouritesOnly": "Μόνο αγαπημένα", "contentType": "Τύπος περιεχομένου", "itemsCount": "στοιχεία", "continueSeries": "Συνέχιση σειράς", "seasonEpisode": "Σεζόν %d · Επεισόδιο %d", "watchedPercent": "%d%% προβλήθηκε", "nowPrefix": "ΤΩΡΑ", "nextPrefix": "ΕΠΟΜΕΝΟ", "playerOnlyIos": "Το DRIFT είναι μόνο πρόγραμμα αναπαραγωγής. Προσθέστε μια λίστα M3U που έχετε δικαίωμα να χρησιμοποιείτε.", "createProfile": "Δημιουργία προφίλ", "renameProfileTitle": "Μετονομασία προφίλ", "profileStorageHint": "Τα αγαπημένα και η πρόοδος αποθηκεύονται ξεχωριστά σε αυτή τη συσκευή για κάθε προφίλ.", "chooseProfileName": "Επιλέξτε όνομα για αυτό το προφίλ.", "deleteProfileData": "Διαγραφή προφίλ και τοπικών δεδομένων", "deleteProfileBody": "Αυτό διαγράφει μόνιμα τα αγαπημένα και την πρόοδο αυτού του προφίλ από τη συσκευή. Το προεπιλεγμένο προφίλ δεν διαγράφεται.", "renamePlaylistTitle": "Μετονομασία λίστας", "playlistName": "Όνομα λίστας", "choosePlaylistName": "Επιλέξτε όνομα για αυτή την αποθηκευμένη λίστα.", "deletePlaylistBody": "Αυτό αφαιρεί την αποθηκευμένη πηγή από τη συσκευή. Το εισαγόμενο τοπικό αρχείο διαγράφεται μόνο αν δεν το χρησιμοποιεί άλλη λίστα.", "enterKidsPin": "Εισαγάγετε PIN παιδικής λειτουργίας", "pinKeychainHint": "Δημιουργήστε PIN 6–12 ψηφίων. Αποθηκεύεται ως κατακερματισμός στο Keychain και απαιτείται για απενεργοποίηση.", "kidsStayOn": "Η παιδική λειτουργία μένει ενεργή μέχρι να εισαχθεί το PIN.", "playbackPosition": "Θέση αναπαραγωγής", "rewind10": "Πίσω 10 δευτερόλεπτα", "forward30": "Μπροστά 30 δευτερόλεπτα", "pip": "Εικόνα σε εικόνα", "restartPlayback": "Επανεκκίνηση αναπαραγωγής", "premiumTitle": "DRIFT Premium", "premiumBody": "Η δωρεάν δοκιμή επτά ημερών ξεκινά όταν καταχωριστεί για πρώτη φορά αυτή η συσκευή. Δεν συλλέγει στοιχεία πληρωμής και δεν ανανεώνεται αυτόματα. Το Premium ξεκλειδώνει μόνο το λογισμικό αναπαραγωγής DRIFT· δεν περιλαμβάνει λίστες, κανάλια ή περιεχόμενο ροής.", "deviceId": "DRIFT Device ID", "generatedId": "Αυτό είναι αναγνωριστικό που δημιουργεί το DRIFT, όχι η διεύθυνση MAC Wi-Fi ή Ethernet.", "pleaseWait": "Περιμένετε…", "showQr": "Εμφάνιση QR ενεργοποίησης", "refreshLicence": "Ανανέωση άδειας", "openActivation": "Άνοιγμα επίσημου ιστότοπου ενεργοποίησης", "boundLicence": "Κάθε άδεια συνδέεται μόνιμα με αυτή την εγκατάσταση. Δεν μεταφέρεται σε άλλη συσκευή.", "deviceActivation": "Συσκευή και ενεργοποίηση", "copyDeviceId": "Αντιγραφή Device ID", "shareActivation": "Κοινή χρήση συνδέσμου ενεργοποίησης", "copied": "Αντιγράφηκε", "deviceIdCopied": "Το DRIFT Device ID αντιγράφηκε.", "localUnavailable": "Η αποθηκευμένη τοπική λίστα δεν είναι διαθέσιμη. Εισαγάγετε ξανά το αρχείο.", "localRestored": "Η αποθηκευμένη τοπική λίστα επαναφέρθηκε.", "localRestoreFailed": "Δεν ήταν δυνατή η επαναφορά της τοπικής λίστας", "keychainSaveFailed": "Η πηγή φορτώθηκε, αλλά το Keychain του macOS δεν μπόρεσε να την αποθηκεύσει. Συμπληρώστε ξανά τα στοιχεία την επόμενη φορά.", "sourceRemovedNext": "Η επιλεγμένη πηγή αφαιρέθηκε. Μια άλλη αποθηκευμένη πηγή είναι έτοιμη για σύνδεση.", "sourceRemoved": "Τα αποθηκευμένα στοιχεία παρόχου αφαιρέθηκαν από αυτό το Mac.", "sourceRemoveFailed": "Δεν ήταν δυνατή η αφαίρεση των αποθηκευμένων στοιχείων", "kidsPinRequired": "Ορίστε PIN παιδικής λειτουργίας πριν απενεργοποιήσετε το γονικό φίλτρο.", "playbackFailed": "Η αναπαραγωγή δεν μπόρεσε να συνεχιστεί. Δοκιμάστε άλλη ροή ή ελέγξτε τον πάροχο.", "epgName": "Όνομα EPG", "languageLabel": "Γλώσσα", "country": "Χώρα", "invalidUrl": "Εισαγάγετε έγκυρη διεύθυνση HTTP ή HTTPS χωρίς ενσωματωμένα διαπιστευτήρια.", "badResponse": "Ο διακομιστής επέστρεψε ανεπιτυχή απάντηση.", "tooLarge": "Η λήψη υπερβαίνει το όριο εισαγωγής.", "connectSource": "Σύνδεση πηγής", "playerOnlyTv": "Το DRIFT είναι μόνο πρόγραμμα αναπαραγωγής. Προσθέστε εξουσιοδοτημένη λίστα HTTPS M3U ή λογαριασμό Xtream.", "profilesBody": "Κάθε προφίλ κρατά τα δικά του αγαπημένα, πρόσφατα και θέσεις συνέχισης. Η παιδική λειτουργία κρύβει τίτλους που ο πάροχος χαρακτηρίζει ως ενηλίκων· δεν είναι αρχή αξιολόγησης.", "pinKeychainTv": "Δημιουργήστε PIN 6–12 ψηφίων. Αποθηκεύεται ως κατακερματισμός στο Keychain και απαιτείται για απενεργοποίηση ή έξοδο από παιδικό προφίλ.", "backToSeriesNamed": "Πίσω στις σειρές", "favouritesOn": "Αγαπημένα: Ναι", "favouritesOff": "Αγαπημένα: Όχι", "recentOn": "Πρόσφατα: Ναι", "recentOff": "Πρόσφατα: Όχι", "categoryLabel": "Κατηγορία", "chooseM3uFile": "Επιλογή αρχείου M3U / M3U8", "selectedFile": "Επιλέχθηκε", "connectLive": "Σύνδεση ζωντανής TV", "saveAsNew": "Αποθήκευση ως νέα λίστα (προαιρετικό)", "playlistLimitHint": "Ενημερώστε την ενεργή πηγή ή διαγράψτε μια λίστα για να προσθέσετε άλλη.", "playlistNameHint": "Αφήστε το όνομα κενό για ενημέρωση της ενεργής λίστας ή εισαγάγετε όνομα για νέα λίστα.", "loadingGuide": "Φόρτωση οδηγού TV…", "refreshGuide": "Ανανέωση οδηγού TV", "emptyCatalogueIos": "Δεν υπάρχουν στοιχεία σε αυτόν τον κατάλογο", "noResultsIos": "Δεν βρέθηκαν αποτελέσματα", "connectOrFilter": "Συνδέστε μια πηγή ή αλλάξτε τα φίλτρα.", "trySearch": "Δοκιμάστε άλλη αναζήτηση ή καθαρίστε τα φίλτρα.", "removeFavourite": "Αφαίρεση από αγαπημένα", "addFavourite": "Προσθήκη στα αγαπημένα", "connectPlaylist": "Σύνδεση λίστας", "loadingEpisodes": "Φόρτωση επεισοδίων…", "unableEpisodes": "Αδυναμία φόρτωσης επεισοδίων", "episodes": "Επεισόδια", "provider": "Πάροχος", "catalogue": "Κατάλογος", "continueOn": "Συνέχιση: Ναι", "continueOff": "Συνέχιση: Όχι", "unablePlay": "Αδυναμία αναπαραγωγής ροής",
            "kidsPinUnreadable": "Δεν ήταν δυνατή η ανάγνωση του PIN παιδικής λειτουργίας από το Keychain.",
            "kidsPinRequiredOff": "Ορίστε PIN παιδικής λειτουργίας πριν απενεργοποιήσετε το γονικό φίλτρο.",
            "pinIncorrectKids": "Λανθασμένο PIN παιδικής λειτουργίας.",
            "playlistLimitReached": "Έχουν αποθηκευτεί οκτώ λίστες. Ενημερώστε την ενεργή πηγή ή διαγράψτε μια λίστα.",
            "importedSources": "Εισήχθησαν %d πηγές. Συμπληρώστε κωδικούς Xtream πριν τη σύνδεση.",
            "connectionLive": "Η σύνδεση πέτυχε. Διατίθενται %d ζωντανά κανάλια.",
            "connectionChannels": "Η σύνδεση πέτυχε. Διατίθενται %d κανάλια.",
            "playlistEmptyDownload": "Η λίστα λήφθηκε, αλλά δεν βρέθηκαν κανάλια.",
            "chooseLocalFirst": "Επιλέξτε πρώτα τοπικό αρχείο λίστας.",
            "localReady": "Η τοπική λίστα %@ είναι έτοιμη για φόρτωση.",
            "xtreamSaveFailed": "Συνδέθηκε, αλλά το DRIFT δεν μπόρεσε να αποθηκεύσει όλα τα στοιχεία λογαριασμού.",
            "moviesSaveFailed": "Οι ταινίες φορτώθηκαν, αλλά δεν αποθηκεύτηκαν όλα τα στοιχεία λογαριασμού.",
            "seriesSaveFailed": "Οι σειρές φορτώθηκαν, αλλά δεν αποθηκεύτηκαν όλα τα στοιχεία λογαριασμού.",
            "enterProfileName": "Εισαγάγετε όνομα προφίλ.",
            "profileNameLimit": "Τα ονόματα προφίλ πρέπει να έχουν έως 24 χαρακτήρες.",
            "profileLimitDevice": "Το DRIFT υποστηρίζει έως οκτώ προφίλ σε αυτή τη συσκευή.",
            "profileNameExists": "Υπάρχει ήδη προφίλ με αυτό το όνομα.",
            "invalidPlaylistUrl": "Εισαγάγετε έγκυρη διεύθυνση HTTP ή HTTPS λίστας.",
            "playlistUrlSaveFailed": "Η λίστα συνδέθηκε, αλλά η διεύθυνσή της δεν αποθηκεύτηκε με ασφάλεια.",
            "xmltvSaveFailed": "Η λίστα συνδέθηκε, αλλά η διεύθυνση XMLTV δεν αποθηκεύτηκε με ασφάλεια.",
            "xtreamDetailsInvalid": "Τα στοιχεία σύνδεσης Xtream δεν είναι έγκυρα.",
            "invalidXmltvUrl": "Εισαγάγετε έγκυρη διεύθυνση HTTP ή HTTPS οδηγού XMLTV.",
            "noTvgIds": "Αυτή η λίστα δεν έχει τιμές tvg-id για αντιστοίχιση με τον οδηγό.",
            "noEpgIds": "Αυτός ο κατάλογος δεν έχει αναγνωριστικά καναλιών EPG.",
            "noMatchingGuide": "Ο πάροχος δεν επέστρεψε αντίστοιχες καταχωρίσεις οδηγού.",
            "playbackFailedCheck": "Η αναπαραγωγή απέτυχε. Ελέγξτε τη ροή και τη σύνδεση.",
            "streamStalled": "Η ροή κόλλησε. Ελέγξτε τη σύνδεση ή δοκιμάστε ξανά.",
            "retryingInterrupted": "Η σύνδεση διακόπηκε. Αυτόματη επανάληψη (%d/%d)…",
            "invalidUtf8Playlist": "Η λίστα δεν είναι έγκυρο κείμενο UTF-8.",
            "invalidM3uFile": "Το επιλεγμένο αρχείο δεν είναι έγκυρη λίστα M3U UTF-8.",
            "playlistTooLarge50": "Τα αρχεία λίστας πρέπει να είναι έως 50 MB.",
            "missingLocalFile": "Το εισαγόμενο αρχείο λίστας λείπει. Επιλέξτε το ξανά.",
            "securePlaylistRefFailed": "Το DRIFT δεν μπόρεσε να αποθηκεύσει με ασφάλεια την εισαγόμενη λίστα.",
            "emptyPlaylist": "Δεν βρέθηκαν αναπαραγώγιμα στοιχεία σε αυτή τη λίστα.",
            "playlistLimit50": "Η λίστα υπερβαίνει το όριο εισαγωγής 50 MB.",
            "xtreamInvalidServer": "Εισαγάγετε έγκυρη διεύθυνση διακομιστή Xtream με HTTP ή HTTPS.",
            "xtreamNeedCreds": "Εισαγάγετε όνομα χρήστη και κωδικό Xtream.",
            "xtreamUnauthorized": "Ο διακομιστής Xtream απέρριψε αυτά τα διαπιστευτήρια.",
            "xtreamBadResponse": "Ο διακομιστής Xtream επέστρεψε μη αναμενόμενη απάντηση.",
            "xtreamEmptyLive": "Ο λογαριασμός Xtream συνδέθηκε, αλλά δεν επιστράφηκαν ζωντανά κανάλια.",
            "xtreamEmptyMovies": "Ο λογαριασμός Xtream συνδέθηκε, αλλά δεν επιστράφηκαν ταινίες.",
            "xtreamEmptySeries": "Ο λογαριασμός Xtream συνδέθηκε, αλλά δεν επιστράφηκαν σειρές.",
            "xtreamEmptyEpisodes": "Δεν επιστράφηκαν αναπαραγώγιμα επεισόδια για αυτή τη σειρά.",
            "xmltvBadResponse": "Ο διακομιστής XMLTV επέστρεψε ανεπιτυχή απάντηση.",
            "xmltvParseFailed": "Η ροή XMLTV δεν αναλύθηκε. Ελέγξτε ότι η διεύθυνση δείχνει σε αρχείο XML.",
            "xmltvTooLarge": "Η ροή XMLTV υπερβαίνει το όριο λήψης 100 MB.",
            "xmltvProgrammeLimit": "Η ροή XMLTV υπερβαίνει το μέγιστο των 250.000 προγραμμάτων.",
            "playlistNameRequired": "Εισαγάγετε όνομα για αυτή τη λίστα.",
            "playlistNameTooLong": "Τα ονόματα λιστών πρέπει να έχουν έως 80 χαρακτήρες.",
            "playlistNameExists": "Υπάρχει ήδη λίστα με αυτό το όνομα.",
            "playlistLimitEight": "Το DRIFT υποστηρίζει έως οκτώ αποθηκευμένες λίστες.",
            "playlistKeepOne": "Πρέπει να παραμείνει τουλάχιστον μία αποθηκευμένη λίστα.",
            "playlistNotFound": "Η επιλεγμένη λίστα δεν βρέθηκε.",
            "playlistSecureSaveFailed": "Το DRIFT δεν μπόρεσε να αποθηκεύσει με ασφάλεια τα στοιχεία της λίστας.",
            "playlistMetadataFailed": "Το DRIFT δεν μπόρεσε να αποθηκεύσει τη λίστα. Οι προηγούμενες λίστες διατηρήθηκαν.",
            "licensingUnregistered": "Μη καταχωρισμένο",
            "licensingConnect": "Συνδεθείτε για καταχώριση αυτής της εγκατάστασης.",
            "licensingUnconfigured": "Η αδειοδότηση δεν έχει ρυθμιστεί. Ορίστε DRIFT_SUPABASE_URL και DRIFT_SUPABASE_ANON_KEY.",
            "licensingScanQr": "Σαρώστε τον κωδικό QR με το τηλέφωνο. Ο σύνδεσμος λήγει σε δέκα λεπτά.",
            "trialActive": "Η δωρεάν δοκιμή επτά ημερών DRIFT Premium είναι ενεργή. Δεν γίνεται πληρωμή κατά τη δοκιμή.",
            "premiumActive": "Το DRIFT Premium είναι ενεργό — %@.",
            "freeTier": "Αυτή η συσκευή είναι στο δωρεάν επίπεδο αναπαραγωγής.",
            "licensingInvalidResponse": "Η υπηρεσία αδειοδότησης DRIFT επέστρεψε μη έγκυρη απάντηση.",
            "licensingInvalidUrl": "Η διεύθυνση της υπηρεσίας αδειοδότησης DRIFT δεν είναι έγκυρη.",
            "licensingSecureFailed": "Το DRIFT δεν μπόρεσε να αποθηκεύσει με ασφάλεια την ταυτότητα ή τη συνεδρία.",
            "licensingSecureUnlock": "Το DRIFT δεν μπόρεσε να προσπελάσει την ασφαλή αποθήκευση. Ξεκλειδώστε τη συσκευή και δοκιμάστε ξανά.",
            "licensingSessionUnreadable": "Η αποθηκευμένη συνεδρία αδειοδότησης δεν διαβάζεται. Μην επανεγκαταστήσετε την εφαρμογή.",
            "httpsXtreamOnly": "Εισαγάγετε έγκυρη διεύθυνση HTTP ή HTTPS διακομιστή Xtream χωρίς ενσωματωμένα διαπιστευτήρια.",
            "httpsPlaylistOnly": "Εισαγάγετε έγκυρη διεύθυνση HTTP ή HTTPS λίστας χωρίς ενσωματωμένα διαπιστευτήρια.",
            "httpsXmltvRequired": "Η λίστα συνδέθηκε, αλλά η διεύθυνση XMLTV πρέπει να είναι HTTP ή HTTPS.",
            "httpsXmltvOnly": "Εισαγάγετε έγκυρη διεύθυνση HTTP ή HTTPS οδηγού XMLTV.",
            "xmltvNoProgrammes": "Η λίστα συνδέθηκε, αλλά ο οδηγός XMLTV δεν είχε χρησιμοποιήσιμα προγράμματα.",
            "guideLoadFailed": "Η λίστα συνδέθηκε, αλλά ο οδηγός TV δεν φορτώθηκε: %@",
            "httpsPlaylistInvalid": "Εισαγάγετε έγκυρη διεύθυνση HTTP ή HTTPS λίστας.",
            "backupShown": "Το αντίγραφο πηγών εμφανίζεται παραπάνω. Οι κωδικοί δεν περιλαμβάνονται.",
            "pasteBackupFirst": "Επικολλήστε πρώτα έγκυρο αντίγραφο πηγών DRIFT.",
            "httpsSubtitleOnly": "Εισαγάγετε έγκυρη διεύθυνση HTTP ή HTTPS υποτίτλων.",
            "subtitleUtf8": "Το αρχείο υποτίτλων δεν είναι έγκυρο UTF-8.",
            "profileNameRange": "Τα ονόματα προφίλ πρέπει να έχουν 1–24 χαρακτήρες.",
            "xtreamCredsInvalid": "Τα διαπιστευτήρια Xtream δεν αποθηκεύτηκαν επειδή ο διακομιστής ή τα στοιχεία δεν είναι έγκυρα.",
            "xtreamKeychainFailed": "Τα διαπιστευτήρια Xtream δεν αποθηκεύτηκαν με ασφάλεια στο Keychain.",
            "guideBadResponse": "Ο διακομιστής οδηγού επέστρεψε ανεπιτυχή απάντηση.",
            "playlistLimit25": "Η λίστα υπερβαίνει το όριο εισαγωγής 25 MB.",
            "playlistUtf8": "Η λίστα δεν είναι έγκυρο UTF-8.",
            "httpsPlayableEmpty": "Δεν βρέθηκαν αναπαραγώγιμα στοιχεία HTTP ή HTTPS σε αυτή τη λίστα.",
            "xmltvLimit25": "Ο οδηγός XMLTV υπερβαίνει το όριο εισαγωγής 25 MB.",
            "xmltvMalformed": "Ο οδηγός XMLTV είναι κατεστραμμένος ή δεν αναλύθηκε.",
            "guideLoadFailedMac": "Η βιβλιοθήκη φορτώθηκε, αλλά ο οδηγός XMLTV δεν φορτώθηκε: %@",
            "channelsGuideFailed": "Τα κανάλια φορτώθηκαν, αλλά ο οδηγός XMLTV δεν φορτώθηκε: %@",
            "invalidM3uMac": "Το επιλεγμένο αρχείο δεν είναι έγκυρη λίστα M3U.",
            "playlistEntryLimit": "Η λίστα υπερβαίνει το μέγιστο των %d εγγραφών.",
            "programmeLimit": "Ο οδηγός XMLTV υπερβαίνει το όριο ασφαλείας προγραμμάτων.",
            "ok": "OK",
            "kidsHidden": "Αυτό το στοιχείο κρύβεται από την παιδική λειτουργία.",
            "myPlaylist": "Η λίστα μου",
            "playlistFallback": "Λίστα",
            "xtreamFallback": "Xtream",
            "playlists": "Λίστες",
            "deleteNamedProfile": "Διαγραφή %@;",
            "deleteNamedPlaylist": "Διαγραφή %@;",
            "skippedInvalid": "Παραλείφθηκαν %d μη έγκυρες εγγραφές.",
            "skippedDuplicates": "Παραλείφθηκαν %d διπλές ροές.",
            "seasonLabel": "Σεζόν %@",
            "unnamedChannel": "Κανάλι %d",
            "seasonEpisodeName": "S%@ E%@ · %@",
        ],
        "es": [
            "tagline": "Tu entretenimiento, organizado.", "library": "Biblioteca", "source": "Fuente",
            "profile": "Perfil", "newProfile": "Nuevo nombre de perfil", "add": "Añadir", "rename": "Renombrar",
            "remove": "Quitar", "cancel": "Cancelar", "save": "Guardar", "delete": "Eliminar",
            "profileLimit": "Máximo de ocho perfiles en este Mac.", "playlistUrlMac": "URL de la lista M3U",
            "load": "Cargar", "importFile": "Importar archivo M3U…", "forgetLocal": "Olvidar lista local guardada",
            "localRemoved": "Se eliminó el acceso a la lista local guardada.", "guideUrl": "URL de la guía XMLTV",
            "connectXtream": "Conectar Xtream", "testing": "Probando…", "recentSearches": "Búsquedas recientes",
            "category": "Categoría", "kidsOn": "Modo infantil: Sí", "kidsOff": "Modo infantil: No",
            "setKidsPin": "Establecer PIN infantil", "backToSeries": "Volver a series",
            "emptyCatalogue": "No hay elementos en este catálogo.", "noResults": "No hay resultados.",
            "chooseTitle": "Elige un título", "fit": "Ajustar", "fill": "Rellenar", "fullscreen": "Pantalla completa",
            "nextEpisode": "Siguiente episodio", "off": "Desactivado", "player": "Reproductor", "backupTitle": "Copia de fuentes",
            "disableKids": "Desactivar modo infantil", "confirmPin": "Confirmar PIN", "savePin": "Guardar PIN",
            "unlock": "Desbloquear", "pinHintSetup": "Crea un PIN de 6 a 12 dígitos. Lo necesitarás para desactivar el modo infantil.",
            "pinHintUnlock": "Introduce el PIN infantil para desactivar el filtro parental.",
            "pinInvalid": "Usa un PIN coincidente de 6 a 12 dígitos.",
            "pinSaveFailed": "No se pudo guardar el PIN de forma segura. Inténtalo de nuevo.", "pinIncorrect": "PIN incorrecto.",
            "loadFailed": "No se pudo cargar la lista", "unknownError": "Error desconocido",
            "backupInvalid": "Este archivo no es una copia de fuentes DRIFT válida.",
            "backupUnreadable": "No se pudo leer esta copia de fuentes.",
            "backupImported": "Fuentes importadas. Introduce las contraseñas de Xtream antes de conectar.",
            "profiles": "Perfiles", "addProfile": "Añadir perfil", "renameProfile": "Renombrar perfil actual",
            "deleteProfile": "Eliminar perfil actual", "profileName": "Nombre del perfil",
            "create": "Crear", "done": "Listo", "watch": "Ver", "retry": "Reintentar reproducción",
            "stretch": "Estirar", "all": "Todo", "allCategories": "Todas las categorías",
            "pasteBackup": "Pega el JSON de copia de fuentes para importar o revisa una exportación",
            "subtitleUrl": "URL de subtítulos", "noGuide": "No hay datos de programación",
            "renamePlaylist": "Renombrar lista activa", "deletePlaylist": "Eliminar lista activa", "activePlaylist": "Lista activa", "activeProfile": "Perfil activo", "enableKids": "Activar modo infantil", "changeKidsPin": "Cambiar PIN infantil", "m3uUrl": "URL M3U", "m3uFile": "Archivo M3U", "xtreamCodes": "Xtream Codes", "connecting": "Conectando…", "clear": "Borrar", "favouritesOnly": "Solo favoritos", "contentType": "Tipo de contenido", "itemsCount": "elementos", "continueSeries": "Continuar serie", "seasonEpisode": "Temporada %d · Episodio %d", "watchedPercent": "%d%% visto", "nowPrefix": "AHORA", "nextPrefix": "SIGUIENTE", "playerOnlyIos": "DRIFT es solo un reproductor. Añade una lista M3U que tengas derecho a usar.", "createProfile": "Crear perfil", "renameProfileTitle": "Renombrar perfil", "profileStorageHint": "Los favoritos y el progreso se guardan por separado en este dispositivo para cada perfil.", "chooseProfileName": "Elige un nombre para este perfil.", "deleteProfileData": "Eliminar perfil y sus datos locales", "deleteProfileBody": "Esto elimina de forma permanente los favoritos y el progreso de este perfil. El perfil predeterminado no se puede eliminar.", "renamePlaylistTitle": "Renombrar lista", "playlistName": "Nombre de la lista", "choosePlaylistName": "Elige un nombre para esta lista guardada.", "deletePlaylistBody": "Esto quita la fuente guardada de este dispositivo. El archivo local importado se elimina solo si ninguna otra lista lo usa.", "enterKidsPin": "Introduce el PIN infantil", "pinKeychainHint": "Crea un PIN de 6 a 12 dígitos. Se guarda como hash en el Llavero y es necesario para desactivar el modo infantil.", "kidsStayOn": "El modo infantil permanece activo hasta que se introduce el PIN.", "playbackPosition": "Posición de reproducción", "rewind10": "Retroceder 10 segundos", "forward30": "Avanzar 30 segundos", "pip": "Imagen en imagen", "restartPlayback": "Reiniciar reproducción", "premiumTitle": "DRIFT Premium", "premiumBody": "La prueba gratuita de siete días empieza cuando este dispositivo se registra por primera vez. No recoge datos de pago ni se renueva automáticamente. Premium desbloquea solo el software reproductor DRIFT; no incluye listas, canales ni contenido en streaming.", "deviceId": "DRIFT Device ID", "generatedId": "Este es un identificador generado por DRIFT, no tu dirección MAC de Wi-Fi o Ethernet.", "pleaseWait": "Espera…", "showQr": "Mostrar QR de activación", "refreshLicence": "Actualizar licencia", "openActivation": "Abrir el sitio oficial de activación", "boundLicence": "Cada licencia queda vinculada de forma permanente a esta instalación. No se puede transferir a otro dispositivo.", "deviceActivation": "Dispositivo y activación", "copyDeviceId": "Copiar Device ID", "shareActivation": "Compartir enlace de activación", "copied": "Copiado", "deviceIdCopied": "Se copió el DRIFT Device ID.", "localUnavailable": "La lista local guardada no está disponible. Vuelve a importar el archivo.", "localRestored": "Se restauró la lista local guardada.", "localRestoreFailed": "No se pudo restaurar la lista local guardada", "keychainSaveFailed": "La fuente se cargó, pero el Llavero de macOS no pudo guardarla. Vuelve a introducir los datos la próxima vez.", "sourceRemovedNext": "Se eliminó la fuente seleccionada. Otra fuente guardada está lista para conectar.", "sourceRemoved": "Se eliminaron los datos del proveedor guardados en este Mac.", "sourceRemoveFailed": "No se pudieron eliminar los datos guardados del proveedor", "kidsPinRequired": "Establece un PIN infantil antes de desactivar el filtro parental.", "playbackFailed": "La reproducción no pudo continuar. Prueba otra emisión o revisa tu proveedor.", "epgName": "Nombre EPG", "languageLabel": "Idioma", "country": "País", "invalidUrl": "Introduce una dirección HTTP o HTTPS válida sin credenciales incrustadas.", "badResponse": "El servidor devolvió una respuesta incorrecta.", "tooLarge": "La descarga supera el límite de importación.", "connectSource": "Conectar una fuente", "playerOnlyTv": "DRIFT es solo un reproductor. Añade una lista HTTPS M3U autorizada o una cuenta Xtream.", "profilesBody": "Cada perfil guarda sus propios favoritos, vistos recientemente y posiciones. El modo infantil oculta títulos marcados como adultos por el proveedor; no es una autoridad de clasificación.", "pinKeychainTv": "Crea un PIN de 6 a 12 dígitos. Se guarda como hash en el Llavero y es necesario para desactivar el modo infantil o salir de un perfil infantil.", "backToSeriesNamed": "Volver a series", "favouritesOn": "Favoritos: Sí", "favouritesOff": "Favoritos: No", "recentOn": "Vistos recientemente: Sí", "recentOff": "Vistos recientemente: No", "categoryLabel": "Categoría", "chooseM3uFile": "Elegir archivo M3U / M3U8", "selectedFile": "Seleccionado", "connectLive": "Conectar TV en directo", "saveAsNew": "Guardar como lista nueva (opcional)", "playlistLimitHint": "Actualiza la fuente activa o elimina una lista para añadir otra.", "playlistNameHint": "Deja el nombre en blanco para actualizar la lista activa o escribe un nombre para guardar una nueva.", "loadingGuide": "Cargando guía de TV…", "refreshGuide": "Actualizar guía de TV", "emptyCatalogueIos": "No hay elementos en este catálogo", "noResultsIos": "No hay resultados", "connectOrFilter": "Conecta una fuente o cambia los filtros.", "trySearch": "Prueba otra búsqueda o borra los filtros.", "removeFavourite": "Quitar de favoritos", "addFavourite": "Añadir a favoritos", "connectPlaylist": "Conectar tu lista", "loadingEpisodes": "Cargando episodios…", "unableEpisodes": "No se pudieron cargar los episodios", "episodes": "Episodios", "provider": "Proveedor", "catalogue": "Catálogo", "continueOn": "Continuar viendo: Sí", "continueOff": "Continuar viendo: No", "unablePlay": "No se puede reproducir la emisión",
            "kidsPinUnreadable": "No se pudo leer el PIN infantil del Llavero.",
            "kidsPinRequiredOff": "Establezca un PIN infantil antes de desactivar el filtro parental.",
            "pinIncorrectKids": "PIN infantil incorrecto.",
            "playlistLimitReached": "Hay ocho listas guardadas. Actualice la fuente activa o elimine una lista.",
            "importedSources": "Se importaron %d fuentes. Introduzca las contraseñas de Xtream antes de conectar.",
            "connectionLive": "Conexión correcta. Hay %d canales en directo disponibles.",
            "connectionChannels": "Conexión correcta. Hay %d canales disponibles.",
            "playlistEmptyDownload": "La lista se descargó, pero no se encontraron canales.",
            "chooseLocalFirst": "Elija primero un archivo de lista local.",
            "localReady": "La lista local %@ está lista para cargar.",
            "xtreamSaveFailed": "Conectado, pero DRIFT no pudo guardar de forma segura todos los datos de la cuenta.",
            "moviesSaveFailed": "Películas cargadas, pero no se pudieron guardar todos los datos de la cuenta.",
            "seriesSaveFailed": "Series cargadas, pero no se pudieron guardar todos los datos de la cuenta.",
            "enterProfileName": "Introduzca un nombre de perfil.",
            "profileNameLimit": "Los nombres de perfil deben tener 24 caracteres o menos.",
            "profileLimitDevice": "DRIFT admite hasta ocho perfiles en este dispositivo.",
            "profileNameExists": "Ya existe un perfil con ese nombre.",
            "invalidPlaylistUrl": "Introduzca una URL HTTP o HTTPS de lista válida.",
            "playlistUrlSaveFailed": "Lista conectada, pero no se pudo guardar su URL de forma segura.",
            "xmltvSaveFailed": "Lista conectada, pero no se pudo guardar la URL de la guía XMLTV.",
            "xtreamDetailsInvalid": "Los datos de conexión de Xtream no son válidos.",
            "invalidXmltvUrl": "Introduzca una URL HTTP o HTTPS de guía XMLTV válida.",
            "noTvgIds": "Esta lista no tiene valores tvg-id para coincidir con la guía.",
            "noEpgIds": "Este catálogo no tiene identificadores de canal EPG.",
            "noMatchingGuide": "El proveedor no devolvió entradas de guía coincidentes.",
            "playbackFailedCheck": "La reproducción falló. Compruebe la emisión y la conexión.",
            "streamStalled": "La emisión se detuvo. Compruebe la conexión o reintente.",
            "retryingInterrupted": "Conexión interrumpida. Reintentando automáticamente (%d/%d)…",
            "invalidUtf8Playlist": "La lista no es texto UTF-8 válido.",
            "invalidM3uFile": "El archivo seleccionado no es una lista M3U UTF-8 válida.",
            "playlistTooLarge50": "Los archivos de lista deben tener 50 MB o menos.",
            "missingLocalFile": "Falta el archivo de lista importado. Selecciónelo de nuevo.",
            "securePlaylistRefFailed": "DRIFT no pudo guardar de forma segura la referencia de la lista importada.",
            "emptyPlaylist": "No se encontraron entradas reproducibles en esta lista.",
            "playlistLimit50": "La lista supera el límite de importación de 50 MB.",
            "xtreamInvalidServer": "Introduzca una dirección de servidor Xtream válida con HTTP o HTTPS.",
            "xtreamNeedCreds": "Introduzca el usuario y la contraseña de Xtream.",
            "xtreamUnauthorized": "El servidor Xtream rechazó estas credenciales.",
            "xtreamBadResponse": "El servidor Xtream devolvió una respuesta inesperada.",
            "xtreamEmptyLive": "La cuenta Xtream se conectó, pero no devolvió canales en directo.",
            "xtreamEmptyMovies": "La cuenta Xtream se conectó, pero no devolvió películas.",
            "xtreamEmptySeries": "La cuenta Xtream se conectó, pero no devolvió series.",
            "xtreamEmptyEpisodes": "No se devolvieron episodios reproducibles para esta serie.",
            "xmltvBadResponse": "El servidor XMLTV devolvió una respuesta incorrecta.",
            "xmltvParseFailed": "No se pudo analizar la fuente XMLTV. Compruebe que la URL apunta a un XML.",
            "xmltvTooLarge": "La fuente XMLTV supera el límite de descarga de 100 MB.",
            "xmltvProgrammeLimit": "La fuente XMLTV supera el máximo de 250.000 programas.",
            "playlistNameRequired": "Introduzca un nombre para esta lista.",
            "playlistNameTooLong": "Los nombres de lista deben tener 80 caracteres o menos.",
            "playlistNameExists": "Ya existe una lista con este nombre.",
            "playlistLimitEight": "DRIFT admite hasta ocho listas guardadas.",
            "playlistKeepOne": "Debe quedar al menos una lista guardada.",
            "playlistNotFound": "No se encontró la lista seleccionada.",
            "playlistSecureSaveFailed": "DRIFT no pudo guardar de forma segura los datos de la lista.",
            "playlistMetadataFailed": "DRIFT no pudo guardar la lista de listas. Se conservaron las anteriores.",
            "licensingUnregistered": "Sin registrar",
            "licensingConnect": "Conéctese para registrar esta instalación.",
            "licensingUnconfigured": "La licencia no está configurada. Defina DRIFT_SUPABASE_URL y DRIFT_SUPABASE_ANON_KEY.",
            "licensingScanQr": "Escanee el código QR con el teléfono. El enlace caduca en diez minutos.",
            "trialActive": "La prueba gratuita de siete días de DRIFT Premium está activa. No se cobra durante la prueba.",
            "premiumActive": "DRIFT Premium activo — %@.",
            "freeTier": "Este dispositivo está en el nivel gratuito del reproductor.",
            "licensingInvalidResponse": "El servicio de licencias de DRIFT devolvió una respuesta no válida.",
            "licensingInvalidUrl": "La URL del servicio de licencias de DRIFT no es válida.",
            "licensingSecureFailed": "DRIFT no pudo guardar de forma segura la identidad o la sesión.",
            "licensingSecureUnlock": "DRIFT no pudo acceder al almacenamiento seguro. Desbloquee el dispositivo e inténtelo de nuevo.",
            "licensingSessionUnreadable": "La sesión de licencia guardada no se puede leer. No reinstale la aplicación.",
            "httpsXtreamOnly": "Introduzca una dirección HTTP o HTTPS válida del servidor Xtream sin credenciales incrustadas.",
            "httpsPlaylistOnly": "Introduzca una URL HTTP o HTTPS de lista válida sin credenciales incrustadas.",
            "httpsXmltvRequired": "Lista conectada, pero la URL XMLTV debe ser HTTP o HTTPS segura.",
            "httpsXmltvOnly": "Introduzca una URL HTTP o HTTPS de guía XMLTV válida.",
            "xmltvNoProgrammes": "Lista conectada, pero la guía XMLTV no tenía programas utilizables.",
            "guideLoadFailed": "Lista conectada, pero no se pudo cargar la guía de TV: %@",
            "httpsPlaylistInvalid": "Introduzca una URL HTTP o HTTPS de lista válida.",
            "backupShown": "La copia de fuentes se muestra arriba. Las contraseñas no se incluyen.",
            "pasteBackupFirst": "Pegue primero una copia de fuentes DRIFT válida.",
            "httpsSubtitleOnly": "Introduzca una URL HTTP o HTTPS de subtítulos válida.",
            "subtitleUtf8": "El archivo de subtítulos no es UTF-8 válido.",
            "profileNameRange": "Los nombres de perfil deben tener entre 1 y 24 caracteres.",
            "xtreamCredsInvalid": "No se pudieron guardar las credenciales de Xtream porque el servidor o los datos no son válidos.",
            "xtreamKeychainFailed": "No se pudieron guardar de forma segura las credenciales de Xtream en el Llavero.",
            "guideBadResponse": "El servidor de la guía devolvió una respuesta incorrecta.",
            "playlistLimit25": "La lista supera el límite de importación de 25 MB.",
            "playlistUtf8": "La lista no es UTF-8 válido.",
            "httpsPlayableEmpty": "No se encontraron entradas HTTP o HTTPS reproducibles en esta lista.",
            "xmltvLimit25": "La guía XMLTV supera el límite de importación de 25 MB.",
            "xmltvMalformed": "La guía XMLTV está mal formada o no se pudo analizar.",
            "guideLoadFailedMac": "La biblioteca se cargó, pero no se pudo cargar la guía XMLTV: %@",
            "channelsGuideFailed": "Los canales se cargaron, pero no se pudo cargar la guía XMLTV: %@",
            "invalidM3uMac": "El archivo seleccionado no es una lista M3U válida.",
            "playlistEntryLimit": "La lista supera el máximo de %d entradas.",
            "programmeLimit": "La guía XMLTV supera el límite de seguridad de programas.",
            "ok": "OK",
            "kidsHidden": "Este elemento está oculto por el modo infantil.",
            "myPlaylist": "Mi lista",
            "playlistFallback": "Lista",
            "xtreamFallback": "Xtream",
            "playlists": "Listas",
            "deleteNamedProfile": "¿Eliminar %@?",
            "deleteNamedPlaylist": "¿Eliminar %@?",
            "skippedInvalid": "Se omitieron %d entradas no válidas.",
            "skippedDuplicates": "Se omitieron %d emisiones duplicadas.",
            "seasonLabel": "Temporada %@",
            "unnamedChannel": "Canal %d",
            "seasonEpisodeName": "T%@ E%@ · %@",
        ],
        "fr": [
            "tagline": "Vos divertissements, organisés.", "library": "Bibliothèque", "source": "Source",
            "profile": "Profil", "newProfile": "Nouveau nom de profil", "add": "Ajouter", "rename": "Renommer",
            "remove": "Retirer", "cancel": "Annuler", "save": "Enregistrer", "delete": "Supprimer",
            "profileLimit": "Maximum de huit profils sur ce Mac.", "playlistUrlMac": "URL de la liste M3U",
            "load": "Charger", "importFile": "Importer un fichier M3U…", "forgetLocal": "Oublier la liste locale enregistrée",
            "localRemoved": "L’accès à la liste locale enregistrée a été retiré.", "guideUrl": "URL du guide XMLTV",
            "connectXtream": "Connecter Xtream", "testing": "Test…", "recentSearches": "Recherches récentes",
            "category": "Catégorie", "kidsOn": "Mode enfants : Oui", "kidsOff": "Mode enfants : Non",
            "setKidsPin": "Définir le PIN enfants", "backToSeries": "Retour aux séries",
            "emptyCatalogue": "Aucun élément dans ce catalogue.", "noResults": "Aucun résultat.",
            "chooseTitle": "Choisissez un titre", "fit": "Ajuster", "fill": "Remplir", "fullscreen": "Plein écran",
            "nextEpisode": "Épisode suivant", "off": "Désactivé", "player": "Lecteur", "backupTitle": "Sauvegarde des sources",
            "disableKids": "Désactiver le mode enfants", "confirmPin": "Confirmer le PIN", "savePin": "Enregistrer le PIN",
            "unlock": "Déverrouiller", "pinHintSetup": "Créez un PIN de 6 à 12 chiffres. Vous en aurez besoin pour désactiver le mode enfants.",
            "pinHintUnlock": "Saisissez le PIN enfants pour désactiver le filtre parental.",
            "pinInvalid": "Utilisez un PIN identique de 6 à 12 chiffres.",
            "pinSaveFailed": "Impossible d’enregistrer le PIN de façon sécurisée. Réessayez.", "pinIncorrect": "PIN incorrect.",
            "loadFailed": "Impossible de charger la liste", "unknownError": "Erreur inconnue",
            "backupInvalid": "Ce fichier n’est pas une sauvegarde de sources DRIFT valide.",
            "backupUnreadable": "Impossible de lire cette sauvegarde de sources.",
            "backupImported": "Sources importées. Saisissez les mots de passe Xtream avant de vous connecter.",
            "profiles": "Profils", "addProfile": "Ajouter un profil", "renameProfile": "Renommer le profil actuel",
            "deleteProfile": "Supprimer le profil actuel", "profileName": "Nom du profil",
            "create": "Créer", "done": "OK", "watch": "Regarder", "retry": "Réessayer la lecture",
            "stretch": "Étirer", "all": "Tout", "allCategories": "Toutes les catégories",
            "pasteBackup": "Collez le JSON de sauvegarde des sources pour importer, ou vérifiez un export",
            "subtitleUrl": "URL des sous-titres", "noGuide": "Aucune donnée de programme",
            "renamePlaylist": "Renommer la liste active", "deletePlaylist": "Supprimer la liste active", "activePlaylist": "Liste active", "activeProfile": "Profil actif", "enableKids": "Activer le mode enfants", "changeKidsPin": "Modifier le PIN enfants", "m3uUrl": "URL M3U", "m3uFile": "Fichier M3U", "xtreamCodes": "Xtream Codes", "connecting": "Connexion…", "clear": "Effacer", "favouritesOnly": "Favoris uniquement", "contentType": "Type de contenu", "itemsCount": "éléments", "continueSeries": "Reprendre la série", "seasonEpisode": "Saison %d · Épisode %d", "watchedPercent": "%d%% visionné", "nowPrefix": "MAINTENANT", "nextPrefix": "SUIVANT", "playerOnlyIos": "DRIFT est uniquement un lecteur. Ajoutez une liste M3U que vous êtes autorisé à utiliser.", "createProfile": "Créer un profil", "renameProfileTitle": "Renommer le profil", "profileStorageHint": "Les favoris et la progression sont stockés séparément sur cet appareil pour chaque profil.", "chooseProfileName": "Choisissez un nom pour ce profil.", "deleteProfileData": "Supprimer le profil et ses données locales", "deleteProfileBody": "Cela supprime définitivement les favoris et la progression de ce profil. Le profil par défaut ne peut pas être supprimé.", "renamePlaylistTitle": "Renommer la liste", "playlistName": "Nom de la liste", "choosePlaylistName": "Choisissez un nom pour cette liste enregistrée.", "deletePlaylistBody": "Cela retire la source enregistrée de cet appareil. Le fichier local importé n’est supprimé que si aucune autre liste ne l’utilise.", "enterKidsPin": "Saisir le PIN enfants", "pinKeychainHint": "Créez un PIN de 6 à 12 chiffres. Il est stocké sous forme de hash dans le trousseau et est requis pour désactiver le mode enfants.", "kidsStayOn": "Le mode enfants reste actif jusqu’à la saisie du PIN.", "playbackPosition": "Position de lecture", "rewind10": "Reculer de 10 secondes", "forward30": "Avancer de 30 secondes", "pip": "Image dans l’image", "restartPlayback": "Recommencer la lecture", "premiumTitle": "DRIFT Premium", "premiumBody": "L’essai gratuit de sept jours commence lors du premier enregistrement de cet appareil. Il ne collecte pas de données de paiement et ne se renouvelle pas automatiquement. Premium débloque uniquement le logiciel lecteur DRIFT ; il n’inclut pas de listes, de chaînes ni de contenu en streaming.", "deviceId": "DRIFT Device ID", "generatedId": "Il s’agit d’un identifiant généré par DRIFT, pas de votre adresse MAC Wi-Fi ou Ethernet.", "pleaseWait": "Veuillez patienter…", "showQr": "Afficher le QR d’activation", "refreshLicence": "Actualiser la licence", "openActivation": "Ouvrir le site officiel d’activation", "boundLicence": "Chaque licence est liée de façon permanente à cette installation. Elle ne peut pas être transférée vers un autre appareil.", "deviceActivation": "Appareil et activation", "copyDeviceId": "Copier le Device ID", "shareActivation": "Partager le lien d’activation", "copied": "Copié", "deviceIdCopied": "Le DRIFT Device ID a été copié.", "localUnavailable": "La liste locale enregistrée est indisponible. Réimportez le fichier.", "localRestored": "Liste locale enregistrée restaurée.", "localRestoreFailed": "Impossible de restaurer la liste locale enregistrée", "keychainSaveFailed": "La source a été chargée, mais le trousseau macOS n’a pas pu l’enregistrer. Saisissez à nouveau les informations la prochaine fois.", "sourceRemovedNext": "La source sélectionnée a été retirée. Une autre source enregistrée est prête à être connectée.", "sourceRemoved": "Les informations fournisseur enregistrées ont été retirées de ce Mac.", "sourceRemoveFailed": "Impossible de retirer les informations fournisseur enregistrées", "kidsPinRequired": "Définissez un PIN enfants avant de désactiver le filtre parental.", "playbackFailed": "La lecture n’a pas pu continuer. Essayez un autre flux ou vérifiez votre fournisseur.", "epgName": "Nom EPG", "languageLabel": "Langue", "country": "Pays", "invalidUrl": "Saisissez une adresse HTTP ou HTTPS valide sans identifiants intégrés.", "badResponse": "Le serveur a renvoyé une réponse en échec.", "tooLarge": "Le téléchargement dépasse la limite d’import.", "connectSource": "Connecter une source", "playerOnlyTv": "DRIFT est uniquement un lecteur. Ajoutez une liste HTTPS M3U autorisée ou un compte Xtream.", "profilesBody": "Chaque profil conserve ses favoris, éléments récents et positions. Le mode enfants masque les titres marqués adultes par le fournisseur ; ce n’est pas une autorité de classification.", "pinKeychainTv": "Créez un PIN de 6 à 12 chiffres. Il est stocké sous forme de hash dans le trousseau et est requis pour désactiver le mode enfants ou quitter un profil enfants.", "backToSeriesNamed": "Retour aux séries", "favouritesOn": "Favoris : Oui", "favouritesOff": "Favoris : Non", "recentOn": "Vus récemment : Oui", "recentOff": "Vus récemment : Non", "categoryLabel": "Catégorie", "chooseM3uFile": "Choisir un fichier M3U / M3U8", "selectedFile": "Sélectionné", "connectLive": "Connecter la TV en direct", "saveAsNew": "Enregistrer comme nouvelle liste (facultatif)", "playlistLimitHint": "Mettez à jour la source active ou supprimez une liste pour en ajouter une autre.", "playlistNameHint": "Laissez le nom vide pour mettre à jour la liste active, ou saisissez un nom pour en enregistrer une nouvelle.", "loadingGuide": "Chargement du guide TV…", "refreshGuide": "Actualiser le guide TV", "emptyCatalogueIos": "Aucun élément dans ce catalogue", "noResultsIos": "Aucun résultat", "connectOrFilter": "Connectez une source ou modifiez les filtres.", "trySearch": "Essayez une autre recherche ou effacez les filtres.", "removeFavourite": "Retirer des favoris", "addFavourite": "Ajouter aux favoris", "connectPlaylist": "Connecter votre liste", "loadingEpisodes": "Chargement des épisodes…", "unableEpisodes": "Impossible de charger les épisodes", "episodes": "Épisodes", "provider": "Fournisseur", "catalogue": "Catalogue", "continueOn": "Reprendre : Oui", "continueOff": "Reprendre : Non", "unablePlay": "Impossible de lire le flux",
            "kidsPinUnreadable": "Impossible de lire le PIN enfants depuis le trousseau.",
            "kidsPinRequiredOff": "Définissez un PIN enfants avant de désactiver le filtre parental.",
            "pinIncorrectKids": "PIN enfants incorrect.",
            "playlistLimitReached": "Huit listes sont enregistrées. Mettez à jour la source active ou supprimez une liste.",
            "importedSources": "%d sources importées. Saisissez les mots de passe Xtream avant de vous connecter.",
            "connectionLive": "Connexion réussie. %d chaînes en direct sont disponibles.",
            "connectionChannels": "Connexion réussie. %d chaînes sont disponibles.",
            "playlistEmptyDownload": "La liste a été téléchargée, mais aucune chaîne n’a été trouvée.",
            "chooseLocalFirst": "Choisissez d’abord un fichier de liste local.",
            "localReady": "La liste locale %@ est prête à être chargée.",
            "xtreamSaveFailed": "Connecté, mais DRIFT n’a pas pu enregistrer tous les détails du compte.",
            "moviesSaveFailed": "Films chargés, mais tous les détails du compte n’ont pas pu être enregistrés.",
            "seriesSaveFailed": "Séries chargées, mais tous les détails du compte n’ont pas pu être enregistrés.",
            "enterProfileName": "Saisissez un nom de profil.",
            "profileNameLimit": "Les noms de profil doivent contenir 24 caractères ou moins.",
            "profileLimitDevice": "DRIFT prend en charge jusqu’à huit profils sur cet appareil.",
            "profileNameExists": "Un profil portant ce nom existe déjà.",
            "invalidPlaylistUrl": "Saisissez une URL HTTP ou HTTPS de liste valide.",
            "playlistUrlSaveFailed": "Liste connectée, mais son URL n’a pas pu être enregistrée de façon sécurisée.",
            "xmltvSaveFailed": "Liste connectée, mais l’URL du guide XMLTV n’a pas pu être enregistrée.",
            "xtreamDetailsInvalid": "Les informations de connexion Xtream ne sont pas valides.",
            "invalidXmltvUrl": "Saisissez une URL HTTP ou HTTPS de guide XMLTV valide.",
            "noTvgIds": "Cette liste n’a pas de valeurs tvg-id à associer au guide.",
            "noEpgIds": "Ce catalogue n’a pas d’identifiants de chaîne EPG.",
            "noMatchingGuide": "Le fournisseur n’a renvoyé aucune entrée de guide correspondante.",
            "playbackFailedCheck": "La lecture a échoué. Vérifiez le flux et votre connexion.",
            "streamStalled": "Le flux s’est interrompu. Vérifiez la connexion ou réessayez.",
            "retryingInterrupted": "Connexion interrompue. Nouvelle tentative automatique (%d/%d)…",
            "invalidUtf8Playlist": "La liste n’est pas un texte UTF-8 valide.",
            "invalidM3uFile": "Le fichier sélectionné n’est pas une liste M3U UTF-8 valide.",
            "playlistTooLarge50": "Les fichiers de liste doivent faire 50 Mo ou moins.",
            "missingLocalFile": "Le fichier de liste importé est manquant. Sélectionnez-le à nouveau.",
            "securePlaylistRefFailed": "DRIFT n’a pas pu enregistrer de façon sécurisée la référence de la liste importée.",
            "emptyPlaylist": "Aucune entrée lisible n’a été trouvée dans cette liste.",
            "playlistLimit50": "La liste dépasse la limite d’import de 50 Mo.",
            "xtreamInvalidServer": "Saisissez une adresse de serveur Xtream valide en HTTP ou HTTPS.",
            "xtreamNeedCreds": "Saisissez l’identifiant et le mot de passe Xtream.",
            "xtreamUnauthorized": "Le serveur Xtream a rejeté ces identifiants.",
            "xtreamBadResponse": "Le serveur Xtream a renvoyé une réponse inattendue.",
            "xtreamEmptyLive": "Le compte Xtream s’est connecté, mais aucune chaîne en direct n’a été renvoyée.",
            "xtreamEmptyMovies": "Le compte Xtream s’est connecté, mais aucun film n’a été renvoyé.",
            "xtreamEmptySeries": "Le compte Xtream s’est connecté, mais aucune série n’a été renvoyée.",
            "xtreamEmptyEpisodes": "Aucun épisode lisible n’a été renvoyé pour cette série.",
            "xmltvBadResponse": "Le serveur XMLTV a renvoyé une réponse en échec.",
            "xmltvParseFailed": "Le flux XMLTV n’a pas pu être analysé. Vérifiez que l’URL pointe vers un XML.",
            "xmltvTooLarge": "Le flux XMLTV dépasse la limite de téléchargement de 100 Mo.",
            "xmltvProgrammeLimit": "Le flux XMLTV dépasse le maximum de 250 000 programmes.",
            "playlistNameRequired": "Saisissez un nom pour cette liste.",
            "playlistNameTooLong": "Les noms de liste doivent contenir 80 caractères ou moins.",
            "playlistNameExists": "Une liste portant ce nom existe déjà.",
            "playlistLimitEight": "DRIFT prend en charge jusqu’à huit listes enregistrées.",
            "playlistKeepOne": "Au moins une liste enregistrée doit rester.",
            "playlistNotFound": "La liste sélectionnée est introuvable.",
            "playlistSecureSaveFailed": "DRIFT n’a pas pu enregistrer de façon sécurisée les détails de la liste.",
            "playlistMetadataFailed": "DRIFT n’a pas pu enregistrer la liste des listes. Les listes précédentes ont été conservées.",
            "licensingUnregistered": "Non enregistré",
            "licensingConnect": "Connectez-vous pour enregistrer cette installation.",
            "licensingUnconfigured": "La licence n’est pas configurée. Définissez DRIFT_SUPABASE_URL et DRIFT_SUPABASE_ANON_KEY.",
            "licensingScanQr": "Scannez le QR code avec votre téléphone. Le lien expire dans dix minutes.",
            "trialActive": "L’essai gratuit de sept jours DRIFT Premium est actif. Aucun paiement n’est prélevé pendant l’essai.",
            "premiumActive": "DRIFT Premium actif — %@.",
            "freeTier": "Cet appareil est actuellement sur l’offre gratuite du lecteur.",
            "licensingInvalidResponse": "Le service de licence DRIFT a renvoyé une réponse non valide.",
            "licensingInvalidUrl": "L’URL du service de licence DRIFT n’est pas valide.",
            "licensingSecureFailed": "DRIFT n’a pas pu enregistrer de façon sécurisée l’identité ou la session.",
            "licensingSecureUnlock": "DRIFT n’a pas pu accéder au stockage sécurisé. Déverrouillez l’appareil et réessayez.",
            "licensingSessionUnreadable": "La session de licence enregistrée est illisible. Ne réinstallez pas l’application.",
            "httpsXtreamOnly": "Saisissez une adresse HTTP ou HTTPS valide du serveur Xtream sans identifiants intégrés.",
            "httpsPlaylistOnly": "Saisissez une URL HTTP ou HTTPS de liste valide sans identifiants intégrés.",
            "httpsXmltvRequired": "Liste connectée, mais l’URL XMLTV doit être un HTTP ou HTTPS sûr.",
            "httpsXmltvOnly": "Saisissez une URL HTTP ou HTTPS de guide XMLTV valide.",
            "xmltvNoProgrammes": "Liste connectée, mais le guide XMLTV ne contenait aucun programme utilisable.",
            "guideLoadFailed": "Liste connectée, mais le guide TV n’a pas pu être chargé : %@",
            "httpsPlaylistInvalid": "Saisissez une URL HTTP ou HTTPS de liste valide.",
            "backupShown": "La sauvegarde des sources est affichée ci-dessus. Les mots de passe ne sont pas inclus.",
            "pasteBackupFirst": "Collez d’abord une sauvegarde de sources DRIFT valide.",
            "httpsSubtitleOnly": "Saisissez une URL HTTP ou HTTPS de sous-titres valide.",
            "subtitleUtf8": "Le fichier de sous-titres n’est pas un UTF-8 valide.",
            "profileNameRange": "Les noms de profil doivent contenir 1 à 24 caractères.",
            "xtreamCredsInvalid": "Les identifiants Xtream n’ont pas pu être enregistrés car le serveur ou les identifiants sont invalides.",
            "xtreamKeychainFailed": "Les identifiants Xtream n’ont pas pu être enregistrés de façon sécurisée dans le trousseau.",
            "guideBadResponse": "Le serveur du guide a renvoyé une réponse en échec.",
            "playlistLimit25": "La liste dépasse la limite d’import de 25 Mo.",
            "playlistUtf8": "La liste n’est pas un UTF-8 valide.",
            "httpsPlayableEmpty": "Aucune entrée HTTP ou HTTPS lisible n’a été trouvée dans cette liste.",
            "xmltvLimit25": "Le guide XMLTV dépasse la limite d’import de 25 Mo.",
            "xmltvMalformed": "Le guide XMLTV est mal formé ou n’a pas pu être analysé.",
            "guideLoadFailedMac": "La bibliothèque a été chargée, mais le guide XMLTV n’a pas pu être chargé : %@",
            "channelsGuideFailed": "Les chaînes ont été chargées, mais le guide XMLTV n’a pas pu être chargé : %@",
            "invalidM3uMac": "Le fichier sélectionné n’est pas une liste M3U valide.",
            "playlistEntryLimit": "La liste dépasse le maximum de %d entrées.",
            "programmeLimit": "Le guide XMLTV dépasse la limite de sécurité des programmes.",
            "ok": "OK",
            "kidsHidden": "Cet élément est masqué par le mode enfants.",
            "myPlaylist": "Ma liste",
            "playlistFallback": "Liste",
            "xtreamFallback": "Xtream",
            "playlists": "Listes",
            "deleteNamedProfile": "Supprimer %@ ?",
            "deleteNamedPlaylist": "Supprimer %@ ?",
            "skippedInvalid": "%d entrées non valides ignorées.",
            "skippedDuplicates": "%d flux en double ignorés.",
            "seasonLabel": "Saison %@",
            "unnamedChannel": "Chaîne %d",
            "seasonEpisodeName": "S%@ E%@ · %@",
        ],
        "de": [
            "tagline": "Ihre Unterhaltung, organisiert.", "library": "Bibliothek", "source": "Quelle",
            "profile": "Profil", "newProfile": "Neuer Profilname", "add": "Hinzufügen", "rename": "Umbenennen",
            "remove": "Entfernen", "cancel": "Abbrechen", "save": "Speichern", "delete": "Löschen",
            "profileLimit": "Höchstens acht Profile auf diesem Mac.", "playlistUrlMac": "M3U-Playlist-URL",
            "load": "Laden", "importFile": "M3U-Datei importieren…", "forgetLocal": "Gespeicherte lokale Liste vergessen",
            "localRemoved": "Zugriff auf die gespeicherte lokale Liste entfernt.", "guideUrl": "XMLTV-Guide-URL",
            "connectXtream": "Xtream verbinden", "testing": "Testen…", "recentSearches": "Letzte Suchen",
            "category": "Kategorie", "kidsOn": "Kindermodus: Ein", "kidsOff": "Kindermodus: Aus",
            "setKidsPin": "Kindermodus-PIN festlegen", "backToSeries": "Zurück zu Serien",
            "emptyCatalogue": "Keine Einträge in diesem Katalog.", "noResults": "Keine Treffer.",
            "chooseTitle": "Titel wählen", "fit": "Einpassen", "fill": "Füllen", "fullscreen": "Vollbild",
            "nextEpisode": "Nächste Episode", "off": "Aus", "player": "Player", "backupTitle": "Quellen-Sicherung",
            "disableKids": "Kindermodus deaktivieren", "confirmPin": "PIN bestätigen", "savePin": "PIN speichern",
            "unlock": "Entsperren", "pinHintSetup": "Erstellen Sie eine 6–12-stellige PIN. Sie benötigen sie, um den Kindermodus auszuschalten.",
            "pinHintUnlock": "Geben Sie die Kindermodus-PIN ein, um den Jugendschutzfilter auszuschalten.",
            "pinInvalid": "Verwenden Sie eine übereinstimmende PIN mit 6–12 Ziffern.",
            "pinSaveFailed": "Die PIN konnte nicht sicher gespeichert werden. Versuchen Sie es erneut.", "pinIncorrect": "Falsche PIN.",
            "loadFailed": "Liste konnte nicht geladen werden", "unknownError": "Unbekannter Fehler",
            "backupInvalid": "Diese Datei ist keine gültige DRIFT-Quellen-Sicherung.",
            "backupUnreadable": "Diese Quellen-Sicherung konnte nicht gelesen werden.",
            "backupImported": "Quellen importiert. Geben Sie Xtream-Passwörter vor dem Verbinden ein.",
            "profiles": "Profile", "addProfile": "Profil hinzufügen", "renameProfile": "Aktuelles Profil umbenennen",
            "deleteProfile": "Aktuelles Profil löschen", "profileName": "Profilname",
            "create": "Erstellen", "done": "Fertig", "watch": "Ansehen", "retry": "Wiedergabe erneut versuchen",
            "stretch": "Strecken", "all": "Alle", "allCategories": "Alle Kategorien",
            "pasteBackup": "Quellen-Sicherungs-JSON zum Importieren einfügen oder einen Export prüfen",
            "subtitleUrl": "Untertitel-URL", "noGuide": "Keine Programmdaten",
            "renamePlaylist": "Aktive Liste umbenennen", "deletePlaylist": "Aktive Liste löschen", "activePlaylist": "Aktive Liste", "activeProfile": "Aktives Profil", "enableKids": "Kindermodus aktivieren", "changeKidsPin": "Kindermodus-PIN ändern", "m3uUrl": "M3U-URL", "m3uFile": "M3U-Datei", "xtreamCodes": "Xtream Codes", "connecting": "Verbinden…", "clear": "Leeren", "favouritesOnly": "Nur Favoriten", "contentType": "Inhaltstyp", "itemsCount": "Einträge", "continueSeries": "Serie fortsetzen", "seasonEpisode": "Staffel %d · Episode %d", "watchedPercent": "%d%% gesehen", "nowPrefix": "JETZT", "nextPrefix": "ALS NÄCHSTES", "playerOnlyIos": "DRIFT ist nur ein Player. Fügen Sie eine M3U-Liste hinzu, die Sie verwenden dürfen.", "createProfile": "Profil erstellen", "renameProfileTitle": "Profil umbenennen", "profileStorageHint": "Favoriten und Fortschritt werden auf diesem Gerät für jedes Profil getrennt gespeichert.", "chooseProfileName": "Wählen Sie einen Namen für dieses Profil.", "deleteProfileData": "Profil und lokale Daten löschen", "deleteProfileBody": "Dadurch werden Favoriten und Fortschritt dieses Profils dauerhaft gelöscht. Das Standardprofil kann nicht gelöscht werden.", "renamePlaylistTitle": "Liste umbenennen", "playlistName": "Listenname", "choosePlaylistName": "Wählen Sie einen Namen für diese gespeicherte Liste.", "deletePlaylistBody": "Dadurch wird die gespeicherte Quelle von diesem Gerät entfernt. Die importierte lokale Datei wird nur gelöscht, wenn keine andere Liste sie verwendet.", "enterKidsPin": "Kindermodus-PIN eingeben", "pinKeychainHint": "Erstellen Sie eine 6–12-stellige PIN. Sie wird als Hash im Schlüsselbund gespeichert und ist zum Ausschalten des Kindermodus erforderlich.", "kidsStayOn": "Der Kindermodus bleibt aktiv, bis die PIN eingegeben wird.", "playbackPosition": "Wiedergabeposition", "rewind10": "10 Sekunden zurück", "forward30": "30 Sekunden vor", "pip": "Bild-in-Bild", "restartPlayback": "Wiedergabe neu starten", "premiumTitle": "DRIFT Premium", "premiumBody": "Die kostenlose siebentägige Testphase beginnt bei der ersten Registrierung dieses Geräts. Es werden keine Zahlungsdaten erfasst und sie verlängert sich nicht automatisch. Premium schaltet nur die DRIFT-Player-Software frei; Playlists, Sender oder Streaming-Inhalte sind nicht enthalten.", "deviceId": "DRIFT-Geräte-ID", "generatedId": "Dies ist eine von DRIFT erzeugte Kennung, nicht Ihre WLAN- oder Ethernet-MAC-Adresse.", "pleaseWait": "Bitte warten…", "showQr": "Aktivierungs-QR anzeigen", "refreshLicence": "Lizenz aktualisieren", "openActivation": "Offizielle Aktivierungswebsite öffnen", "boundLicence": "Jede Lizenz ist dauerhaft an diese Installation gebunden. Sie kann nicht auf ein anderes Gerät übertragen werden.", "deviceActivation": "Gerät und Aktivierung", "copyDeviceId": "Geräte-ID kopieren", "shareActivation": "Aktivierungslink teilen", "copied": "Kopiert", "deviceIdCopied": "Die DRIFT-Geräte-ID wurde kopiert.", "localUnavailable": "Die gespeicherte lokale Liste ist nicht verfügbar. Importieren Sie die Datei erneut.", "localRestored": "Gespeicherte lokale Liste wiederhergestellt.", "localRestoreFailed": "Die gespeicherte lokale Liste konnte nicht wiederhergestellt werden", "keychainSaveFailed": "Die Quelle wurde geladen, aber der macOS-Schlüsselbund konnte sie nicht speichern. Geben Sie die Daten beim nächsten Mal erneut ein.", "sourceRemovedNext": "Die ausgewählte Quelle wurde entfernt. Eine andere gespeicherte Quelle ist bereit.", "sourceRemoved": "Gespeicherte Anbieterdaten wurden von diesem Mac entfernt.", "sourceRemoveFailed": "Gespeicherte Anbieterdaten konnten nicht entfernt werden", "kidsPinRequired": "Legen Sie eine Kindermodus-PIN fest, bevor Sie den Jugendschutzfilter deaktivieren.", "playbackFailed": "Die Wiedergabe konnte nicht fortgesetzt werden. Versuchen Sie einen anderen Stream oder prüfen Sie Ihren Anbieter.", "epgName": "EPG-Name", "languageLabel": "Sprache", "country": "Land", "invalidUrl": "Geben Sie eine gültige HTTP- oder HTTPS-Adresse ohne eingebettete Zugangsdaten ein.", "badResponse": "Der Server hat eine erfolglose Antwort zurückgegeben.", "tooLarge": "Der Download überschreitet das Importlimit.", "connectSource": "Quelle verbinden", "playerOnlyTv": "DRIFT ist nur ein Player. Fügen Sie eine autorisierte HTTPS-M3U-Liste oder ein Xtream-Konto hinzu.", "profilesBody": "Jedes Profil behält eigene Favoriten, zuletzt gesehene Einträge und Fortsetzungspositionen. Der Kindermodus blendet vom Anbieter als Erwachseneninhalt markierte Titel aus; er ist keine Bewertungsstelle.", "pinKeychainTv": "Erstellen Sie eine 6–12-stellige PIN. Sie wird als Hash im Schlüsselbund gespeichert und ist zum Ausschalten des Kindermodus oder Verlassen eines Kinderprofils erforderlich.", "backToSeriesNamed": "Zurück zu Serien", "favouritesOn": "Favoriten: Ein", "favouritesOff": "Favoriten: Aus", "recentOn": "Zuletzt gesehen: Ein", "recentOff": "Zuletzt gesehen: Aus", "categoryLabel": "Kategorie", "chooseM3uFile": "M3U-/M3U8-Datei wählen", "selectedFile": "Ausgewählt", "connectLive": "Live-TV verbinden", "saveAsNew": "Als neue Liste speichern (optional)", "playlistLimitHint": "Aktualisieren Sie die aktive Quelle oder löschen Sie eine Liste, um eine weitere hinzuzufügen.", "playlistNameHint": "Lassen Sie den Namen leer, um die aktive Liste zu aktualisieren, oder geben Sie einen Namen für eine neue Liste ein.", "loadingGuide": "TV-Guide wird geladen…", "refreshGuide": "TV-Guide aktualisieren", "emptyCatalogueIos": "Keine Einträge in diesem Katalog", "noResultsIos": "Keine Treffer", "connectOrFilter": "Verbinden Sie eine Quelle oder ändern Sie die Filter.", "trySearch": "Versuchen Sie eine andere Suche oder löschen Sie die Filter.", "removeFavourite": "Aus Favoriten entfernen", "addFavourite": "Zu Favoriten hinzufügen", "connectPlaylist": "Liste verbinden", "loadingEpisodes": "Episoden werden geladen…", "unableEpisodes": "Episoden konnten nicht geladen werden", "episodes": "Episoden", "provider": "Anbieter", "catalogue": "Katalog", "continueOn": "Weiterschauen: Ein", "continueOff": "Weiterschauen: Aus", "unablePlay": "Stream kann nicht abgespielt werden",
            "kidsPinUnreadable": "Die Kindermodus-PIN konnte nicht aus dem Schlüsselbund gelesen werden.",
            "kidsPinRequiredOff": "Legen Sie eine Kindermodus-PIN fest, bevor Sie den Jugendschutzfilter ausschalten.",
            "pinIncorrectKids": "Falsche Kindermodus-PIN.",
            "playlistLimitReached": "Acht Listen sind gespeichert. Aktualisieren Sie die aktive Quelle oder löschen Sie eine Liste.",
            "importedSources": "%d Quellen importiert. Geben Sie Xtream-Passwörter vor dem Verbinden ein.",
            "connectionLive": "Verbindung erfolgreich. %d Live-Sender sind verfügbar.",
            "connectionChannels": "Verbindung erfolgreich. %d Sender sind verfügbar.",
            "playlistEmptyDownload": "Die Liste wurde heruntergeladen, aber es wurden keine Sender gefunden.",
            "chooseLocalFirst": "Wählen Sie zuerst eine lokale Listendatei.",
            "localReady": "Die lokale Liste %@ ist bereit zum Laden.",
            "xtreamSaveFailed": "Verbunden, aber DRIFT konnte nicht alle Kontodaten sicher speichern.",
            "moviesSaveFailed": "Filme geladen, aber nicht alle Kontodaten konnten sicher gespeichert werden.",
            "seriesSaveFailed": "Serien geladen, aber nicht alle Kontodaten konnten sicher gespeichert werden.",
            "enterProfileName": "Geben Sie einen Profilnamen ein.",
            "profileNameLimit": "Profilnamen dürfen höchstens 24 Zeichen haben.",
            "profileLimitDevice": "DRIFT unterstützt bis zu acht Profile auf diesem Gerät.",
            "profileNameExists": "Ein Profil mit diesem Namen existiert bereits.",
            "invalidPlaylistUrl": "Geben Sie eine gültige HTTP- oder HTTPS-Playlist-URL ein.",
            "playlistUrlSaveFailed": "Liste verbunden, aber die URL konnte nicht sicher gespeichert werden.",
            "xmltvSaveFailed": "Liste verbunden, aber die XMLTV-Guide-URL konnte nicht sicher gespeichert werden.",
            "xtreamDetailsInvalid": "Die Xtream-Verbindungsdaten sind ungültig.",
            "invalidXmltvUrl": "Geben Sie eine gültige HTTP- oder HTTPS-XMLTV-Guide-URL ein.",
            "noTvgIds": "Diese Liste hat keine tvg-id-Werte zum Abgleich mit dem Guide.",
            "noEpgIds": "Dieser Katalog hat keine EPG-Senderkennungen.",
            "noMatchingGuide": "Der Anbieter hat keine passenden Guide-Einträge zurückgegeben.",
            "playbackFailedCheck": "Wiedergabe fehlgeschlagen. Prüfen Sie den Stream und Ihre Verbindung.",
            "streamStalled": "Der Stream ist stehen geblieben. Prüfen Sie die Verbindung oder versuchen Sie es erneut.",
            "retryingInterrupted": "Verbindung unterbrochen. Automatischer erneuter Versuch (%d/%d)…",
            "invalidUtf8Playlist": "Die Liste ist kein gültiger UTF-8-Text.",
            "invalidM3uFile": "Die ausgewählte Datei ist keine gültige UTF-8-M3U-Liste.",
            "playlistTooLarge50": "Listendateien dürfen höchstens 50 MB groß sein.",
            "missingLocalFile": "Die importierte Listendatei fehlt. Wählen Sie sie erneut aus.",
            "securePlaylistRefFailed": "DRIFT konnte den Verweis auf die importierte Liste nicht sicher speichern.",
            "emptyPlaylist": "In dieser Liste wurden keine abspielbaren Einträge gefunden.",
            "playlistLimit50": "Die Liste überschreitet das Importlimit von 50 MB.",
            "xtreamInvalidServer": "Geben Sie eine gültige Xtream-Serveradresse mit HTTP oder HTTPS ein.",
            "xtreamNeedCreds": "Geben Sie Xtream-Benutzername und Passwort ein.",
            "xtreamUnauthorized": "Der Xtream-Server hat diese Zugangsdaten abgelehnt.",
            "xtreamBadResponse": "Der Xtream-Server hat eine unerwartete Antwort zurückgegeben.",
            "xtreamEmptyLive": "Das Xtream-Konto wurde verbunden, aber es wurden keine Live-Sender zurückgegeben.",
            "xtreamEmptyMovies": "Das Xtream-Konto wurde verbunden, aber es wurden keine Filme zurückgegeben.",
            "xtreamEmptySeries": "Das Xtream-Konto wurde verbunden, aber es wurden keine Serien zurückgegeben.",
            "xtreamEmptyEpisodes": "Für diese Serie wurden keine abspielbaren Episoden zurückgegeben.",
            "xmltvBadResponse": "Der XMLTV-Server hat eine erfolglose Antwort zurückgegeben.",
            "xmltvParseFailed": "Der XMLTV-Feed konnte nicht gelesen werden. Prüfen Sie, ob die URL auf eine XML-Datei zeigt.",
            "xmltvTooLarge": "Der XMLTV-Feed überschreitet das Downloadlimit von 100 MB.",
            "xmltvProgrammeLimit": "Der XMLTV-Feed überschreitet das Maximum von 250.000 Programmen.",
            "playlistNameRequired": "Geben Sie einen Namen für diese Liste ein.",
            "playlistNameTooLong": "Listennamen dürfen höchstens 80 Zeichen haben.",
            "playlistNameExists": "Eine Liste mit diesem Namen existiert bereits.",
            "playlistLimitEight": "DRIFT unterstützt bis zu acht gespeicherte Listen.",
            "playlistKeepOne": "Mindestens eine gespeicherte Liste muss bleiben.",
            "playlistNotFound": "Die ausgewählte Liste wurde nicht gefunden.",
            "playlistSecureSaveFailed": "DRIFT konnte die Listendetails nicht sicher speichern.",
            "playlistMetadataFailed": "DRIFT konnte die Listenliste nicht speichern. Die vorherigen Listen wurden behalten.",
            "licensingUnregistered": "Nicht registriert",
            "licensingConnect": "Verbinden Sie sich, um diese Installation zu registrieren.",
            "licensingUnconfigured": "Die Lizenzierung ist nicht konfiguriert. Setzen Sie DRIFT_SUPABASE_URL und DRIFT_SUPABASE_ANON_KEY.",
            "licensingScanQr": "Scannen Sie den QR-Code mit Ihrem Telefon. Der Link läuft in zehn Minuten ab.",
            "trialActive": "Die kostenlose siebentägige DRIFT-Premium-Testphase ist aktiv. Während der Testphase wird keine Zahlung erhoben.",
            "premiumActive": "DRIFT Premium aktiv — %@.",
            "freeTier": "Dieses Gerät befindet sich derzeit in der kostenlosen Player-Stufe.",
            "licensingInvalidResponse": "Der DRIFT-Lizenzdienst hat eine ungültige Antwort zurückgegeben.",
            "licensingInvalidUrl": "Die URL des DRIFT-Lizenzdienstes ist ungültig.",
            "licensingSecureFailed": "DRIFT konnte diese Geräteidentität oder Anmeldesitzung nicht sicher speichern.",
            "licensingSecureUnlock": "DRIFT konnte nicht auf den sicheren Lizenzspeicher zugreifen. Entsperren Sie das Gerät und versuchen Sie es erneut.",
            "licensingSessionUnreadable": "Die gespeicherte DRIFT-Lizenzsitzung ist unlesbar. Installieren Sie die App nicht neu.",
            "httpsXtreamOnly": "Geben Sie eine gültige HTTP- oder HTTPS-Xtream-Serveradresse ohne eingebettete Zugangsdaten ein.",
            "httpsPlaylistOnly": "Geben Sie eine gültige HTTP- oder HTTPS-Playlist-URL ohne eingebettete Zugangsdaten ein.",
            "httpsXmltvRequired": "Liste verbunden, aber die XMLTV-Guide-URL muss eine sichere HTTP- oder HTTPS-URL sein.",
            "httpsXmltvOnly": "Geben Sie eine gültige HTTP- oder HTTPS-XMLTV-Guide-URL ein.",
            "xmltvNoProgrammes": "Liste verbunden, aber der XMLTV-Guide enthielt keine verwendbaren Programme.",
            "guideLoadFailed": "Liste verbunden, aber der TV-Guide konnte nicht geladen werden: %@",
            "httpsPlaylistInvalid": "Geben Sie eine gültige HTTP- oder HTTPS-Playlist-URL ein.",
            "backupShown": "Die Quellen-Sicherung wird oben angezeigt. Passwörter sind nicht enthalten.",
            "pasteBackupFirst": "Fügen Sie zuerst eine gültige DRIFT-Quellen-Sicherung ein.",
            "httpsSubtitleOnly": "Geben Sie eine gültige HTTP- oder HTTPS-Untertitel-URL ein.",
            "subtitleUtf8": "Die Untertiteldatei ist kein gültiges UTF-8.",
            "profileNameRange": "Profilnamen müssen 1–24 Zeichen haben.",
            "xtreamCredsInvalid": "Xtream-Zugangsdaten konnten nicht gespeichert werden, weil Server oder Zugangsdaten ungültig sind.",
            "xtreamKeychainFailed": "Xtream-Zugangsdaten konnten nicht sicher im Schlüsselbund gespeichert werden.",
            "guideBadResponse": "Der Guide-Server hat eine erfolglose Antwort zurückgegeben.",
            "playlistLimit25": "Die Liste überschreitet das Importlimit von 25 MB.",
            "playlistUtf8": "Die Liste ist kein gültiges UTF-8.",
            "httpsPlayableEmpty": "In dieser Liste wurden keine abspielbaren HTTP- oder HTTPS-Einträge gefunden.",
            "xmltvLimit25": "Der XMLTV-Guide überschreitet das Importlimit von 25 MB.",
            "xmltvMalformed": "Der XMLTV-Guide ist fehlerhaft oder konnte nicht gelesen werden.",
            "guideLoadFailedMac": "Die Bibliothek wurde geladen, aber der XMLTV-Guide konnte nicht geladen werden: %@",
            "channelsGuideFailed": "Sender wurden geladen, aber der XMLTV-Guide konnte nicht geladen werden: %@",
            "invalidM3uMac": "Die ausgewählte Datei ist keine gültige M3U-Liste.",
            "playlistEntryLimit": "Die Liste überschreitet das Maximum von %d Einträgen.",
            "programmeLimit": "Der XMLTV-Guide überschreitet das Sicherheitslimit für Programme.",
            "ok": "OK",
            "kidsHidden": "Dieser Eintrag ist durch den Kindermodus ausgeblendet.",
            "myPlaylist": "Meine Liste",
            "playlistFallback": "Liste",
            "xtreamFallback": "Xtream",
            "playlists": "Listen",
            "deleteNamedProfile": "%@ löschen?",
            "deleteNamedPlaylist": "%@ löschen?",
            "skippedInvalid": "%d ungültige Einträge übersprungen.",
            "skippedDuplicates": "%d doppelte Streams übersprungen.",
            "seasonLabel": "Staffel %@",
            "unnamedChannel": "Sender %d",
            "seasonEpisodeName": "S%@ E%@ · %@",
        ],
    ]
}
