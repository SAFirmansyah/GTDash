# Gran Turismo 7 Racing Dashboard (GTDash)
## Complete Technical Specification & Implementation Blueprint

---

## 1. Project Overview & Vision

**GTDash** is a low-latency, real-time telemetry racing dashboard designed for mobile devices (smartphones and tablets) operating in landscape orientation. It communicates wirelessly with a PlayStation 4 or PlayStation 5 running **Gran Turismo 7 (GT7)** over the local subnet, and integrates with **Apple Watch** for real-time driver biometrics.

The dashboard replicates the visual clarity, ergonomic layout, and data density of real-world GT3 / LMP1 digital dashes (such as MoTeC D153, Bosch DDU 10, or Cosworth displays), providing sim racers with essential telemetry, tactical fuel/tyre strategy, and live driver vitals (Heart Rate BPM) at a glance without cluttering their main game screen or VR view.

---

## 2. Telemetry Architecture & Network Protocol

### 2.1 Networking Principles (PS5 ⟷ iPhone)
* **Protocol:** UDP (User Datagram Protocol), IPv4.
* **Ports:**
  * **Outbound Heartbeat Port:** `33739` (Port on PlayStation where client pings the game).
  * **Inbound Telemetry Port:** `33740` (Port on mobile device where PlayStation sends 60Hz telemetry stream).
* **Same Subnet Operation:**
  * The PS5 and the phone must reside on the same IP subnet (e.g., `192.168.1.0/24`).
  * **Ethernet + Wi-Fi Coexistence:** Even when the PS5 is wired to the router via LAN Ethernet cable and the phone is connected via 5GHz/2.4GHz Wi-Fi, standard home routers bridge these interfaces into one seamless local area network.
  * *Constraint Check:* Router must not have "Client Isolation" or "Guest Network Isolation" enabled.
* **Handshake & Heartbeat Lifecycle:**
  1. The client opens a UDP socket bound to port `33740`.
  2. The client sends a heartbeat message to the PS5's IP on port `33739`.
     * **Heartbeat packet types:**
       * `'A'`: Requests Standard Telemetry (296 bytes).
       * `'B'` or `'~'`: Requests Extended Motion Telemetry (316 bytes).
       * `'C'`: Requests Extended Telemetry including Tyre Surface Types (368 bytes).
     * **Recommended:** Heartbeat `'C'` to access the richest data payload available.
  3. The heartbeat must be refreshed periodically (every 1 to 10 seconds). If no heartbeat is received within ~16 seconds, GT7 terminates the telemetry stream.
  4. GT7 begins streaming encrypted UDP packets directly back to the client at **60 packets per second (60 Hz)**.

### 2.2 Discovery Mechanism
* **Subnet Broadcast Discovery:** Client broadcasts a heartbeat to `255.255.255.255` or subnet broadcast (e.g. `192.168.1.255`) on port `33739`. When GT7 receives this, it replies directly to the client's IP on port `33740`, allowing zero-config automatic discovery.
* **Manual IP Fallback:** A settings screen allowing manual input of the PlayStation's IP address (found in PS5 *Settings > Network > View Connection Status*).

### 2.3 Cryptography & Packet Decryption (Salsa20)
GT7 telemetry packets are encrypted using the **Salsa20 stream cipher**:
* **Cipher Key:** Fixed 32-byte ASCII string:
  ```
  "Simulator Interface Packet GT7 ver 0.0"
  (Byte length 32: 0x53, 0x69, 0x6d, 0x75, ... 0x30, 0x20)
  ```
* **Nonce / Initialization Vector (IV):**
  * Extracted from the raw received packet at offset `0x40` (4 bytes, little-endian `iv1`).
  * Calculate `iv2 = iv1 ^ 0xDEADBEAF`.
  * The 8-byte Salsa20 nonce is formed by appending `iv2` (4 bytes) and `iv1` (4 bytes).
* **Decryption & Verification:**
  * The entire packet is decrypted using Salsa20 XOR stream.
  * Successful decryption is validated by checking the 4-byte magic number at offset `0x00`:
    * Magic: `0x47375330` in little-endian (`"G7S0"` in ASCII).
    * If magic does not match, the packet is corrupted or dropped.

---

## 3. Driver Biometrics: Apple Watch Heart Rate (BPM) Integration

