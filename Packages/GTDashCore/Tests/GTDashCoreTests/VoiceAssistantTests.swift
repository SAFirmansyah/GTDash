import XCTest
@testable import GTDashCore

final class VoiceAssistantTests: XCTestCase {

    func testTopicDetection() {
        XCTAssertEqual(TelemetryPacker.detectTopic(from: "How is my fuel level?"), .fuel)
        XCTAssertEqual(TelemetryPacker.detectTopic(from: "What are my tyre temperatures?"), .tyres)
        XCTAssertEqual(TelemetryPacker.detectTopic(from: "Should I box this lap?"), .box)
        XCTAssertEqual(TelemetryPacker.detectTopic(from: "What is my gap to best lap?"), .gap)
        XCTAssertEqual(TelemetryPacker.detectTopic(from: "What position am I in?"), .position)
        XCTAssertEqual(TelemetryPacker.detectTopic(from: "How many laps left?"), .laps)
        XCTAssertEqual(TelemetryPacker.detectTopic(from: "Hello engineer"), .defaultFallback)
    }

    func testReactivePromptPackingFormat() {
        let snapshot = TelemetrySnapshot(
            lap: 18,
            lapsTotal: 30,
            fuelPct: 49.0,
            fuelLapsLeft: 4.5
        )

        let packedPrompt = TelemetryPacker.packReactive(question: "How is my fuel?", context: snapshot)

        XCTAssertTrue(packedPrompt.contains("### Context"))
        XCTAssertTrue(packedPrompt.contains("fuel_pct: 49"))
        XCTAssertTrue(packedPrompt.contains("fuel_laps_left: 4.5"))
        XCTAssertTrue(packedPrompt.contains("### Question\nHow is my fuel?"))
    }

    func testProactivePromptPackingFormat() {
        let snapshot = TelemetrySnapshot(
            tyreFL: 94,
            tyreFR: 88,
            tyreRL: 81,
            tyreRR: 79
        )

        let packedPrompt = TelemetryPacker.packProactive(triggerName: "tyre_overheating", context: snapshot)

        XCTAssertTrue(packedPrompt.contains("### Trigger: tyre_overheating"))
        XCTAssertTrue(packedPrompt.contains("tyre_fl: 94"))
        XCTAssertTrue(packedPrompt.contains("tyre_fr: 88"))
    }

    func testStubBackendResponse() async {
        let backend = StubVoiceAssistantBackend()
        let snapshot = TelemetrySnapshot(fuelPct: 15.0, fuelLapsLeft: 1.2)

        let reply = await backend.respond(to: "How is my fuel?", context: snapshot)
        XCTAssertTrue(reply.contains("Fuel is low"))
    }

    func testOnDeviceLLMBackendFallback() async {
        let backend = OnDeviceLLMBackend()
        let snapshot = TelemetrySnapshot()

        let reply = await backend.respond(to: "What position am I in?", context: snapshot)
        XCTAssertFalse(reply.isEmpty)
        XCTAssertTrue(reply.contains("position P16") || reply.contains("systems nominal"))
    }
}
