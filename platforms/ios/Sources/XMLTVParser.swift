import Foundation

struct EPGProgramme: Identifiable {
    let channelID: String
    let start: Date
    let stop: Date
    let title: String
    let description: String?

    var id: String { "\(channelID):\(Int(start.timeIntervalSince1970))" }
}

final class XMLTVParserDelegate: NSObject, XMLParserDelegate {
    private let channelIDs: Set<String>
    private let maximumProgrammes: Int
    private(set) var programmes: [EPGProgramme] = []
    private(set) var didExceedLimit = false

    private var currentChannelID: String?
    private var currentStart: Date?
    private var currentStop: Date?
    private var currentTitle = ""
    private var currentDescription = ""
    private var activeTextElement: String?
    private var ignoredProgrammeDepth = 0

    init(channelIDs: Set<String>, maximumProgrammes: Int = 250_000) {
        self.channelIDs = channelIDs
        self.maximumProgrammes = max(1, maximumProgrammes)
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String, namespaceURI: String?, qualifiedName qName: String?, attributes attributeDict: [String: String] = [:]) {
        // Once a programme is rejected, ignore its complete subtree. Otherwise a
        // nested <programme> inside malformed provider markup could be emitted as
        // though it were a top-level schedule entry.
        if ignoredProgrammeDepth > 0 {
            ignoredProgrammeDepth += 1
            return
        }

        if elementName == "programme" {
            guard let channelID = attributeDict["channel"],
                  channelIDs.contains(channelID),
                  let start = Self.parseTimestamp(attributeDict["start"]) else {
                ignoredProgrammeDepth = 1
                return
            }
            currentChannelID = channelID
            currentStart = start
            let parsedStop = Self.parseTimestamp(attributeDict["stop"])
            currentStop = parsedStop.flatMap { $0 > start ? $0 : nil }
                ?? start.addingTimeInterval(30 * 60)
            currentTitle = ""
            currentDescription = ""
        } else if currentChannelID != nil, elementName == "title" || elementName == "desc" {
            activeTextElement = elementName
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        switch activeTextElement {
        case "title": currentTitle += string
        case "desc": currentDescription += string
        default: break
        }
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String, namespaceURI: String?, qualifiedName qName: String?) {
        if ignoredProgrammeDepth > 0 {
            ignoredProgrammeDepth -= 1
            return
        }

        if elementName == "title" || elementName == "desc" {
            activeTextElement = nil
        } else if elementName == "programme" {
            if let channelID = currentChannelID,
               let start = currentStart,
               let stop = currentStop,
               stop > start {
                let title = currentTitle.trimmingCharacters(in: .whitespacesAndNewlines)
                if !title.isEmpty {
                    if programmes.count >= maximumProgrammes {
                        didExceedLimit = true
                        parser.abortParsing()
                        return
                    }
                    programmes.append(EPGProgramme(
                        channelID: channelID,
                        start: start,
                        stop: stop,
                        title: title,
                        description: currentDescription.trimmingCharacters(in: .whitespacesAndNewlines).nilIfEmpty
                    ))
                }
            }
            currentChannelID = nil
            currentStart = nil
            currentStop = nil
            activeTextElement = nil
        }
    }

    private static func parseTimestamp(_ raw: String?) -> Date? {
        guard let raw = raw?.trimmingCharacters(in: .whitespacesAndNewlines), !raw.isEmpty else { return nil }
        let formats = ["yyyyMMddHHmmss Z", "yyyyMMddHHmm Z", "yyyyMMddHHmmssZ", "yyyyMMddHHmmZ", "yyyyMMddHHmmss", "yyyyMMddHHmm"]
        for format in formats {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.timeZone = TimeZone(secondsFromGMT: 0)
            formatter.isLenient = false
            formatter.dateFormat = format
            if let date = formatter.date(from: raw) { return date }
        }
        return nil
    }
}

private extension String {
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