To monitor real-time driver stress, focus, and heart rate exertion during intense stints, battles, or hot laps, the dashboard pairs with an **Apple Watch** companion workout service.

### 3.1 Why Apple Watch Requires a Companion Workout Session
* Passive HealthKit sampling on iOS only reads background heart rate every 5 to 15 minutes to preserve battery.
* To achieve **continuous real-time streaming (1 Hz / ~1 update per second)**, the app initiates an active `HKWorkoutSession` on watchOS with an `HKLiveWorkoutBuilder`.
* This powers up the optical photoplethysmography (PPG) sensors for continuous sampling throughout the sim racing session.

### 3.2 Data Pipeline (Watch ⟷ iPhone)
```
+-------------------------------------------------------------+
|                     Apple Watch (watchOS)                   |
|  - HealthKit Workout Session (Activity: .other / .racing)   |
|  - HKLiveWorkoutBuilder continuous PPG sampling (~1 Hz)     |
|  - WatchConnectivity (WCSession: interactive live message)   |
+------------------------------+------------------------------+
                               | Live BPM (JSON / Dict payload)
                               v
+-------------------------------------------------------------+
|                     iPhone App (iOS Dashboard)              |
|  - WCSessionDelegate listening for live biometric events     |
|  - Real-time BPM state publisher with zone classifier        |
|  - Visual pulse animation & telemetry overlay               |
+-------------------------------------------------------------+
```

### 3.3 Heart Rate Zones & Visual Cues
* **Zone 1 - Calm / Staging (<100 BPM):** Cyan / Muted Gray indicator.
* **Zone 2 - Moderate / Focus (100–129 BPM):** Electric Green.
* **Zone 3 - Aerobic / Stint Battle (130–149 BPM):** Amber / Warm Yellow.
* **Zone 4 - Threshold / Overtake Pressure (150–169 BPM):** Bright Orange.
* **Zone 5 - Maximum Exertion / Crash Avoidance (>170 BPM):** Flashing Crimson Red.
* **Micro-interaction:** The heart icon pulses dynamically at the actual measured frequency (`60 / BPM` seconds per pulse cycle).

---

## 4. UI Layout & Zone Breakdown (Landscape Racing HUD)

```
+-------------------------------------------------------------------------------------------------------------------+
|                                                     TOP BAR                                                       |
|                     [SHIFT LED STRIP]            [RPM: 7420]          [LIGHTS]          [♥ 138 BPM]               |
|                   [o o o o o o o o o o]                               [LO/HI/HAZ]       [Zone 3: Focus]           |
+-----------------------------------+-----------------------------------------------+-------------------------------+
|            LEFT ZONE              |                  CENTER ZONE                  |          RIGHT ZONE           |
|                                   |                                               |                               |
|  RACE & LAP STATUS                |                     GEAR                      |  LAP TIMINGS                  |
|  Position:   P3 / 16              |                                               |  Prev Lap:   1:34.281         |
|  Current:    Lap 4 / 15           |                      4                        |  Best Lap:   1:33.850         |
|  Laps Left:  11 Laps              |                                               |                               |
|                                   |               SUGGESTED GEAR: [ 3 ]           |  FUEL STRATEGY                |
|  TYRE TEMPS (°C)                  |                                               |  Qty:         42.5 L  (58%)   |
|  +-------------+-------------+    |                     SPEED                     |  Per Lap:     2.85 L/lap      |
|  | FL: 84°C    | FR: 86°C    |    |                                               |  Laps Left:   14.9 Laps       |
|  | [|||||   ]  | [|||||   ]  |    |                   218  KM/H                   |                               |
|  +-------------+-------------+    |                                               |  PEDAL INPUT METRICS          |
|  | RL: 82°C    | RR: 85°C    |    |             LIVE DELTA (vs BEST)              |  Throttle: [||||||||||] 100%  |
|  | [|||||   ]  | [|||||   ]  |    |                   -0.245                      |  Brake:    [          ]   0%  |
|  +-------------+-------------+    |         (Green Faster / Red Slower)           |                               |
|  Surface: Tarmac / Tarmac         |                                               |  G-FORCE ACCELERATION         |
|  Tread Wear & Grip Status         |        TRACK ELEVATION / G-FORCE ACCEL        |  Lateral: +0.85G | Long: -1.2G|
+-----------------------------------+-----------------------------------------------+-------------------------------+
| BOTTOM STATUS: PS5: 192.168.1.45 | Status: IN RACE | Packet: 14,820 (60Hz) | Watch: CONNECTED (138 BPM)           |
+-------------------------------------------------------------------------------------------------------------------+
```

