//
//  SetupViewModel.swift
//  GTDash
//
//  Backs SetupView.swift (spec §2.4). Wired to the real GT7NetworkReceiver.
//

import Foundation
import SwiftUI
import GTDashCore

/// UI-facing connection state. Distinct from GT7ConnectionState because the UI
/// needs to distinguish "Test Connection" from "Connect & Launch" even though
/// the receiver reports both as `.testing` — see `isLaunchIntent` below.
enum ConnectionState: Equatable {
    case idle
    case discovering
    case testing
    case connected(latencyMs: Int)
    case failed(reason: String)
    case connectingLive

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

    @AppStorage("lastKnownServerAddress") var serverAddress: String = ""

    @Published var state: ConnectionState = .idle

    var canLaunch: Bool {
        if case .connected = state { return true }
        return false
    }

    private let receiver = GT7NetworkReceiver()
    /// True while a Connect & Launch is in flight, so a `.testing` state from the
    /// receiver can be shown as "Connecting…" instead of "Testing…".
    private var isLaunchIntent = false

    init() {
        receiver.onStateChanged = { [weak self] netState in
            guard let self = self else { return }
            self.state = self.mapState(netState)
        }
        receiver.onAddressDiscovered = { [weak self] address in
            self?.serverAddress = address
        }
        do {
            try receiver.startListening()
        } catch {
            state = .failed(reason: "Could not open local listener")
        }
    }

    // MARK: - Actions

    /// Marked `async` to match the existing `Task { await viewModel.autoDiscover() }`
    /// call site in SetupView — the receiver call itself is fire-and-forget, with the
    /// result arriving later via `onStateChanged`/`onAddressDiscovered`.
    func autoDiscover() async {
        isLaunchIntent = false
        receiver.autoDiscover()
    }

    /// Sends a single heartbeat and waits for a reply, without starting a
    /// persistent session (startPersistentSession: false).
    func testConnection() async {
        guard !serverAddress.trimmingCharacters(in: .whitespaces).isEmpty else {
            state = .failed(reason: "Enter a server address")
            return
        }
        isLaunchIntent = false
        receiver.connect(to: serverAddress, heartbeatType: "C", startPersistentSession: false)
    }

    /// Commits to the full heartbeat lifecycle. Returns true once connected, so the
    /// caller can navigate to the dashboard.
    func connectAndLaunch() async -> Bool {
        guard !serverAddress.trimmingCharacters(in: .whitespaces).isEmpty else {
            state = .failed(reason: "Enter a server address")
            return false
        }

        isLaunchIntent = true
        receiver.connect(to: serverAddress, heartbeatType: "C", startPersistentSession: true)

        // Wait for the receiver to resolve to .connected or .failed.
        for _ in 0..<170 { // ~17s ceiling, just past the receiver's own 16s timeout
            if case .connected = state { return true }
            if case .failed = state { return false }
            try? await Task.sleep(nanoseconds: 100_000_000)
        }
        return false
    }

    // MARK: - State Mapping

    private func mapState(_ netState: GT7ConnectionState) -> ConnectionState {
        switch netState {
        case .idle:
            return .idle
        case .discovering:
            return .discovering
        case .testing:
            return isLaunchIntent ? .connectingLive : .testing
        case .connected(let roundTripMs):
            return .connected(latencyMs: roundTripMs)
        case .failed(let reason):
            return .failed(reason: reason)
        }
    }
}
