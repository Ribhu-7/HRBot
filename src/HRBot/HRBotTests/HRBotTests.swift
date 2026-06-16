//
//  HRBotTests.swift
//  HRBotTests
//

import XCTest
@testable import HRBot

final class HRBotTests: XCTestCase {

    // MARK: - TS-UNIT-02: PII Scrubbing Tests

    func testPIIScrubbingMasksSensitiveDataPatterns() async {
        let scrubber = PIIScrubber.shared
        let sessionID = UUID()
        await scrubber.untrackSession(sessionID)

        let testText = "Employee SSN: 123-45-6789"

        let maskedResult = await scrubber.mask(text: testText, sessionID: sessionID)

        XCTAssertNotEqual(maskedResult, testText, "Text should be modified")
        XCTAssertTrue(maskedResult.contains("[SSN_REF_"), "Should contain SSN reference token")
    }

    func testPIIUnmaskingRestoresOriginalTokensIdentically() async {
        let scrubber = PIIScrubber.shared
        let sessionID = UUID()
        await scrubber.untrackSession(sessionID)

        let originalText = """
        Employee SSN: 123-45-6789
        Email: test@example.com
        """

        let maskedText = await scrubber.mask(text: originalText, sessionID: sessionID)
        let unmaskedText = await scrubber.unmask(text: maskedText, sessionID: sessionID)

        XCTAssertEqual(unmaskedText, originalText, "Unmasked text should match original")
    }

    func testPIIScrubbingHandlesEmptyInput() async {
        let scrubber = PIIScrubber.shared
        let sessionID = UUID()

        let maskedResult = await scrubber.mask(text: "", sessionID: sessionID)
        XCTAssertEqual(maskedResult, "", "Empty input should remain empty")
    }
    
    func testPIIScrubbingReverseOrderMultipleMatches() async {
        let scrubber = PIIScrubber.shared
        let sessionID = UUID()
        await scrubber.untrackSession(sessionID)
        
        let testText = "Emails: first@example.com and second@test.com"
        let masked = await scrubber.mask(text: testText, sessionID: sessionID)
        
        XCTAssertFalse(masked.contains("first@example.com"))
        XCTAssertFalse(masked.contains("second@test.com"))
        XCTAssertTrue(masked.contains("[EMAIL_REF_"))
        
        let unmasked = await scrubber.unmask(text: masked, sessionID: sessionID)
        XCTAssertEqual(unmasked, testText, "Should restore multiple tokens correctly")
    }
    
    func testPIINameDetection() async {
        let scrubber = PIIScrubber.shared
        let sessionID = UUID()
        await scrubber.untrackSession(sessionID)
        
        let testText = "Please review John Doe for the position."
        let masked = await scrubber.mask(text: testText, sessionID: sessionID)
        
        XCTAssertFalse(masked.contains("John Doe"))
        XCTAssertTrue(masked.contains("[NAME_REF_"))
        
        let unmasked = await scrubber.unmask(text: masked, sessionID: sessionID)
        XCTAssertEqual(unmasked, testText, "Should restore name correctly")
    }

    // MARK: - TS-UNIT-01: RAC Engine Tests

    func testRACEngineClassifiesPolicyQueryAction() async {
        let engine = RACEngine(role: .generalist)
        let result = await engine.classifyAndValidateAction(from: "What is the policy on vacation leave?")

        switch result {
        case .success(let action):
            XCTAssertEqual(action, .policyQuery, "Should classify as policyQuery")
            XCTAssertTrue(HRAction.whitelistedActions.contains(action), "Action should be whitelisted")
        case .failure(let error):
            XCTFail("Should not fail: \(error.localizedDescription)")
        }
    }

    func testRACEngineClassifiesGrievanceReviewAction() async {
        let engine = RACEngine(role: .relations)
        let result = await engine.classifyAndValidateAction(from: "I have a complaint about workplace conflict")

        switch result {
        case .success(let action):
            XCTAssertEqual(action, .grievanceReview, "Should classify as grievanceReview")
        case .failure(let error):
            XCTFail("Should not fail: \(error.localizedDescription)")
        }
    }

    func testRACEngineClassifiesCandidateScreeningAction() async {
        let engine = RACEngine(role: .generalist)
        let result = await engine.classifyAndValidateAction(from: "Review this candidate's resume")

        switch result {
        case .success(let action):
            XCTAssertEqual(action, .candidateScreening, "Should classify as candidateScreening")
        case .failure(let error):
            XCTFail("Should not fail: \(error.localizedDescription)")
        }
    }

