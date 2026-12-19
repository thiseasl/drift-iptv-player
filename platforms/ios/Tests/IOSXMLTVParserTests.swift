import XCTest
@testable import DRIFT

final class IOSXMLTVParserTests: XCTestCase {
    func testMalformedProgrammeSubtreeIsIgnoredAndNextValidProgrammeIsParsed() {
        let xml = """
        <tv>
          <programme channel="unknown">
            <wrapper>
              <programme channel="known" start="20261215100000 +0000" stop="20261215103000 +0000">
                <title>Nested invalid programme</title>
              </programme>
            </wrapper>
          </programme>
          <programme channel="known" start="20261215110000 +0000" stop="20261215113000 +0000">
            <title>Valid programme</title>
          </programme>
        </tv>
        """
        let parser = XMLParser(data: Data(xml.utf8))
        let delegate = XMLTVParserDelegate(channelIDs: ["known"])
        parser.delegate = delegate
        parser.shouldResolveExternalEntities = false

        XCTAssertTrue(parser.parse(), parser.parserError?.localizedDescription ?? "XML parsing failed")
        XCTAssertEqual(delegate.programmes.count, 1)
        XCTAssertEqual(delegate.programmes.first?.channelID, "known")
        XCTAssertEqual(delegate.programmes.first?.title, "Valid programme")
    }

    func testProgrammeCountLimitAcceptsExactBoundary() {
        let xml = """
        <tv>
          <programme channel="known" start="20261215110000 +0000" stop="20261215113000 +0000"><title>One</title></programme>
          <programme channel="known" start="20261215113000 +0000" stop="20261215120000 +0000"><title>Two</title></programme>
        </tv>
        """
        let parser = XMLParser(data: Data(xml.utf8))
        let delegate = XMLTVParserDelegate(channelIDs: ["known"], maximumProgrammes: 2)
        parser.delegate = delegate
        XCTAssertTrue(parser.parse(), parser.parserError?.localizedDescription ?? "XML parsing failed")
        XCTAssertEqual(delegate.programmes.count, 2)
        XCTAssertFalse(delegate.didExceedLimit)
    }

    func testProgrammeCountLimitAbortsBeforeRetainingExcessEntries() {
        let xml = """
        <tv>
          <programme channel="known" start="20261215110000 +0000" stop="20261215113000 +0000"><title>One</title></programme>
          <programme channel="known" start="20261215113000 +0000" stop="20261215120000 +0000"><title>Two</title></programme>
        </tv>
        """
        let parser = XMLParser(data: Data(xml.utf8))
        let delegate = XMLTVParserDelegate(channelIDs: ["known"], maximumProgrammes: 1)
        parser.delegate = delegate
        XCTAssertFalse(parser.parse())
        XCTAssertEqual(delegate.programmes.count, 1)
        XCTAssertTrue(delegate.didExceedLimit)
    }

    func testInvalidStopTimeFallsBackToDefaultProgrammeDuration() {
        let xml = """
        <tv>
          <programme channel="known" start="20261215110000 +0000" stop="20261215100000 +0000">
            <title>Programme with invalid stop</title>
          </programme>
        </tv>
        """
        let parser = XMLParser(data: Data(xml.utf8))
        let delegate = XMLTVParserDelegate(channelIDs: ["known"])
        parser.delegate = delegate
        XCTAssertTrue(parser.parse(), parser.parserError?.localizedDescription ?? "XML parsing failed")

        XCTAssertEqual(delegate.programmes.count, 1)
        let programme = delegate.programmes[0]
        XCTAssertEqual(programme.stop.timeIntervalSince(programme.start), 30 * 60, accuracy: 1)
    }

    func testTimezoneOffsetsAreAppliedToXMLTVProgrammeTimes() {
        let xml = """
        <tv>
          <programme channel="known" start="20261217220000 +0200" stop="20261217230000 +0200">
            <title>Current programme</title>
          </programme>
          <programme channel="known" start="20261217230000 +0200" stop="20261218000000 +0200">
            <title>Next programme</title>
          </programme>
        </tv>
        """
        let parser = XMLParser(data: Data(xml.utf8))
        let delegate = XMLTVParserDelegate(channelIDs: ["known"])
        parser.delegate = delegate
        parser.shouldResolveExternalEntities = false

        XCTAssertTrue(parser.parse(), parser.parserError?.localizedDescription ?? "XML parsing failed")
        XCTAssertEqual(delegate.programmes.count, 2)
        let expectedStart = ISO8601DateFormatter().date(from: "2026-12-17T20:00:00Z")
        XCTAssertEqual(delegate.programmes.first?.start, expectedStart)
        XCTAssertEqual(delegate.programmes.first?.title, "Current programme")
        XCTAssertEqual(delegate.programmes.last?.title, "Next programme")
    }
}
