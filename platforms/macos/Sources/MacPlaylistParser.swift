import Foundation

public enum MacPlaylistKind: String, Equatable {
    case live
    case movie
    case episode
}

public struct MacPlaylistEntry: Equatable {
    public let id: String
    public let name: String
    public let group: String
    public let logoURL: URL?
    public let epgChannelID: String?
    public let metadata: [String: String]
    public let streamURL: URL
    public let kind: MacPlaylistKind
}

public struct MacPlaylistParseResult: Equatable {
    public let entries: [MacPlaylistEntry]
    public let epgURL: URL?
    public let skippedInvalid: Int
    public let skippedDuplicates: Int
}

public enum MacPlaylistError: LocalizedError, Equatable {
    case invalidPlaylist
    case emptyPlaylist
    case tooManyEntries(Int)

    public var errorDescription: String? {
        switch self {
        case .invalidPlaylist:
            "The selected file is not a valid M3U playlist."
        case .emptyPlaylist:
            "No playable entries were found in this playlist."
        case .tooManyEntries(let limit):
            "The playlist exceeds the maximum of \(limit) entries."
        }
    }
}

/// Extended M3U/M3U8 parser for the macOS client.
///
/// IDs prefer `tvg-id` so favourites survive playlist reordering. Repeated identifiers
/// receive numeric suffixes. Stream URLs are accepted only as HTTP(S) without embedded
/// credentials, and an identical stream URL is kept once.
public enum MacPlaylistParser {
    public static let maximumEntries = 250_000

