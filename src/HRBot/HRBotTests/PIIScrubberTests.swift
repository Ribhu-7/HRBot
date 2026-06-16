//
//  PIIScrubberTests.swift
//  HRBotTests
//

import XCTest
@testable import HRBot

final class PIIScrubberTests: XCTestCase {
    
    var scrubber: PIIScrubber!
    let sessionID = UUID()
    
    override func setUp() {
        super.setUp()
        scrubber = PIIScrubber.shared
    }
    
    override func tearDown() async throws {
        await scrubber.untrackSession(sessionID)
        try await super.tearDown()
    }
    
    func testScrubbingSSN() async {
        let text = "My SSN is 123-45-6789 and it is secret."
        let maskedText = await scrubber.mask(text: text, sessionID: sessionID)
        
        XCTAssertFalse(maskedText.contains("123-45-6789"))
        XCTAssertTrue(maskedText.contains("[SSN_REF_"))
        
        let unmaskedText = await scrubber.unmask(text: maskedText, sessionID: sessionID)
        XCTAssertEqual(text, unmaskedText)
    }
    
    func testScrubbingEmail() async {
        let text = "Contact me at test.user@example.com for more info."
        let maskedText = await scrubber.mask(text: text, sessionID: sessionID)
        
        XCTAssertFalse(maskedText.contains("test.user@example.com"))
        XCTAssertTrue(maskedText.contains("[EMAIL_REF_"))
        
        let unmaskedText = await scrubber.unmask(text: maskedText, sessionID: sessionID)
        XCTAssertEqual(text, unmaskedText)
    }
    
    func testScrubbingPhone() async {
        let text = "Call 555-123-4567 ASAP."
        let maskedText = await scrubber.mask(text: text, sessionID: sessionID)
        
        XCTAssertFalse(maskedText.contains("555-123-4567"))
        XCTAssertTrue(maskedText.contains("[PHONE_REF_"))
        
        let unmaskedText = await scrubber.unmask(text: maskedText, sessionID: sessionID)
        XCTAssertEqual(text, unmaskedText)
    }
    
    func testScrubbingMultiple() async {
        let text = "John Doe earns $120,000 and his email is john@example.com."
        let maskedText = await scrubber.mask(text: text, sessionID: sessionID)
        
        XCTAssertFalse(maskedText.contains("John Doe"))
        XCTAssertFalse(maskedText.contains("$120,000"))
        XCTAssertFalse(maskedText.contains("john@example.com"))
        
        let unmaskedText = await scrubber.unmask(text: maskedText, sessionID: sessionID)
        XCTAssertEqual(text, unmaskedText)
    }
}