---

## 5. Telemetry & Data Field Matrix

| Screen Area | Component | Source Type | Underlying Protocol / Method |
| :--- | :--- | :--- | :--- |
| **Top** | **Shift LED Bar** | **Native + Logic** | Offset `0x88` (`short` MinAlertRPM) and `0x8A` (`short` MaxAlertRPM). LEDs illuminate progressively; rev limiter alert triggers full-strip flashing. |
| **Top** | **RPM** | **Native UDP** | Offset `0x3C` (`float` engine RPM). |
| **Top** | **Lights Status** | **Native UDP** | Offset `0x8E` (SimulatorFlags): Bit 7 (`LightsActive`), Bit 8 (`HighBeamActive`), Bit 9 (`LowBeamActive`), Bit 6 (`HandBrakeActive`). |
| **Top** | **Heart Rate (BPM)** | **Apple Watch (Live)** | HealthKit `HKWorkoutSession` on watchOS with `HKLiveWorkoutBuilder` streamed over `WatchConnectivity` (~1 Hz). |
| **Center** | **Current Gear** | **Native UDP** | Offset `0x90` (bits 0-3: `0`=Reverse, `1-8`=1st-8th, `15`=Neutral). |
| **Center** | **Suggested Gear** | **Native UDP** | Offset `0x90` (bits 4-7: downshift recommendation, `15`=none). |
| **Center** | **Speed** | **Native UDP** | Offset `0x4C` (`float` m/s). Formula: `m/s * 3.6` (km/h) or `* 2.23694` (mph). |
| **Center** | **Live Delta** | **Derived (vs Best)** | Real-time differential against the **session's best lap** track spline ($\Delta = t_{\text{current}} - t_{\text{session\_best}}$). |
| **Left** | **Current Position** | **Native UDP** | Offset `0x84` (`short` PreRaceStartPositionOrQualiPos / Current Position) and Offset `0x86` (`short` Total Positions / Cars on Track). Rendered as `P{pos} / {total}`. |
| **Left** | **Current Lap** | **Native UDP** | Offset `0x74` (`short` LapCount). Rendered as `Lap {current} / {total}`. |
| **Left** | **Laps Left** | **Native + Derived** | Offset `0x76` (`short` LapsInRace) minus `LapCount`. Computes remaining race distance. |
| **Left** | **Tyre Temperatures** | **Native UDP** | 4 floats at offset `0x60`: FL (`0x60`), FR (`0x64`), RL (`0x68`), RR (`0x6C`) in °C. Color-coded: Blue (<75°C), Green (80-100°C optimal), Red (>115°C overheating). |
| **Left** | **Tyre Surface Type** | **Native UDP (Packet C)**| Offset `0x158` (Packet C): 4-character array `surfaceType[4]` indicating Tarmac (`T`), Curb/Kerb (`C`), or Dirt/Grass (`D`). |
| **Right** | **Prev Lap Time** | **Native UDP** | Offset `0x7C` (`int32` milliseconds, `LastLapTime`). Rendered as `m:ss.fff`. |
| **Right** | **Best Lap Time** | **Native UDP** | Offset `0x78` (`int32` milliseconds, `BestLapTime`). Rendered as `m:ss.fff`. |
| **Right** | **Fuel Quantity** | **Native UDP** | Offset `0x44` (`float` current fuel in liters) and `0x48` (`float` fuel capacity in liters). Displayed as liters and percentage. |
| **Right** | **Fuel Per Lap** | **Derived** | Computed at the completion of each lap: `Fuel_At_Lap_Start - Fuel_At_Lap_End`. Maintained as a running average. |
| **Right** | **Fuel Laps Left** | **Derived** | `CurrentFuel / AverageFuelPerLap`. Includes low-fuel warning threshold (< 1.5 laps). |
| **Right** | **Pedal Inputs** | **Native UDP** | Offset `0x91` (`Throttle`, 0-255) & Offset `0x92` (`Brake`, 0-255). Displayed as reactive vertical/horizontal bars. |

