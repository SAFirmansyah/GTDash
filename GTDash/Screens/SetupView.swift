//
//  SetupView.swift
//  GTDash
//
//  Created by Satria Adi Firmansyah on 11/09/26.
//

//  The app's opener screen (spec §2.4). Minimum viable version:
//  manual subnet/server address entry + a big button to launch the dashboard.
//  Auto-Discover and the persistent status indicator are included since
//  they're cheap to wire up now against the stubbed ViewModel — swap in
//  the real network layer later without touching this file.
//

import SwiftUI

struct SetupView: View {
    @StateObject private var viewModel = SetupViewModel()
    @State private var navigateToDashboard = false
    @State private var navigateToDemo = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 12) {
                    Spacer()

                    header

                    addressEntry

                    statusIndicator

                    secondaryActions

                    Spacer()

                    launchButton
                }
                .padding(.horizontal, 32)
                .padding(.vertical, 24)
            }
            .navigationDestination(isPresented: $navigateToDashboard) {
                // TODO: replace with your real dashboard entry view.
                SprintMode()
            }
            .navigationDestination(isPresented: $navigateToDemo) {
                DemoMode()
            }
        }
        .preferredColorScheme(.dark)
    }

    // MARK: - Sections

    private var header: some View {
        VStack(spacing: 6) {
            Text("GTDash")
                .font(.system(size:40, weight: .bold, design:.monospaced))
                .foregroundColor(.white)
            Text("Connect to your PS5")
                .font(.system(size:14, weight: .bold, design:.monospaced))
                .foregroundColor(.gray)
        }
    }

    private var addressEntry: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("SERVER / SUBNET ADDRESS")
                .font(.system(size:12, weight: .semibold, design:.monospaced))
                .foregroundColor(.gray)

            TextField("192.168.1.XX", text: $viewModel.serverAddress)
                .font(.system(size:10, weight: .regular, design:.monospaced))
                .foregroundColor(.white)
                .keyboardType(.numbersAndPunctuation)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 7)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: "#303030"), Color(hex: "#101010")],
                                startPoint: .top, endPoint: .bottom
                            )
                        )
                )
        }
    }

    private var statusIndicator: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(viewModel.state.statusColor)
                .frame(width: 8, height: 8)
            Text(viewModel.state.statusText.uppercased())
                .font(.system(size:12, weight: .regular, design:.monospaced))
                .foregroundColor(.gray)
            Spacer()
        }
    }

    private var secondaryActions: some View {
        HStack(spacing: 12) {
            Button {
                Task { await viewModel.autoDiscover() }
            } label: {
                Label("Auto-Discover", systemImage: "wifi")
                    .font(.system(size:12, weight: .regular, design:.monospaced))
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.state.isBusy)

            Button {
                Task { await viewModel.testConnection() }
            } label: {
                Label("Test Connection", systemImage: "bolt.horizontal")
                    .font(.system(size:12, weight: .regular, design:.monospaced))
            }
            .buttonStyle(.bordered)
            .disabled(viewModel.state.isBusy)
            
            Button {
                Task { navigateToDemo }
            } label: {
                Label("Demo Mode", systemImage: "map")
                    .font(.system(size:12, weight: .regular, design:.monospaced))
            }
            .buttonStyle(.bordered)
        }
        .tint(.white)
    }

    /// The big button requested — commits to the full session and moves to the dashboard.
    private var launchButton: some View {
        Button {
            Task {
                let success = await viewModel.connectAndLaunch()
                if success {
                    navigateToDashboard = true
                }
            }
        } label: {
            Text(viewModel.state.isBusy ? "CONNECTING…" : "CONNECT & LAUNCH")
                .font(.system(size:18, weight: .bold, design:.monospaced))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 18)
        }
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(viewModel.state.isBusy ? Color.gray.opacity(0.4) : Color.green)
        )
        .foregroundColor(.black)
        .disabled(viewModel.state.isBusy)
    }
}

#Preview(traits: .landscapeLeft) {
    SetupView()
}
