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

        let programme = try? XCTUnwrap(delegate.programmes.first)
        XCTAssertNotNil(programme)
        XCTAssertEqual(programme??.stop.timeIntervalSince(programme??.start), 30 * 60, accuracy: 1)
    }
}
