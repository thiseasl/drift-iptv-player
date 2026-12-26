import SwiftUI
import UIKit

enum TVDriftChrome {
    static let navy = Color(red: 0.02, green: 0.03, blue: 0.09)
    static let panel = Color(red: 0.08, green: 0.11, blue: 0.20)
    static let cyan = Color(red: 0.35, green: 0.84, blue: 0.90)
    static let blue = Color(red: 0.16, green: 0.39, blue: 0.94)
}

struct TVFocusButtonStyle: ButtonStyle {
    @Environment(\.isFocused) private var isFocused

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(isFocused ? TVDriftChrome.cyan : Color.clear, lineWidth: 4)
            )
            .scaleEffect(isFocused ? 1.04 : 1)
            .opacity(configuration.isPressed ? 0.85 : 1)
    }
}

struct TVLoadingOverlay: View {
    let sectionTitle: String
    let detail: String
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 16) {
                ProgressView().controlSize(.large)
                Text(sectionTitle).font(.title.bold())
                Text(detail)
                Button("Press BACK to cancel", action: onCancel)
            }
            .padding(36)
            .background(TVDriftChrome.panel, in: RoundedRectangle(cornerRadius: 18))
        }
    }
}

struct TVSettingsModal: View {
    let deviceCode: String
    let macAddress: String
    let licenceStatus: String
    let qrImage: UIImage?
    @Binding var autoRefreshEnabled: Bool
    let kidsModeOn: Bool
    let hasKidsPIN: Bool
    let profileName: String
    let onKidsMode: () -> Void
    let onKidsPIN: () -> Void
    let onProfiles: () -> Void
    let onLanguage: () -> Void
    let onPremium: () -> Void
    let onChangePlaylist: () -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                Text("Settings").font(.title.bold())
                Toggle(DriftUILanguage.text("autoRefresh"), isOn: $autoRefreshEnabled)
                HStack {
                    Text("Time zone")
                    Spacer()
                    Text(TimeZone.current.identifier).foregroundStyle(.secondary)
                }
                HStack {
                    Text("Device ID")
                    Spacer()
                    Text(deviceCode).foregroundStyle(TVDriftChrome.cyan)
                }
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(DriftDeviceIdentity.macFieldTitle)
                        Spacer()
                        Text(macAddress).foregroundStyle(.secondary)
                    }
                    Text(DriftDeviceIdentity.hardwareUnavailableDetail)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                HStack(spacing: 18) {
                    Button("Language", action: onLanguage)
                    Button("Profile: \(profileName)", action: onProfiles)
                    Button(kidsModeOn ? DriftUILanguage.text("kidsOn") : DriftUILanguage.text("kidsOff"), action: onKidsMode)
                    Button(hasKidsPIN ? "Change your PIN" : DriftUILanguage.text("setKidsPin"), action: onKidsPIN)
                }
                Text("Kids Mode uses a PIN stored on this Apple TV. Hardware MAC lock is not used.")
                    .foregroundStyle(.secondary)
                HStack(alignment: .top, spacing: 24) {
                    if let qrImage {
                        Image(uiImage: qrImage)
                            .interpolation(.none)
                            .resizable()
                            .frame(width: 140, height: 140)
                            .background(.white)
                    }
                    VStack(alignment: .leading, spacing: 10) {
                        Text("Device ID \(deviceCode)").foregroundStyle(TVDriftChrome.cyan)
                        Text(licenceStatus)
                        Button("Premium / activation", action: onPremium)
                        Button("Change Playlist", action: onChangePlaylist)
                    }
                }
                Button(DriftUILanguage.text("close"), action: onClose)
            }
            .padding(36)
            .background(Color(red: 0.10, green: 0.13, blue: 0.22), in: RoundedRectangle(cornerRadius: 18))
        }
    }
}

struct TVPlayerRailButton: View {
    let icon: String
    let tooltip: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 6) {
                Image(systemName: icon).font(.title2)
                Text(tooltip).font(.caption2)
            }
            .frame(width: 92, height: 72)
            .contentShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(TVFocusButtonStyle())
        .accessibilityLabel(tooltip)
    }
}
