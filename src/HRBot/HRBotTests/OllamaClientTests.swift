//
//  OllamaClientTests.swift
//  HRBotTests
//

import XCTest
@testable import HRBot

final class OllamaClientTests: XCTestCase {
    
    func testOllamaConfigurationDefaults() {
        let config = OllamaConfiguration()
        XCTAssertEqual(config.baseURL.absoluteString, EnvironmentConfig.ollamaBaseURL.absoluteString)
        XCTAssertEqual(config.model, EnvironmentConfig.defaultModelName)
        XCTAssertEqual(config.temperature, EnvironmentConfig.defaultTemperature)
        XCTAssertEqual(config.maxTokens, EnvironmentConfig.maxTokens)
        XCTAssertTrue(config.stream)
    }
    
    func testOllamaClientInitialization() {
        let client = OllamaClient.shared
        XCTAssertNotNil(client)
    }
}
