//
//  RACEngineTests.swift
//  HRBotTests
//

import XCTest
@testable import HRBot

final class RACEngineTests: XCTestCase {
    
    var engine: RACEngine!
    
    override func setUp() async throws {
        try await super.setUp()
        engine = RACEngine(role: .generalist)
    }
    
    func testRoleUpdate() async {
        let initialRole = await engine.currentRole()
        XCTAssertEqual(initialRole, .generalist)
        
        await engine.updateRole(.compliance)
        let updatedRole = await engine.currentRole()
        XCTAssertEqual(updatedRole, .compliance)
    }
    
    func testClassifyAction_ScreeningCommand() async {
        let result = await engine.classifyAndValidateAction(from: "/g screen JohnDoe.pdf")
        switch result {
        case .success(let action):
            XCTAssertEqual(action, .screeningCommand)
        case .failure:
            XCTFail("Should succeed")
        }
    }
    
    func testClassifyAction_Policy() async {
        let result = await engine.classifyAndValidateAction(from: "What is the vacation policy?")
        switch result {
        case .success(let action):
            XCTAssertEqual(action, .policyQuery)
        case .failure:
            XCTFail("Should succeed")
        }
    }
    
    func testClassifyAction_Grievance() async {
        let result = await engine.classifyAndValidateAction(from: "I want to report harassment")
        switch result {
        case .success(let action):
            XCTAssertEqual(action, .grievanceReview)
        case .failure:
            XCTFail("Should succeed")
        }
    }
    
    func testAssemblePayload() async throws {
        let prefs = ResponsePreferences(tone: .professional, length: .concise, reasoning: .standard)
        let payload = try await engine.assembleStructuredPayload(
            userInput: "How do I take leave?",
            sessionID: UUID(),
            action: .policyQuery,
            contextChunks: [],
            preferences: prefs
        )
        
        XCTAssertTrue(payload.contains("General HR Assistant"))
        XCTAssertTrue(payload.contains("Maintain a highly professional"))
        XCTAssertTrue(payload.contains("Keep your response concise"))
        XCTAssertTrue(payload.contains("[POLICY_CONTEXT]"))
    }
}