    public static func parse(_ content: String, maximumEntries: Int = MacPlaylistParser.maximumEntries) throws -> MacPlaylistParseResult {
        guard maximumEntries > 0 else { throw MacPlaylistError.tooManyEntries(maximumEntries) }
        let text = content.replacingOccurrences(of: "\u{FEFF}", with: "").replacingOccurrences(of: "\r", with: "")
        let lines = text.components(separatedBy: "\n")
        guard let header = lines.first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })?
            .trimmingCharacters(in: .whitespaces),
              header.hasPrefix("#EXTM3U") else {
            throw MacPlaylistError.invalidPlaylist
        }

        var entries: [MacPlaylistEntry] = []
        var usedCounts: [String: Int] = [:]
        var allocatedIDs = Set<String>()
        var seenURLs = Set<String>()
        var pending: Pending?
        var groupFromExtGrp: String?
        var skippedInvalid = 0
        var skippedDuplicates = 0

        for raw in lines {
            let line = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }
            if line.hasPrefix("#EXTM3U") { continue }
            if line.hasPrefix("#EXTINF") {
                pending = parseExtInf(line)
                groupFromExtGrp = nil
                continue
            }
            if line.hasPrefix("#EXTGRP:") {
                let group = String(line.dropFirst("#EXTGRP:".count)).trimmingCharacters(in: .whitespaces)
                groupFromExtGrp = group.isEmpty ? nil : group
                continue
            }
            if line.hasPrefix("#") { continue }
            guard let current = pending else { continue }
            pending = nil
            guard let url = acceptedStreamURL(line) else {
                skippedInvalid += 1
                groupFromExtGrp = nil
                continue
            }
            if !seenURLs.insert(url.absoluteString).inserted {
                skippedDuplicates += 1
                groupFromExtGrp = nil
                continue
            }
            guard entries.count < maximumEntries else { throw MacPlaylistError.tooManyEntries(maximumEntries) }
            let group = current.group ?? groupFromExtGrp ?? ""
            let base = current.tvgID ?? "\(current.name.lowercased())#\(stableHash(url.absoluteString))"
            let id = uniqueID(base, usedCounts: &usedCounts, allocatedIDs: &allocatedIDs)
            entries.append(MacPlaylistEntry(
                id: id,
                name: current.name.nilIfBlank ?? current.metadata["tvg-name"]?.nilIfBlank ?? "Channel \(entries.count + 1)",
                group: group,
                logoURL: acceptedStreamURL(current.logo ?? ""),
                epgChannelID: current.tvgID,
                metadata: current.metadata,
                streamURL: url,
                kind: kind(for: url)
            ))
            groupFromExtGrp = nil
        }

        guard !entries.isEmpty else { throw MacPlaylistError.emptyPlaylist }
        return MacPlaylistParseResult(
            entries: entries,
            epgURL: epgURL(fromHeader: header),
            skippedInvalid: skippedInvalid,
            skippedDuplicates: skippedDuplicates
        )
    }

    private struct Pending {
        var name: String
        var tvgID: String?
        var logo: String?
        var group: String?
        var metadata: [String: String]
    }

    private static func parseExtInf(_ line: String) -> Pending {
        let comma = indexOfNameSeparator(line)
        let header = comma >= 0 ? String(line[..<line.index(line.startIndex, offsetBy: comma)]) : line
        let name = comma >= 0
            ? String(line[line.index(line.startIndex, offsetBy: comma + 1)...]).trimmingCharacters(in: .whitespaces)
            : ""
        let attributes = attributes(in: header)
        return Pending(
            name: name,
            tvgID: attributes["tvg-id"]?.nilIfBlank,
            logo: attributes["tvg-logo"]?.nilIfBlank,
            group: attributes["group-title"]?.nilIfBlank,
            metadata: attributes
        )
    }

    private static func attributes(in header: String) -> [String: String] {
        guard let regex = try? NSRegularExpression(pattern: #"([A-Za-z0-9_-]+)=(?:"([^"]*)"|'([^']*)'|([^\s,]+))"#) else { return [:] }
        let range = NSRange(header.startIndex..<header.endIndex, in: header)
        var values: [String: String] = [:]
        regex.enumerateMatches(in: header, range: range) { match, _, _ in
            guard let match,
                  let keyRange = Range(match.range(at: 1), in: header) else { return }
            let valueRange = (2...4)
                .compactMap { Range(match.range(at: $0), in: header) }
                .first
            guard let valueRange else { return }
            values[String(header[keyRange])] = String(header[valueRange])
        }
        return values
    }

    /// First comma outside a quoted attribute. `group-title="News, Sports"` is valid.
    private static func indexOfNameSeparator(_ line: String) -> Int {
        var activeQuote: Character?
        for (index, character) in line.enumerated() {
            if character == "\"" || character == "'" {
                if activeQuote == nil {
                    activeQuote = character
                } else if activeQuote == character {
                    activeQuote = nil
                }
            } else if character == "," && activeQuote == nil {
                return index
            }
        }
        return -1
    }

    private static func acceptedStreamURL(_ raw: String) -> URL? {
        guard let components = URLComponents(string: raw),
              let scheme = components.scheme?.lowercased(),
              ["http", "https"].contains(scheme),
              let host = components.host, !host.isEmpty,
              components.user == nil,
              components.password == nil,
              let url = components.url else { return nil }
        return url
    }

    private static func kind(for url: URL) -> MacPlaylistKind {
        let path = url.path.lowercased()
        if path.contains("/movie/") { return .movie }
        if path.contains("/series/") { return .episode }
        return .live
    }

    private static func epgURL(fromHeader header: String) -> URL? {
        let attributes = attributes(in: header)
        let candidates = [attributes["url-tvg"], attributes["x-tvg-url"]]
            .compactMap { $0?.nilIfBlank }
            .flatMap { $0.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
        return candidates.compactMap(acceptedStreamURL).first
    }

    private static func uniqueID(_ base: String, usedCounts: inout [String: Int], allocatedIDs: inout Set<String>) -> String {
        var seen = (usedCounts[base] ?? 0) + 1
        usedCounts[base] = seen
        var id = seen == 1 ? base : "\(base)#\(seen)"
        while !allocatedIDs.insert(id).inserted {
            seen += 1
            usedCounts[base] = seen
            id = "\(base)#\(seen)"
        }
        return id
    }

    private static func stableHash(_ value: String) -> String {
        var hash: UInt64 = 14_695_981_039_346_656_037
        for byte in value.utf8 {
            hash ^= UInt64(byte)
            hash &*= 1_099_511_628_211
        }
        return String(hash, radix: 16)
    }
}

private extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
