import Foundation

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
        packs[current()]?[key] ?? packs["en"]?[key] ?? key
    }

    private static let packs: [String: [String: String]] = [
        "en": [
            "help": "Help", "settings": "Settings", "language": "App language",
            "export": "Export sources", "import": "Import sources", "test": "Test connection",
            "guide": "TV guide", "refresh": "Refresh catalogue", "subtitle": "Load subtitle file",
            "live": "Live TV", "movies": "Movies", "series": "Series", "search": "Search",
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
            "live": "Ζωντανή TV", "movies": "Ταινίες", "series": "Σειρές", "search": "Αναζήτηση",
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
            "live": "TV en directo", "movies": "Películas", "series": "Series", "search": "Buscar",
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
            "live": "TV en direct", "movies": "Films", "series": "Séries", "search": "Recherche",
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
            "live": "Live-TV", "movies": "Filme", "series": "Serien", "search": "Suche",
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
}