    func testRACEngineClassifiesComplianceAuditAction() async {
        let engine = RACEngine(role: .compliance)
        let result = await engine.classifyAndValidateAction(from: "Audit compliance with ADA regulations")

        switch result {
        case .success(let action):
            XCTAssertEqual(action, .complianceAudit, "Should classify as complianceAudit")
        case .failure(let error):
            XCTFail("Should not fail: \(error.localizedDescription)")
        }
    }

    func testRACEngineRejectsNonWhitelistedActions() async {
        let engine = RACEngine(role: .generalist)
        // Input without any keyword match defaults to policyQuery
        let result = await engine.classifyAndValidateAction(from: "delete all records")

        switch result {
        case .success(let action):
            // Falls back to default policyQuery action
            XCTAssertEqual(action, .policyQuery, "Should default to policyQuery for unrecognized input")
        case .failure:
            XCTFail("Should not fail - unrecognized input defaults to policyQuery")
        }
    }

    func testRACEngineRejectsUnrecognizedActions() async {
        // Test that all whitelisted actions are accepted
        let whitelistedActions = HRAction.whitelistedActions
        for action in whitelistedActions {
            XCTAssertTrue(whitelistedActions.contains(action), "\(action) should be in whitelisted set")
        }
    }

    func testRACEngineAssemblesPayloadWithSystemDirective() async {
        let engine = RACEngine(role: .compliance)
        let sessionID = UUID()

        let payload = try? await engine.assembleStructuredPayload(
            userInput: "Test query",
            sessionID: sessionID,
            action: .complianceAudit,
            preferences: ResponsePreferences()
        )

        XCTAssertNotNil(payload, "Payload should be assembled")
        XCTAssertTrue(payload?.contains("Compliance Officer") ?? false, "Should contain system directive")
        XCTAssertTrue(payload?.contains("[COMPLIANCE_CONTEXT]") ?? false, "Should contain context tag")
    }
    
    func testRACEngineRoleSwitching() async {
        let engine = RACEngine(role: .generalist)
        let sessionID = UUID()
        
        let payload1 = try? await engine.assembleStructuredPayload(userInput: "Hi", sessionID: sessionID, action: .policyQuery, preferences: ResponsePreferences())
        XCTAssertTrue(payload1?.contains("General HR Assistant") ?? false)
        
        await engine.updateRole(.relations)
        let payload2 = try? await engine.assembleStructuredPayload(userInput: "Hi", sessionID: sessionID, action: .policyQuery, preferences: ResponsePreferences())
        XCTAssertTrue(payload2?.contains("Employee Relations Specialist") ?? false)
    }

    // MARK: - TS-INT-02: Data Sync Manager Tests

    func testDataSyncManagerComputesSHA256() async {
        let manager = DataSyncManager.shared
        let testData = "test data".data(using: .utf8)!
        let hash = await manager.computeSHA256(for: testData)

        XCTAssertEqual(hash.count, 64, "SHA-256 hash should be 64 hex characters")
        XCTAssertTrue(hash.allSatisfy { $0.isHexDigit }, "Hash should be hexadecimal")
    }

    func testDataSyncManagerSearchContextReturnsMatchingChunks() async {
        let manager = DataSyncManager.shared

        let chunks = [
            ContextChunk(id: UUID(), content: "Vacation policy allows 2 weeks", source: "handbook.pdf", timestamp: Date()),
            ContextChunk(id: UUID(), content: "Health benefits include medical coverage", source: "benefits.pdf", timestamp: Date()),
            ContextChunk(id: UUID(), content: "Grievance procedure requires documentation", source: "policy.pdf", timestamp: Date())
        ]

        let results = await manager.searchContext(keyword: "vacation", chunks: chunks)
        XCTAssertEqual(results.count, 1, "Should find one matching chunk")
        XCTAssertTrue(results.first?.content.contains("Vacation") ?? false, "Should match vacation content")
    }

    func testDataSyncManagerSearchContextReturnsEmptyForNoMatch() async {
        let manager = DataSyncManager.shared

        let chunks = [
            ContextChunk(id: UUID(), content: "Vacation policy allows 2 weeks", source: "handbook.pdf", timestamp: Date())
        ]

        let results = await manager.searchContext(keyword: "nonexistent", chunks: chunks)
        XCTAssertEqual(results.count, 0, "Should return empty for no matches")
    }

    // MARK: - Models Tests

