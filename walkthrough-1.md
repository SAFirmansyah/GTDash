# GTDashCore Package Implementation

I have successfully scaffolded and implemented the `GTDashCore` local Swift Package. This package acts as the standalone, testable business logic engine for the GTDash application, handling cryptography and byte parsing entirely separated from your UI and network layers.

Here's a breakdown of what was built:

## 1. Package Initialization
- [`Package.swift`](file:///Users/safirmansyah/Documents/ADA/GTDash/Packages/GTDashCore/Package.swift) was created to establish the standalone module target, explicitly supporting iOS 17 and watchOS 10.

## 2. Cryptography Engine
- [`Salsa20.swift`](file:///Users/safirmansyah/Documents/ADA/GTDash/Packages/GTDashCore/Sources/GTDashCore/Crypto/Salsa20.swift): A pure Swift implementation of the Salsa20 cipher.
  - Implements the GT7-specific encryption key.
  - Crucially implements the dynamic XOR initialization vector constant based on the requested packet type (`.standard`, `.motionB`, `.motionTilde`), fixing the garbage-data issues for extended packets!

## 3. Telemetry Models
- [`GT7Packet.swift`](file:///Users/safirmansyah/Documents/ADA/GTDash/Packages/GTDashCore/Sources/GTDashCore/Models/GT7Packet.swift): A direct mapping structure for the binary offsets defined in the specification, ranging from Position (`0x04`) to extended variables (`0x158`).
- [`TelemetryFrame.swift`](file:///Users/safirmansyah/Documents/ADA/GTDash/Packages/GTDashCore/Sources/GTDashCore/Models/TelemetryFrame.swift): A clean, strongly-typed snapshot model. This is the model the UI will actually consume (e.g. converting 0-255 inputs to Percentages, parsing the race flags).

## 4. Parsers
- [`SimulatorFlagsParser.swift`](file:///Users/safirmansyah/Documents/ADA/GTDash/Packages/GTDashCore/Sources/GTDashCore/Parsers/SimulatorFlagsParser.swift): Extracts the bitwise boolean states from offset `0x8E`, natively surfacing `TCS Active`, `Paused`, `Lights`, and `RevLimiterAlertActive`.
- [`PacketParser.swift`](file:///Users/safirmansyah/Documents/ADA/GTDash/Packages/GTDashCore/Sources/GTDashCore/Parsers/PacketParser.swift): The engine that ties it all together. It takes raw bytes, decrypts them with Salsa20, maps memory offsets into `GT7Packet`, verifies the `G7S0` magic signature, and returns a fully consumable `TelemetryFrame`.

> [!TIP]
> Because this is an isolated Swift package, you can write unit tests for the decryptor and parser right now using mock encrypted data, without needing to touch Xcode's simulator or build UI!

## Next Steps
The core parser is ready to accept bytes! The next logical step would be to build the `NWListener` UDP receiver in the iOS App target to actually catch the packets from the PS5 and pass them into this `PacketParser`.