---

## 6. Live Delta Engine (Comparison Against Session Best Lap)

### 6.1 Concept & Session Reference Baseline
The live delta provides continuous micro-second feedback comparing the driver's current lap pace directly against the **fastest lap completed in the current session** (`BestLapTime` from offset `0x78`).

* **Session Initialization (Lap 1):** During the out-lap or first flying lap before any completed lap exists, the delta display renders `--.---`.
* **Benchmark Establishment:** As soon as the first clean lap is completed, its track trajectory and sector timeline become the active reference benchmark.
* **Automatic Benchmark Promotion:** Whenever the player crosses the finish line with a new session best (`LastLapTime < BestLapTime`), the engine promotes this new lap to be the reference spline for all subsequent laps.

### 6.2 Mathematical Model & Spline Interpolation
1. **Cumulative Distance Progress ($s$):**
   The car's position $(x, y, z)$ is sampled at 60 Hz and mapped into cumulative distance along the circuit:
   $$s_k = s_{k-1} + \sqrt{(x_k - x_{k-1})^2 + (y_k - y_{k-1})^2 + (z_k - z_{k-1})^2}$$
2. **Best Lap Timeline ($t_{\text{best}}(s)$):**
   During the session's best lap, elapsed time $t$ is recorded as a monotonic function of cumulative track distance $s$.
3. **Real-Time Delta Evaluation:**
   At distance $s$ along the current lap, the live delta is:
   $$\Delta(s) = t_{\text{current}}(s) - t_{\text{best}}(s)$$
4. **Visual Color Output:**
   * **$\Delta < 0$ (Green):** Ahead of session best pace (e.g., `-0.312s`).
   * **$\Delta > 0$ (Red):** Slower than session best pace (e.g., `+0.420s`).
   * **$\Delta = 0$ (Neutral):** Even with session best.

---

## 7. Technology Stack & Architecture

### 7.1 Target Platforms
* **iOS / iPadOS App:** iOS 17+ / iPadOS 17+ (Landscape locked display).
* **watchOS Companion App:** watchOS 10+ (Background/Active HealthKit live workout session).
* **Language:** Swift 5.10 / Swift 6.
* **UI Framework:** SwiftUI (utilizing high-performance Canvas and Shape paths for smooth 60fps gauge rendering).

### 7.2 Architecture Diagram
```
  +-----------------------------------+     +-----------------------------------+
  |      PS5 (Gran Turismo 7)         |     |       Apple Watch (watchOS)       |
  |  - Encrypted UDP Stream (60 Hz)   |     |  - HKWorkoutSession (.racing)     |
  |  - Port 33740                     |     |  - WCSession live stream (~1 Hz)  |
  +-----------------+-----------------+     +-----------------+-----------------+
                    | UDP Packets                             | WatchConnectivity
                    v                                         v
  +-----------------------------------------------------------------------------+
  |                                iPhone / iPad App                            |
  |                                                                             |
  |  [ GT7NetworkReceiver ]                 [ WatchConnectivityService ]        |
  |    • Salsa20 Decrypter (sub-ms)           • Live BPM Stream Handler         |
  |    • 60Hz Binary Struct Parser            • Heart Rate Zone Classifier      |
  |    • Magic 0x47375330 check                                                 |
  |              │                                         │                    |
  |              └────────────────────┬────────────────────┘                    |
  |                                   v                                         |
  |                       [ TelemetryCoordinator ]                              |
  |                         • Lap Math & Fuel Calculator                        |
  |                         • Session Best Spline Live Delta                    |
  |                         • Heartbeat Scheduler (10s)                         |
  |                                   │                                         |
  |                                   v                                         |
  |                       [ DashboardViewModel ]                                |
  |                         • 60fps/30fps Throttled Combine State               |
  |                                   │                                         |
  |                                   v                                         |
  |                     [ Landscape SwiftUI Racing HUD ]                        |
  |        • Center: Gear, Speed, Live Delta (vs Best Lap)                      |
  |        • Top: Shift LEDs, RPM, Lights, ♥ BPM Vitals                         |
  |        • Left: Position (P/Total), Current Lap, Laps Left, 4x Tyre Temps    |
  |        • Right: Lap Timings, Fuel Strategy, Pedal Input Bars                |
  +-----------------------------------------------------------------------------+
```