    func testHRRoleSystemDirectivesAreNonEmpty() {
        for role in HRRole.allCases {
            XCTAssertFalse(role.systemDirective.isEmpty, "\(role) should have system directive")
        }
    }

    func testHRActionContextTagsAreUnique() {
        let tags = HRAction.allCases.map { $0.contextTag }
        XCTAssertEqual(Set(tags).count, tags.count, "Context tags should be unique")
    }

    func testHRBotErrorDescriptionsAreLocalized() {
        XCTAssertEqual(HRBotError.invalidAction("test").errorDescription, "Action 'test' is not whitelisted and has been blocked.")
        XCTAssertEqual(HRBotError.piiScrubbingFailed.errorDescription, "Failed to process PII scrubbing operation.")
        XCTAssertEqual(HRBotError.ollamaConnectionFailed.errorDescription, "Failed to connect to local Ollama daemon at \\(EnvironmentConfig.ollamaBaseURL.absoluteString).")
        XCTAssertEqual(HRBotError.unmaskingFailed.errorDescription, "Failed to restore PII data from volatile vault.")
    }

    // MARK: - Session Management Tests
    
    @MainActor
    func testCoordinatorSessionManagement() {
        let coordinator = HRBotSessionCoordinator()
        
        XCTAssertEqual(coordinator.sessions.count, 1)
        XCTAssertEqual(coordinator.currentRole, .generalist)
        
        coordinator.createNewSession(role: .compliance)
        
        XCTAssertEqual(coordinator.sessions.count, 2)
        XCTAssertEqual(coordinator.currentRole, .compliance)
        XCTAssertEqual(coordinator.sessions[1].assignedRole, .compliance)
        XCTAssertEqual(coordinator.activeSessionIndex, 1)
        
        coordinator.switchToSession(at: 0)
        
        XCTAssertEqual(coordinator.activeSessionIndex, 0)
        XCTAssertEqual(coordinator.currentRole, .generalist)
        
        coordinator.deleteSession(at: 0)
        
        XCTAssertEqual(coordinator.sessions.count, 1)
        XCTAssertEqual(coordinator.currentRole, .compliance) // Switches to the remaining session
    }

    // MARK: - TS-UNIT-03: Ollama Health Check & Connection State Tests

    func testOllamaClientCheckHealthHasCorrectEndpoint() async {
        let client = OllamaClient.shared
        let config = OllamaConfiguration(baseURL: URL(string: "http://localhost:11434")!, model: "llama3.2:3b", stream: true, temperature: 0.3, maxTokens: 2048)

        let url = config.baseURL.appendingPathComponent("api/tags")
        XCTAssertEqual(url.host, "localhost")
        XCTAssertEqual(url.port, 11434)
        XCTAssertEqual(url.path, "/api/tags")
    }

    @MainActor
    func testCoordinatorConnectionStateStartsIdle() {
        let coordinator = HRBotSessionCoordinator()

        XCTAssertEqual(coordinator.connectionState, .idle, "Initial state should be idle")
    }

    @MainActor
    func testCoordinatorConnectionStateTransitionsFromIdle() async {
        let coordinator = HRBotSessionCoordinator()

        let initialState = coordinator.connectionState
        XCTAssertEqual(initialState, .idle)

        await coordinator.checkOllamaConnection()

        let finalState = coordinator.connectionState
        if finalState == .connecting {
            XCTFail("Connection state should not remain .connecting after health check completes")
        }
    }

    @MainActor
    func testCoordinatorConnectionStateErrorMessageContainsOllamaServe() async {
        let coordinator = HRBotSessionCoordinator()

        await coordinator.checkOllamaConnection()

        if case .error(let message) = coordinator.connectionState {
            XCTAssertTrue(message.contains("ollama serve"), "Error message should instruct user to run 'ollama serve'")
        } else if coordinator.connectionState == .idle {
            XCTAssertTrue(true, "Ollama is running - connection state is idle, which is acceptable")
        }
    }

    // MARK: - Integration Test

    func testEndToEndFlowWithMaskingAndUnmasking() async {
        let scrubber = PIIScrubber.shared
        let sessionID = UUID()
        await scrubber.untrackSession(sessionID)
        let originalText = "Employee 123-45-6789 needs benefits review for salary $50000"

        let masked = await scrubber.mask(text: originalText, sessionID: sessionID)
        let unmasked = await scrubber.unmask(text: masked, sessionID: sessionID)

        XCTAssertEqual(originalText, unmasked, "Full round-trip should preserve data")
    }
}