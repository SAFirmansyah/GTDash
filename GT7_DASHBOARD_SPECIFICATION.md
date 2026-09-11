# Gran Turismo 7 Racing Dashboard (GTDash)
## Complete Technical Specification & Implementation Blueprint

*Rev. 2 — adds extended packet field coverage (B/`~`/C), tyre-wear estimation caveat, and multi-source heart rate architecture (BLE Direct / Apple Watch / HealthKit Passive).*

---

## 1. Project Overview & Vision

**GTDash** is a low-latency, real-time telemetry racing dashboard designed for mobile devices (smartphones and tablets) operating in landscape orientation. It communicates wirelessly with a PlayStation 4 or PlayStation 5 running **Gran Turismo 7 (GT7)** over the local subnet, and integrates with wearable heart rate hardware (BLE chest straps/armbands, Apple Watch, or other HealthKit-synced devices) for real-time driver biometrics — see §3 for the multi-source architecture.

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
       * `'B'`: Requests Extended Motion Telemetry (316 bytes). Uses IV XOR constant `0xDEADBEEF` (note: differs from Packet A's constant — see §2.3). Adds 5 floats: `WheelRotationRadians`, an unidentified filler float (direction-related, possibly lateral slip angle), `Sway`, `Heave`, `Surge`.
       * `'~'`: A separate Extended Motion variant (316 bytes). Uses its own IV XOR constant `0x55FABB4F`. Adds the same style of motion fields as `'B'` plus surface-type-adjacent extensions; treat as a distinct packet layout from `'B'`, not an alias of it.
       * `'C'`: Requests Extended Telemetry including per-wheel Tyre Surface Type (368 bytes).
     * **Recommended:** Heartbeat `'C'` to access the richest data payload available, including per-wheel surface type. If motion-rig-style fields (sway/heave/surge) are also needed, a future revision should support requesting `'C'` and falling back to `'B'`/`'~'` per-session, since only one heartbeat type is honored per session.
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
  * Calculate `iv2 = iv1 ^ XOR_CONSTANT`, where `XOR_CONSTANT` depends on the heartbeat/packet type requested:
    * Packet `'A'`: `0xDEADBEAF`
    * Packet `'B'`: `0xDEADBEEF` (note the single-letter difference from `'A'` — easy to mistype)
    * Packet `'~'`: `0x55FABB4F`
    * Packet `'C'`: `0xDEADBEAF` (same as `'A'`)
  * The 8-byte Salsa20 nonce is formed by appending `iv2` (4 bytes) and `iv1` (4 bytes).
  * **Implementation note:** the decrypter must know which heartbeat type was sent for the current session so it applies the matching XOR constant — a single hardcoded constant across all packet types will silently produce garbage for `'B'` and `'~'` packets.
* **Decryption & Verification:**
  * The entire packet is decrypted using Salsa20 XOR stream.
  * Successful decryption is validated by checking the 4-byte magic number at offset `0x00`:
    * Magic: `0x47375330` in little-endian (`"G7S0"` in ASCII).
    * If magic does not match, the packet is corrupted or dropped.

### 2.4 Pre-Race Setup & Connection Screen (App Opener)

Before the racing HUD (§4) loads, the app opens to a **Setup/Connection screen** — this is the first thing the user sees, and its job is to get a validated telemetry stream flowing before handing off to the dashboard.

**Screen elements:**
* **PS5 IP / Server Address field** — manual text entry, pre-filled with the last successfully-connected address (persisted locally) if one exists. This is a **first-class input, not just a fallback**: because the actual telemetry stream is unicast (GT7 replies directly to whoever sent the heartbeat) rather than broadcast, manual entry is what makes cross-subnet setups work — e.g. the PS5 and phone sitting on different subnets/VLANs within the same routed network, where auto-discovery's broadcast can't reach across the subnet boundary but a direct unicast heartbeat to the known IP still can (see the cross-subnet breakdown below).
* **Auto-Discover button** — triggers the subnet broadcast discovery flow (§2.2); populates the IP field automatically if a PS5 responds. Only works when both devices share a broadcast domain — this is the narrower-coverage option, not the primary one.
* **Test Connection button** — sends a heartbeat (§2.1) to the entered/discovered IP and waits for a valid decrypted response (magic number check, §2.3) without yet committing to the full dashboard flow. This lets the user confirm connectivity before GT7 is even in a race.
* **Persistent Connection Status indicator** — a status badge/label visible on screen at all times (not just during an active Test/Connect action), reflecting the current state from the table below (e.g. "Not Connected" / "Testing…" / "Connected — 12ms" / "Failed: Timeout"). This gives the user an at-a-glance read of connectivity health without needing to tap anything.
* **Heart Rate Source picker** — same BLE Direct / Apple Watch / HealthKit Passive selection from §3.1, surfaced here so both data sources (telemetry + biometrics) are confirmed working before entering the HUD.
* **Connect & Launch button** — commits to the full heartbeat lifecycle (§2.1) and transitions to the racing dashboard once telemetry is flowing.

**Cross-subnet connectivity (why manual entry matters):**

| Scenario | Supported? | Notes |
| :--- | :--- | :--- |
| Same subnet | ✅ Auto-Discover or manual entry, either works | Standard home network case |
| Different subnets, same private/routed network (e.g. separate VLANs behind one router) | ✅ **Manual entry only** | Auto-Discover's broadcast doesn't cross subnet boundaries; a direct unicast heartbeat to the PS5's known IP does, as long as the router permits inter-subnet routing |
| Router has Client/AP Isolation enabled | ❌ Neither works | Isolation blocks device-to-device traffic regardless of entry method (§2.1) |
| Fully separate networks (e.g. phone on cellular data, PS5 at home) | ⚠️ Not supported as a spec'd feature | Would require port-forwarding on the home router and has real security exposure, since GT7's telemetry uses a fixed, publicly-known key with no authentication — out of scope for this app |

**Connection state machine:**

| State | Trigger | UI Treatment | Persistent Status Text |
| :--- | :--- | :--- | :--- |
| **Idle** | App launch, no prior connection attempt this session | IP field editable, all buttons enabled | "Not Connected" |
| **Discovering** | Auto-Discover tapped | Spinner/progress indicator; timeout after ~5s if no broadcast reply | "Searching…" |
| **Testing** | Test Connection tapped | Spinner; sends heartbeat and awaits one valid packet | "Testing…" |
| **Connected (Test OK)** | Valid packet received with correct magic number | Green checkmark + measured round-trip latency; Connect & Launch button enabled/highlighted | "Connected — {X}ms" |
| **Failed / Timeout** | No response within ~16s (matches the GT7 heartbeat timeout, §2.1), or magic number mismatch on every received packet | Red error state with a specific reason (see error handling below); Test Connection re-enabled | "Failed: {reason}" |
| **Connecting (Live)** | Connect & Launch tapped | Same as Testing, but on success transitions directly into the dashboard rather than staying on this screen | "Connecting…" |

**Error handling — the state should be specific, not a generic "failed":**
* **No response / timeout** — likely wrong IP, PS5 not running GT7, or a network/router issue (client isolation, different subnet). Surface the router "Client Isolation" hint from §2.1 directly in this state's message, since it's the most common real-world cause.
* **iOS Local Network permission not yet granted** — iOS will prompt for `NSLocalNetworkUsageDescription` on first UDP attempt; if denied, this state should detect the failure and deep-link to Settings rather than retrying silently.
* **Packets received but magic number never matches** — indicates a decryption bug (wrong XOR constant for the requested packet type, §2.3) rather than a network problem; this is a developer-facing state during testing, but worth keeping distinct in logs even post-launch.

**Persistence:** on a successful **Connect & Launch**, save the IP address locally so returning users skip straight to a pre-filled Idle state (or, optionally, auto-attempt a Test Connection on next app open before requiring a tap).

---

## 3. Driver Biometrics: Multi-Source Heart Rate (BPM) Integration

To monitor real-time driver stress, focus, and heart rate exertion during intense stints, battles, or hot laps, the dashboard supports **multiple interchangeable heart rate sources** so the feature is not gated behind owning an Apple Watch. A `HeartRateSource` abstraction lets the app plug in whichever source is available, with automatic fallback.

### 3.1 Source Priority & Selection
1. **BLE Direct (primary, recommended default)** — works with any standard Bluetooth Heart Rate Service chest strap or armband (Polar, Wahoo, Garmin HRM straps, generic BLE straps). No companion app or wearable ecosystem required.
2. **Apple Watch (optional, best latency if available)** — active `HKWorkoutSession` + `HKLiveWorkoutBuilder` pipeline, retained from the original design for users who have a Watch.
3. **HealthKit Passive Read (fallback)** — reads `HKQuantityType.heartRate` samples written into Apple Health by third-party apps (Garmin, Fitbit, Whoop, Oura, Polar, etc.). Lower refresh rate; used only when neither of the above is available.

The user selects or the app auto-detects the active source in Settings; the rest of the pipeline (zone classifier, pulse animation, telemetry overlay) is source-agnostic and consumes a single unified `HeartRateSample` stream regardless of origin.

### 3.2 Source A — BLE Direct (CoreBluetooth)
* Uses the standard Bluetooth SIG **Heart Rate Service**, not a proprietary protocol — works across brands.
  * Service UUID: `0x180D` (Heart Rate).
  * Characteristic `0x2A37` (Heart Rate Measurement) — mandatory, `Notify` property. Subscribe for continuous live BPM pushes, typically ~1 Hz.
  * Characteristic `0x2A38` (Body Sensor Location) — optional, `Read` property. Reports sensor placement (chest, wrist, finger, etc.) if the peripheral supports it.
* Implementation: `CoreBluetooth` — scan for peripherals advertising service `0x180D`, connect, discover the `0x2A37` characteristic, subscribe to notifications.
* **Coverage caveat:** devices like Whoop, Oura, and most Fitbits do **not** broadcast the open BLE Heart Rate Service continuously — they use proprietary protocols and only sync periodically to their own app/cloud. These require the HealthKit Passive Read fallback (§3.4) instead.
* **Privilege required:** `NSBluetoothAlwaysUsageDescription` in `Info.plist`.

### 3.3 Source B — Apple Watch (Active Workout Session)
* Passive HealthKit sampling on iOS only reads background heart rate every 5 to 15 minutes to preserve battery.
* To achieve **continuous real-time streaming (1 Hz / ~1 update per second)**, the app initiates an active `HKWorkoutSession` on watchOS with an `HKLiveWorkoutBuilder`.
* This powers up the optical photoplethysmography (PPG) sensors for continuous sampling throughout the sim racing session.

**Data Pipeline (Watch ⟷ iPhone):**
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
|  - Feeds into unified HeartRateSource pipeline                |
+-------------------------------------------------------------+
```

### 3.4 Source C — HealthKit Passive Read (Fallback)
* Queries `HKQuantityType.heartRate` samples already written to Apple Health by whatever app the user's wearable normally syncs with (Garmin Connect, Fitbit, Whoop, Oura, Polar Flow, etc.).
* No source-specific code required — any device that writes to Health becomes usable through the same HealthKit query.
* **Tradeoff:** update cadence depends entirely on how often the third-party app syncs to Health — anywhere from a few seconds to several minutes. This source should be visually flagged in the UI (e.g. a "delayed" badge) since it cannot drive a real-time pulsing heart icon the way BLE Direct or Watch can.

### 3.5 Heart Rate Zones & Visual Cues
* **Zone 1 - Calm / Staging (<100 BPM):** Cyan / Muted Gray indicator.
* **Zone 2 - Moderate / Focus (100–129 BPM):** Electric Green.
* **Zone 3 - Aerobic / Stint Battle (130–149 BPM):** Amber / Warm Yellow.
* **Zone 4 - Threshold / Overtake Pressure (150–169 BPM):** Bright Orange.
* **Zone 5 - Maximum Exertion / Crash Avoidance (>170 BPM):** Flashing Crimson Red.
* **Micro-interaction:** The heart icon pulses dynamically at the actual measured frequency (`60 / BPM` seconds per pulse cycle). When the active source is HealthKit Passive Read (§3.4), the pulse should animate at a fixed/generic rate rather than the literal measured frequency, since the underlying sample is stale by an unknown, variable amount and a literal-frequency pulse would misrepresent it as live.

---

## 4. UI Layout & Zone Breakdown (Landscape Racing HUD)

```
+-------------------------------------------------------------------------------------------------------------------+
|                                                     TOP BAR                                                       |
|                     [SHIFT LED STRIP]                                  [LIGHTS]          [♥ 138 BPM]               |
|                   [o o o o o o o o o o]                               [LO/HI/HAZ]       [Zone 3: Focus]           |
|                          RPM  [||||||||||||||||||||||||||          ] 7420 / 8500        [TCS]                     |
|                               |    |    |    |    |    |    |                                                     |
+-----------------------------------+-----------------------------------------------+-------------------------------+
|            LEFT ZONE              |                  CENTER ZONE                  |          RIGHT ZONE           |
|                                   |                                               |                               |
|  RACE & LAP STATUS                |                     GEAR                      |  LAP TIMINGS                  |
|  Position:   P3 / 16              |                                               |  Prev Lap:   1:34.281         |
|  Current:    Lap 4                |                      4                        |  Best Lap:   1:33.850         |
|  [Sprint]  Race Laps: 15          |                                               |                               |
|  [Endurance] Elapsed: 00:18:42    |                     SPEED                     |  FUEL STRATEGY                |
|  [Endurance] In-Game: 14:52       |                                               |  Qty:         58%             |
|  (mode auto-detected from         |                   218  KM/H                   |  Per Lap:     2.85 L/lap      |
|   LapsInRace, manual override)    |                                               |  Laps Left:   14.9 Laps       |
|                                   |             LIVE DELTA (vs BEST)              |                               |
|  TYRE TEMPS (°C)                  |                   -0.245                      |  PEDAL INPUT METRICS          |
|  +-------------+-------------+    |         (Green Faster / Red Slower)           |  Throttle: [||||||||||] 100%  |
|  | FL: 84°C    | FR: 86°C    |    |                                               |  Brake:    [          ]   0%  |
|  | [|||||   ]  | [|||||   ]  |    |                                               |  Boost: [----|++++++]  +62%   |
|  +-------------+-------------+    |                                               |                               |
|  | RL: 82°C    | RR: 85°C    |    |                                               |                               |
|  | [|||||   ]  | [|||||   ]  |    |                                               |                               |
|  +-------------+-------------+    |                                               |                               |
+-----------------------------------+-----------------------------------------------+-------------------------------+
| BOTTOM STATUS: PS5: 192.168.1.45 | Status: IN RACE | Packet: 14,820 (60Hz) | HR Source: BLE STRAP (138 BPM)       |
+-------------------------------------------------------------------------------------------------------------------+
```

---

## 5. Telemetry & Data Field Matrix

| Screen Area | Component | Source Type | Underlying Protocol / Method |
| :--- | :--- | :--- | :--- |
| **Top** | **Shift LED Bar** | **Native + Logic** | Offset `0x88` (`short` MinAlertRPM) and `0x8A` (`short` MaxAlertRPM) drive the progressive fill. The full-strip flashing rev-limit alert is driven by the `RevLimiterActive` flag (`SimulatorFlags`, offset `0x8E`), not inferred from RPM — see §5.2 for the combined logic. |
| **Top** | **RPM Bar** | **Native + Logic** | Offset `0x3C` (`float` engine RPM), filled left-to-right as a horizontal bar. Bar width is constant on screen; it is divided into gradation lines/segments scaled to the current car's maximum RPM, using `MaxAlertRPM` (offset `0x8A`) as the reference ceiling since GT7 does not expose a separate absolute-redline field. Segment count is fixed (e.g. every 1,000 RPM) and rescales automatically per car since `MaxAlertRPM` differs by vehicle. If `MaxAlertRPM` is ever unavailable/zero, fall back to dynamically scaling against the highest RPM observed so far in the current session. |
| **Top** | **Lights Status** | **Native UDP** | Offset `0x8E` (SimulatorFlags): Bit 7 (`LightsActive`), Bit 8 (`HighBeamActive`), Bit 9 (`LowBeamActive`), Bit 6 (`HandBrakeActive`). |
| **Top** | **Heart Rate (BPM)** | **Multi-Source (Live)** | Unified `HeartRateSource` stream — BLE Direct via CoreBluetooth (`0x180D`/`0x2A37`, primary), Apple Watch `HKWorkoutSession`/`HKLiveWorkoutBuilder` over `WatchConnectivity` (~1 Hz), or HealthKit passive read (fallback, variable latency). See §3. |
| **Center** | **Current Gear** | **Native UDP** | Offset `0x90` (bits 0-3: `0`=Reverse, `1-8`=1st-8th, `15`=Neutral). |
| **Center** | **Speed** | **Native UDP** | Offset `0x4C` (`float` m/s). Formula: `m/s * 3.6` (km/h) or `* 2.23694` (mph). |
| **Center** | **Live Delta** | **Derived (vs Best)** | Real-time differential against the **session's best lap** track spline ($\Delta = t_{\text{current}} - t_{\text{session\_best}}$). |
| **Left** | **Current Position** | **Native UDP** | Offset `0x84` (`short` PreRaceStartPositionOrQualiPos / Current Position) and Offset `0x86` (`short` Total Positions / Cars on Track). Rendered as `P{pos} / {total}`. |
| **Left** | **Current Lap** | **Native UDP** | Offset `0x74` (`short` LapCount). Rendered as `Lap {current}` in both modes. |
| **Left** | **Race Laps / Elapsed Time + In-Game Clock (toggle)** | **Native, or Native + Local Pausable Stopwatch** | See §5.3 — this slot swaps between **Race Laps** (`LapsInRace`, native, shown directly) for Sprint Mode and **Elapsed Time** (local stopwatch, frozen while `Paused` flag is set) + **In-Game Time of Day** (native, offset `0x80`) for Endurance Mode. Mode is auto-detected from `LapsInRace` with manual override. |
| **Left** | **In-Game Time of Day** | **Native UDP (Endurance Mode only)** | Offset `0x80` (`int32` `DayTimeProgression`, milliseconds). Displayed as a clock (`HH:MM`) alongside Elapsed Time in Endurance Mode only — see §5.3 for behavior and the Variable Time Speed Ratio caveat. |
| **Left** | **Tyre Temperatures** | **Native UDP** | 4 floats at offset `0x60`: FL (`0x60`), FR (`0x64`), RL (`0x68`), RR (`0x6C`) in °C. Color-coded: Blue (<75°C), Green (80-100°C optimal), Red (>115°C overheating). |
| **Right** | **Prev Lap Time** | **Native UDP** | Offset `0x7C` (`int32` milliseconds, `LastLapTime`). Rendered as `m:ss.fff`. |
| **Right** | **Best Lap Time** | **Native UDP** | Offset `0x78` (`int32` milliseconds, `BestLapTime`). Rendered as `m:ss.fff`. |
| **Right** | **Fuel Quantity** | **Native UDP** | Offset `0x44` (`float` current fuel in liters) and `0x48` (`float` fuel capacity in liters). Raw values used only to compute `current / capacity`; displayed as **percentage only** (liters value not shown in UI). |
| **Right** | **Fuel Per Lap** | **Derived** | Computed at the completion of each lap: `Fuel_At_Lap_Start - Fuel_At_Lap_End`. Maintained as a running average. |
| **Right** | **Fuel Laps Left** | **Derived** | `CurrentFuel / AverageFuelPerLap`. Includes low-fuel warning threshold (< 1.5 laps). |
| **Right** | **Pedal Inputs** | **Native UDP** | Offset `0x91` (`Throttle`, 0-255) & Offset `0x92` (`Brake`, 0-255). Displayed as reactive vertical/horizontal bars. |
| **Right** | **Boost Pressure** | **Native + Logic** | Offset `0x50` (`float` raw turbo boost). See §5.4 for the bar conversion and the ±100% normalization used for display. Gated by the `HasTurbo` flag (`SimulatorFlags` bit 4) — hidden or flatlined for naturally-aspirated cars. |

### 5.1 Confirmed Fields Not Yet Wired Into the UI (Build Backlog)

The community-reverse-engineered packet structure exposes considerably more than what's currently mapped to a screen zone above. These are confirmed available and worth considering for future phases:

| Category | Fields | Availability |
| :--- | :--- | :--- |
| **Position & motion** | World position (X/Y/Z), world velocity (X/Y/Z), rotation (pitch/yaw/roll), orientation relative to north, angular velocity (per axis), body height | Base packet (A/B/`~`/C) |
| **Powertrain (extra)** | Clutch, gear ratios (1st–8th), transmission RPM/top speed | Base packet |
| **Temperatures (extra)** | Oil temperature, oil pressure, water temperature | Base packet |
| **Suspension & wheels** | Tyre suspension height (per wheel), tyre radius (per wheel), wheel rotation speed / RPS (per wheel) — enables slip-ratio calculation (wheel speed vs. car speed) for a wheelspin/traction indicator | Base packet |
| **Extended motion** | Wheel rotation (radians), Sway, Heave, Surge, + one unidentified filler float (direction-related) | Packet `'B'` / `'~'` only |
| **Sequencing** | Packet ID / sequence counter — useful for detecting dropped or reordered UDP frames on WiFi | Base packet header (implementation-dependent; verify against reference parser before relying on it) |
| **Research: Unidentified Flags** | `SimulatorFlags` (offset `0x8E`) bits 12–15 are undocumented by the community — meaning unconfirmed. **Turn signal (indicator/blinker) state is not among the 12 confirmed flags** (in-race, paused, loading, in-gear, turbo, rev-limiter, handbrake, lights, low beam, high beam, ASM, TCS), so it either isn't broadcast at all, or is hiding in one of these unidentified bits. **Action before treating as a feature:** capture raw flag values while toggling the turn signal in-game; if one of bits 12–15 changes state consistently, that confirms it — otherwise, turn signal state should be treated as unavailable. | `SimulatorFlags`, unconfirmed |

**Recommendation:** the wheel-RPS-vs-speed slip calculation is a strong Phase 2/3 candidate — it's a more physically grounded traction/wheelspin signal than anything derivable from suspension height alone, and pairs naturally with the TCS-active flag in §5.2 below (TCS engaging is itself evidence the game has detected slip).

### 5.2 Driver Aids & Status Flags

Beyond the Lights/Handbrake bits already mapped in the Top Bar (§5, `SimulatorFlags` offset `0x8E`), the same bitfield region exposes driver-assist and warning states worth surfacing on the dashboard:

| Flag | Source | Behavior |
| :--- | :--- | :--- |
| **TCS Active** | `SimulatorFlags` bit (Traction Control engaged) | Boolean, updated every packet (60 Hz). Recommended UI: a small "TCS" badge near the Top Bar status indicators that lights up while active — gives the driver a direct signal that the system just intervened, which the raw wheel-RPS-vs-speed slip data (§5.1) can't tell you on its own (TCS engaging confirms the game itself detected slip, not just that RPS diverged from speed for some other reason). |
| **Rev Limiter Active** | `SimulatorFlags` bit (`RevLimiterActive`) | Boolean. This is the field that should actually drive the Shift LED Bar's rev-limit state — see below. |

**Rev Limiter ↔ Shift LED Bar interaction (updates §5's Shift LED Bar row):**

The Shift LED Bar currently derives its progressive fill purely from RPM relative to `MinAlertRPM`/`MaxAlertRPM` (offsets `0x88`/`0x8A`). That's correct for the progressive green→amber→red fill, but the "rev limit hit" behavior should be driven by the **`RevLimiterActive` flag directly**, not by inferring it from RPM crossing `MaxAlertRPM`:

* **Why:** `MaxAlertRPM` is a shift-point *suggestion* threshold, not the actual hard rev limiter — the two can differ per car/tune, so inferring rev-limit state from RPM alone can flash the strip early or late relative to when the limiter is actually cutting power.
* **Recommended logic:**
  * `RPM < MinAlertRPM` → LEDs off / dim.
  * `MinAlertRPM ≤ RPM < MaxAlertRPM` → progressive green→amber→red fill (existing behavior, §9.1 color gradient).
  * `RevLimiterActive == true` → override the progressive fill: full-strip flashing at the Magenta/Cyan rev-limit color (§9.1), regardless of the exact RPM value, since this is the ground-truth signal that the limiter is actually cutting power right now.
* This keeps the LED bar's shift-point guidance driven by RPM (smooth, predictive) while its rev-limit *alert* state is driven by the authoritative flag (accurate, not inferred).

### 5.3 Race Mode Toggle: Sprint (Lap-Based) vs. Endurance (Time-Based)

To support endurance/time-based races alongside standard sprint races, the Left Zone's race status block becomes an interchangeable **Race Mode** field set with two states.

| Mode | Fields Displayed | Data Source |
| :--- | :--- | :--- |
| **Sprint Mode** | Position, Current Lap, **Race Laps** | Fully native: `Current Position` (`0x84`/`0x86`), `LapCount` (`0x74`), `LapsInRace` (`0x76`) shown directly as the race's configured total lap count — no subtraction/derivation needed. |
| **Endurance Mode** | Position, Current Lap, **Elapsed Time**, **In-Game Time of Day** | Position and Current Lap same as above (native). `Elapsed Time` is a **locally-tracked stopwatch** (see below). `In-Game Time of Day` is **native**: offset `0x80` (`int32`, milliseconds), representing the simulated day/night-cycle clock, starting from the race's configured start time and counting up as the in-game sun position advances. |

**In-Game Time of Day caveat:** this field tracks the simulated day/night cycle, not real elapsed time — GT7 supports a configurable **Variable Time Speed Ratio** that can run the in-game clock faster than real time (common in endurance formats to compress a full day/night cycle into a shorter race). When that ratio isn't `1x`, this field's rate no longer matches `Elapsed Time`'s rate, so the two must be treated as independent values, not reconciled against each other. Its practical use here is purely informational — showing the driver what point in the day/night cycle they're at (useful for anticipating headlights, sunset glare, etc.), not for race timing.

**Pause handling:** the same `SimulatorFlags` bitfield already used for Lights/Handbrake/TCS/RevLimiterActive (§5, §5.2) also exposes a **`Paused`** bit (confirmed via the community `granturismo` client library's flag set, alongside a separate `LoadingOrProcessing` bit). The Elapsed Time stopwatch must check this flag every frame and **freeze** while `Paused == true`, resuming only once it clears — this avoids the stopwatch drifting ahead during a paused game (menu, replay review, etc.) the way a naive wall-clock timer would.

**Mode selection:** since `LapsInRace` reliably distinguishes the two race types (a real number for sprint races vs. `-1`/unlimited for endurance formats), the dashboard can auto-switch modes from that same field, with a manual override toggle in Settings for edge cases the auto-detection doesn't cover.

### 5.4 Boost Pressure: Bar Conversion & ±100% Normalization

**Step 1 — convert raw value to bar:** `Boost (bar) = RawValue − 1.0`. This matches the community-confirmed behavior where `1.0` raw = `0` bar (no boost/atmospheric), so values below `1.0` raw represent vacuum (negative bar) and values above represent positive boost.

**Step 2 — normalize to a ±100% scale.** Unlike the RPM Bar (§5), which has a reasonably reliable native ceiling (`MaxAlertRPM`), boost pressure has **no equivalent native max-boost field** — the raw value's documented range is open-ended on the positive side (`[0, ∞?]`), so the positive scale must be handled the same way the RPM Bar's fallback case is: dynamically, from session-observed data.

* **Negative side (vacuum, −100% to 0%):** the raw value's floor is `0.0` (giving `−1.0` bar), which appears to be a fixed, physically-grounded floor (full vacuum) rather than something that varies by car. Use this as a fixed anchor:
  `Percentage = Boost(bar) × 100` for `Boost(bar) < 0` → e.g. `−0.5` bar → `−50%`, `−1.0` bar (raw `0.0`) → `−100%`.
* **Positive side (boost, 0% to +100%):** since there's no native ceiling, track the **highest boost value observed for the current car this session** as a running `max_observed_bar`, and scale against it:
  `Percentage = (Boost(bar) / max_observed_bar) × 100`, clamped to 100%.
  `max_observed_bar` updates upward whenever a new peak is seen (starting from a small nonzero default, e.g. `0.1` bar, to avoid a divide-by-zero before the first real boost reading arrives) and should reset when the car changes (since different cars have very different boost ceilings).
* **Naturally-aspirated cars:** since these should sit at/near `0` bar constantly, gate the whole feature on the `HasTurbo` flag (bit 4, `SimulatorFlags`) — don't show a boost gauge, or show a fixed `0%`, for cars without forced induction.

**⚠️ Verification note:** the `0.0` raw-value vacuum floor and the general `RawValue − 1.0` conversion are both community-documented but carry some uncertainty in the source material (the raw range is annotated with a `?` for its upper bound). Validate against a live capture across a few different cars (one high-boost turbo car, one mild-boost car, one N/A car) before shipping, the same way the RPM Bar's `MaxAlertRPM` assumption should be spot-checked.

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
  +-----------------------------------+     +-----------------------------------------------+
  |      PS5 (Gran Turismo 7)         |     |     Heart Rate Sources (any one active)        |
  |  - Encrypted UDP Stream (60 Hz)   |     |  A) BLE Strap  — CoreBluetooth, GATT 0x180D    |
  |  - Port 33740                     |     |  B) Apple Watch — HKWorkoutSession (~1 Hz)     |
  +-----------------+-----------------+     |  C) HealthKit passive — 3rd-party synced apps  |
                    |                       +-----------------------+-----------------------+
                    | UDP Packets                                   | BLE Notify / WatchConnectivity / HK Query
                    v                                                v
  +-----------------------------------------------------------------------------+
  |                                iPhone / iPad App                            |
  |                                                                             |
  |  [ GT7NetworkReceiver ]                 [ HeartRateSourceManager ]          |
  |    • Salsa20 Decrypter (sub-ms)           • Protocol: HeartRateSource        |
  |    • Per-packet-type XOR constant         • BLE / Watch / HealthKit backends |
  |    • 60Hz Binary Struct Parser            • Unified HeartRateSample stream   |
  |    • Magic 0x47375330 check               • Heart Rate Zone Classifier       |
  |              │                                         │                    |
  |              └────────────────────┬────────────────────┘                    |
  |                                   v                                         |
  |                       [ TelemetryCoordinator ]                              |
  |                         • Lap Math & Fuel Calculator                        |
  |                         • Session Best Spline Live Delta                    |
  |                         • Heartbeat Scheduler (10s)                         |
  |                         • Wheel Slip Estimator (RPS vs Speed)               |
  |                         • Driver Aids & Status Flags (TCS, RevLimiterActive)|
  |                                   │                                         |
  |                                   v                                         |
  |                       [ DashboardViewModel ]                                |
  |                         • 60fps/30fps Throttled Combine State               |
  |                                   │                                         |
  |                                   v                                         |
  |                     [ Landscape SwiftUI Racing HUD ]                        |
  |        • Center: Gear, Speed, Live Delta (vs Best Lap)                      |
  |        • Top: Shift LEDs, RPM Bar, Lights, TCS Badge, ♥ BPM Vitals          |
  |        • Left: Position (P/Total), Current Lap, Race Laps/Elapsed+InGameClock (toggle), 4x Tyre Temps |
  |        • Right: Lap Timings, Fuel Strategy, Pedal Input Bars, Boost Gauge   |
  +-----------------------------------------------------------------------------+
```

### 7.3 Key Frameworks & Privileges
1. **`Network.framework`:** Low-latency UDP socket listening (`NWListener`) and heartbeat pinging (`NWConnection`).
2. **`CoreBluetooth`:** Primary heart rate path — scan/connect/subscribe to standard BLE Heart Rate Service (`0x180D`) peripherals (chest straps, armbands) independent of any wearable ecosystem.
3. **`HealthKit` (`HKHealthStore`, `HKWorkoutSession`, `HKLiveWorkoutBuilder`):** Real-time biometric sampling on Apple Watch (optional source), plus passive `HKQuantityType.heartRate` queries as a fallback for other wearables that sync into Health.
4. **`WatchConnectivity` (`WCSession`):** Bidirectional low-latency data bridge between Watch and iPhone (only relevant when Apple Watch is the active source).
5. **Pure Swift Salsa20 Cipher:** Sub-millisecond packet decryption with zero external C/Obj-C dependencies; must apply the correct XOR constant per packet type (§2.3).
6. **Privacy Entitlements (`Info.plist`):**
   * `NSLocalNetworkUsageDescription`: Required for iOS to accept UDP packets from the PS5.
   * `NSBluetoothAlwaysUsageDescription`: Required for CoreBluetooth scanning/connection to BLE heart rate straps.
   * `NSHealthShareUsageDescription` & `NSHealthUpdateUsageDescription`: Required for HealthKit heart rate reading (Watch source and passive fallback).

---

## 8. In-App Voice Assistant (On-Device LLM)

A tap-to-toggle voice interface lets the driver ask questions about the current session ("how's my fuel looking?", "what's my gap to best lap?") and receive a spoken reply, without taking their hands off the wheel to read text. The language model itself is **on-device** and **not yet selected/built** — this section specs the surrounding pipeline so the rest of the app (mic capture, telemetry context, speech output) can be built and tested now, with the actual model swapped in later via a stub (see §8.4).

### 8.1 Interaction Model: Tap-to-Toggle

* **Tap once** to start listening (mic activates, visual "listening" state shown — e.g. a pulsing waveform or glowing button).
* **Tap again** to stop listening and submit whatever was captured for processing; alternatively, auto-stop after a short silence timeout (~1.5–2s of no speech) as a convenience, with the manual tap always available as an override.
* This is distinct from hold-to-talk (press-and-hold) — tap-to-toggle keeps both hands free once activated, which fits a driving context where a sustained hold isn't practical.
* While a response is being generated/spoken, the button should show a distinct "busy" state and ignore further taps until the reply finishes (or a tap during playback could interrupt/cancel the reply — worth a UX decision, but default to *not* interruptible for v1 to keep the state machine simple).

### 8.2 Pipeline

```
[Tap-to-Toggle Button]
        │  (tap: start)
        v
[AVAudioEngine mic tap] ──► [SFSpeechRecognizer, on-device mode]
        │  (tap again, or silence timeout: stop)
        v
  Transcribed text
        │
        v
[Telemetry Snapshot Builder] ──► compact JSON/text of current TelemetryCoordinator state
        │                          (lap, position, fuel %, tyre temps, gap-to-best, etc.)
        v
[VoiceAssistantBackend.respond(to:context:)] ──► on-device LLM (§8.4)
        │
        v
   Response text
        │
        v
[AVSpeechSynthesizer] ──► spoken reply
```

### 8.3 Speech I/O (Swift-native, no dependency needed)

* **Speech-to-Text:** `SFSpeechRecognizer` with `requiresOnDeviceRecognition = true`, paired with `AVAudioEngine` for the mic tap. On-device keeps this consistent with the on-device LLM decision (§8.4) — no network dependency for either half of the pipeline.
* **Text-to-Speech:** `AVSpeechSynthesizer`. Keep replies short by design (enforced via the model's system prompt/instructions once built) — a driver doesn't want a paragraph read aloud mid-corner.
* **Audio session:** `AVAudioSession` category `.playAndRecord`; needs testing against whatever Bluetooth audio device the user has active (e.g. a racing wheel's audio passthrough, or a BLE heart rate strap's own companion app), since simultaneous mic capture and playback across shared Bluetooth audio hardware can be finicky.

### 8.4 The "Container" Pattern: Building Against a Stub Before the Model Exists

**Yes — this is a normal and recommended way to build this.** Define a small protocol now that represents "something that can answer a question given telemetry context," and build the entire mic → transcription → context → speech pipeline against that protocol. Swap in the real on-device model later by writing one new file that conforms to it — nothing else in the app needs to change.

```swift
protocol VoiceAssistantBackend {
    func respond(to question: String, context: TelemetrySnapshot) async -> String
}

// Stub implementation — ships today, lets you build/test the full pipeline now.
struct StubVoiceAssistantBackend: VoiceAssistantBackend {
    func respond(to question: String, context: TelemetrySnapshot) async -> String {
        // Simple canned/rule-based responses so the rest of the app is testable end-to-end.
        if question.lowercased().contains("fuel") {
            return "You have \(context.fuelPercent) percent fuel, about \(context.fuelLapsLeft) laps left."
        }
        return "I heard: \(question). The real model isn't wired up yet."
    }
}

// Later, once the on-device model is ready:
// struct OnDeviceLLMBackend: VoiceAssistantBackend { ... }
```

The rest of the pipeline (mic capture, `SFSpeechRecognizer`, `TelemetrySnapshot` builder, `AVSpeechSynthesizer`) depends only on the `VoiceAssistantBackend` protocol, never on a concrete implementation — this is the same pattern already used for `HeartRateSource` (§3.1) elsewhere in this spec. The practical benefit: the entire tap-to-toggle UX, telemetry-context assembly, and voice output can be built, demoed, and tested now, well before the on-device model itself is finished — and swapping the stub for the real model later is a one-file change.

### 8.5 On-Device Model Considerations (For Later)

Since the model itself isn't selected yet, a few things worth deciding when that time comes:
* **Apple's on-device Foundation Models framework** (if targeting a recent enough OS/hardware baseline) vs. a self-hosted small model via **MLX Swift** — a tradeoff between using Apple's managed on-device model versus more control/customizability with your own.
* **Context window budget** — the `TelemetrySnapshot` should stay compact (a handful of key-value pairs, not the full raw packet) so it fits comfortably alongside the transcribed question and system instructions within whatever context limit the chosen on-device model has.
* **Latency expectations** — on-device inference avoids network round-trip time, but is still bounded by on-device compute; worth setting a target (e.g. sub-2-second response) and testing against it once a model is chosen, since a driver won't wait long for an answer.
* **Privacy Entitlements (`Info.plist`):** `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription` are both required in addition to the entitlements already listed in §7.3.

---

## 9. Design System & Aesthetics (Premium Sim-Racing Feel)

### 9.1 Color Palette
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

## 10. Project Roadmap & Implementation Phases

### Phase 1: Specifications & Network Skeleton (Current Phase)
- [x] Complete technical requirements, telemetry mapping, and multi-source biometric integration document.
- [ ] Implement standalone Salsa20 Swift decrypter and binary packet parser, with per-packet-type XOR constant selection (§2.3).
- [ ] Implement UDP socket heartbeat sender and packet receiver.
- [ ] Build synthetic mock telemetry generator for offline testing.

### Phase 2: Biometrics & Core Telemetry Engine
- [ ] Define `HeartRateSource` protocol and `HeartRateSourceManager` (source selection + fallback logic).
- [ ] Implement BLE Direct source: `CoreBluetooth` scan/connect/subscribe against GATT `0x180D`/`0x2A37` (primary path, no watch required).
- [ ] Implement Apple Watch source: `WatchConnectivityManager` for live BPM pairing + lightweight companion watchOS workout app (`HKLiveWorkoutBuilder`).
- [ ] Implement HealthKit Passive Read source (fallback for Whoop/Oura/Fitbit/etc. synced via Health).
- [ ] Packet validation against magic `0x47375330`.
- [ ] Data unpacker for Packet types A, B, `~`, and C.
- [ ] Lap timing, lap history, and fuel consumption calculation engine.
- [ ] Coordinate-based track delta calculator.
- [ ] Race Mode logic: `LapsInRace`-based auto-detection (Sprint vs. Endurance), local pausable stopwatch for Elapsed Time (checks `Paused` flag each frame), native In-Game Time of Day parsing (offset `0x80`), and manual override toggle (§5.3).
- [ ] Boost Pressure logic: raw-to-bar conversion, ±100% normalization with fixed vacuum floor and per-car session-peak positive scaling, `HasTurbo`-gated display, reset on car change (§5.4).
- [ ] Wheel-slip estimator (wheel RPS vs. car speed) for a traction/wheelspin signal.
- [ ] Driver Aids & Status Flags parser: TCS active, `RevLimiterActive` — wire `RevLimiterActive` into the Shift LED Bar's full-strip flash state (§5.2).

### Phase 3: Landscape SwiftUI Dashboard UI
- [ ] Center module: Massive Gear indicator, Speedometer, and Delta gauge.
- [ ] Top module: Shift LED progressive bar (RPM-driven fill, `RevLimiterActive`-driven flash per §5.2), RPM Bar (car-max-scaled gradation lines per §5), Active Lights, TCS Active badge, Status indicators, and Animated Heart Rate BPM badge.
- [ ] Left module: Position tracker (P/Total), Lap counter with Race-Laps/Elapsed-Time+In-Game-Clock toggle (§5.3), 4-Wheel Tyre temperature card.
- [ ] Right module: Lap time board (Last/Best), Fuel strategy module, Pedal input bars, and Boost Pressure gauge (±100%, §5.4).

### Phase 4: Network Pairing & Polish
- [ ] Pre-Race Setup & Connection screen (§2.4): IP/server address entry (first-class, cross-subnet-capable — not just an auto-discovery fallback), auto-discovery, Test Connection flow, persistent connection status indicator, HR source picker, persisted last-used address.
- [ ] Connection state machine (Idle, Discovering, Testing, Connected/Test OK, Failed/Timeout, Connecting Live) with specific error states (§2.4), plus in-dashboard status indicators (Disconnected, Searching, Handshake Active, In Race, Paused).
- [ ] Heart rate source picker in Settings (BLE Direct / Apple Watch / HealthKit Passive), with "delayed" badge shown when the passive source is active.
- [ ] Packet sequence/loss handling — verify presence of a sequence counter against the reference parser and drop/interpolate on out-of-order or missing frames.
- [ ] Screen wake lock (`UIApplication.shared.isIdleTimerDisabled = true`) during racing sessions.
- [ ] Haptic feedback on shift point (optional iPhone Taptic Engine pulse).

### Phase 5: In-App Voice Assistant (§8)
- [ ] Tap-to-toggle mic UI with listening/busy states.
- [ ] `SFSpeechRecognizer` (on-device) + `AVAudioEngine` mic capture pipeline.
- [ ] `TelemetrySnapshot` builder — compact context object from `TelemetryCoordinator` state.
- [ ] `VoiceAssistantBackend` protocol + `StubVoiceAssistantBackend` (canned/rule-based responses) to unblock building/testing the full pipeline ahead of the real model (§8.4).
- [ ] `AVSpeechSynthesizer` reply playback, including Bluetooth-audio-sharing testing.
- [ ] Swap in the real on-device model once selected/built (one-file change against the existing protocol).