//
//  SetupViewModel.swift
//  GTDash
//
//  Created by Satria Adi Firmansyah on 11/09/26.
//
//  Backs the Pre-Race Setup & Connection screen (spec §2.4).
//  Owns the connection state machine and (for now) a stubbed connection test.
//  Swap `testConnection()` / `connectAndLaunch()` to call your real
//  GT7NetworkReceiver once the Salsa20/UDP layer is wired up — nothing in
//  the View needs to change when you do.
//

import Foundation
import SwiftUI

/// Mirrors the state machine defined in spec §2.4.
enum ConnectionState: Equatable {
    case idle
    case discovering
    case testing
    case connected(latencyMs: Int)
    case failed(reason: String)
    case connectingLive

    /// Persistent status text shown in the UI at all times.
    var statusText: String {
        switch self {
        case .idle:               return "Not Connected"
        case .discovering:        return "Searching…"
        case .testing:             return "Testing…"
        case .connected(let ms):  return "Connected — \(ms)ms"
        case .failed(let reason): return "Failed: \(reason)"
        case .connectingLive:      return "Connecting…"
        }
    }

    var isBusy: Bool {
        switch self {
        case .discovering, .testing, .connectingLive: return true
        default: return false
        }
    }

    var statusColor: Color {
        switch self {
        case .idle:        return .gray
        case .discovering, .testing, .connectingLive: return .yellow
        case .connected:   return .green
        case .failed:      return .red
        }
    }
}

@MainActor
final class SetupViewModel: ObservableObject {

    /// Persists the last successfully-used address across launches (spec §2.4 persistence requirement).
    @AppStorage("lastKnownServerAddress") var serverAddress: String = ""

    @Published var state: ConnectionState = .idle

    /// Set true once a Test Connection succeeds, to gate the "Connect & Launch" button.
    var canLaunch: Bool {
        if case .connected = state { return true }
        return false
    }

    // MARK: - Actions

    /// Broadcast-based auto-discovery (spec §2.2). Only works on the same subnet —
    /// see §2.4's cross-subnet table. Stubbed for now.
    func autoDiscover() async {
        guard !serverAddress.isEmpty || true else { return }
        state = .discovering
        do {
            // TODO: replace with real UDP broadcast discovery (255.255.255.255) once built.
            try await Task.sleep(nanoseconds: 1_500_000_000)
            // Simulated: pretend nothing responded within the ~5s discovery window.
            state = .failed(reason: "No PS5 found on this network")
        } catch {
            state = .failed(reason: "Discovery cancelled")
        }
    }

    /// Sends a single heartbeat and waits for a valid decrypted reply (magic number check, §2.3),
    /// without committing to the full session. Stubbed — swap the body for a real
    /// GT7NetworkReceiver.sendHeartbeat(to:) call when the network layer exists.
    func testConnection() async {
        guard !serverAddress.trimmingCharacters(in: .whitespaces).isEmpty else {
            state = .failed(reason: "Enter a server address")
            return
        }

        state = .testing
        let start = Date()

        do {
            // TODO: replace with a real heartbeat send/receive against `serverAddress`.
            // Simulated latency + success so the rest of the app is testable now.
            try await Task.sleep(nanoseconds: 400_000_000)
            let latency = Int(Date().timeIntervalSince(start) * 1000)
            state = .connected(latencyMs: latency)
        } catch {
            state = .failed(reason: "Timeout")
        }
    }

    /// Commits to the full heartbeat lifecycle and should transition to the dashboard on success.
    /// Returns true if the caller should navigate to the dashboard.
    func connectAndLaunch() async -> Bool {
        state = .connectingLive
        do {
            // TODO: replace with the real persistent heartbeat scheduler (§2.1) start-up.
            try await Task.sleep(nanoseconds: 300_000_000)
            let latency = Int.random(in: 5...20)
            state = .connected(latencyMs: latency)
            return true
        } catch {
            state = .failed(reason: "Could not establish session")
            return false
        }
    }
}