### 7.3 Key Frameworks & Privileges
1. **`Network.framework`:** Low-latency UDP socket listening (`NWListener`) and heartbeat pinging (`NWConnection`).
2. **`HealthKit` (`HKHealthStore`, `HKWorkoutSession`, `HKLiveWorkoutBuilder`):** Real-time biometric sensor sampling on Apple Watch.
3. **`WatchConnectivity` (`WCSession`):** Bidirectional low-latency data bridge between Watch and iPhone.
4. **Pure Swift Salsa20 Cipher:** Sub-millisecond packet decryption with zero external C/Obj-C dependencies.
5. **Privacy Entitlements (`Info.plist`):**
   * `NSLocalNetworkUsageDescription`: Required for iOS to accept UDP packets from the PS5.
   * `NSHealthShareUsageDescription` & `NSHealthUpdateUsageDescription`: Required for HealthKit heart rate reading.

---

## 8. Design System & Aesthetics (Premium Sim-Racing Feel)

### 8.1 Color Palette
* **Background:** Deep OLED Black (`#08090C`) with subtle dark carbon cards (`#12151B`).
* **Accents & Telemetry Glow:**
  * **Shift LEDs:** Progressive gradient:
    * 0% - 60%: Electric Green (`#00E676`)
    * 60% - 85%: Vivid Amber (`#FFB300`)
    * 85% - 98%: Racing Red (`#FF1744`)
    * >98% (Rev Limit Alert): Blinking Magenta / Cyan (`#E040FB` / `#00E5FF`)
  * **Tyre Temperatures:**
    * Cold (<70°C): Ice Blue (`#2979FF`)
    * Optimal (75°C - 100°C): Pure Racing Green (`#00E676`)
    * Overheating (>105°C): Warning Red/Orange (`#FF3D00`)
  * **Delta Time:**
    * Negative (Faster than best): Emerald Green (`#00E676`)
    * Positive (Slower than best): Crimson Red (`#FF1744`)
  * **Heart Rate Vitals:**
    * Rest (<100 BPM): Cyan / Neutral (`#40C4FF`)
    * Elevated (100–140 BPM): Emerald Green / Amber (`#00E676` / `#FFB300`)
    * High Exertion (>150 BPM): Crimson Red (`#FF1744`)
* **Typography:** Monospaced, high-legibility racing font style (`SF Pro Rounded`, `SF Compact`, with `.monospacedDigit()`).

---

## 9. Project Roadmap & Implementation Phases

### Phase 1: Specifications & Network Skeleton (Current Phase)
- [x] Complete technical requirements, telemetry mapping, and Apple Watch biometric integration document.
- [ ] Implement standalone Salsa20 Swift decrypter and binary packet parser.
- [ ] Implement UDP socket heartbeat sender and packet receiver.
- [ ] Build synthetic mock telemetry generator for offline testing.

### Phase 2: Biometrics & Core Telemetry Engine
- [ ] Implement `WatchConnectivityManager` for live Apple Watch BPM pairing.
- [ ] Create lightweight companion watchOS workout session app (`HKLiveWorkoutBuilder`).
- [ ] Packet validation against magic `0x47375330`.
- [ ] Data unpacker for Packet types A, B, and C.
- [ ] Lap timing, lap history, and fuel consumption calculation engine.
- [ ] Coordinate-based track delta calculator.

### Phase 3: Landscape SwiftUI Dashboard UI
- [ ] Center module: Massive Gear indicator, Speedometer, Suggested Gear, and Delta gauge.
- [ ] Top module: Shift LED progressive bar, Digital RPM, Active Lights, Status indicators, and Animated Heart Rate BPM badge.
- [ ] Left module: Position tracker (P/Total), Lap counter & Laps remaining, 4-Wheel Tyre temperature card.
- [ ] Right module: Lap time board (Last/Best), Fuel strategy module, and Pedal input bars.

### Phase 4: Network Pairing & Polish
- [ ] Subnet auto-discovery and manual IP address settings view.
- [ ] Connection state indicators (Disconnected, Searching, Handshake Active, In Race, Paused).
- [ ] Screen wake lock (`UIApplication.shared.isIdleTimerDisabled = true`) during racing sessions.
- [ ] Haptic feedback on shift point (optional iPhone Taptic Engine pulse).
