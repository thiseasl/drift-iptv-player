import SwiftUI
import UIKit

enum DriftAppleChrome {
    static let navy = Color(red: 0.02, green: 0.03, blue: 0.09)
    static let panel = Color(red: 0.08, green: 0.11, blue: 0.20)
    static let cyan = Color(red: 0.35, green: 0.84, blue: 0.90)
    static let blue = Color(red: 0.16, green: 0.39, blue: 0.94)
}

struct IOSLoadingOverlay: View {
    let sectionTitle: String
    let detail: String
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 12) {
                ProgressView().controlSize(.large)
                Text(sectionTitle).font(.title2.bold())
                Text(detail)
                Button("Press BACK to cancel", action: onCancel)
                    .frame(minWidth: 180, minHeight: 44)
            }
            .padding(24)
            .background(DriftAppleChrome.panel, in: RoundedRectangle(cornerRadius: 18))
            .foregroundStyle(.white)
        }
    }
}

struct IOSSettingsModal: View {
    let deviceCode: String
    let macAddress: String
    let licenceStatus: String
    let qrImage: UIImage?
    @Binding var autoRefreshEnabled: Bool
    @Binding var playLastChannel: Bool
    @Binding var searchWithinCategory: Bool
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
            VStack(alignment: .leading, spacing: 14) {
                Text("Settings").font(.title2.bold())
                Toggle("Play last played channel on startup", isOn: $playLastChannel)
                Toggle("Search within the selected category", isOn: $searchWithinCategory)
                Toggle(DriftUILanguage.text("autoRefresh"), isOn: $autoRefreshEnabled)
                HStack {
                    Text("Time zone")
                    Spacer()
                    Text(TimeZone.current.identifier).foregroundStyle(.secondary)
                }
                HStack {
                    Text("Device ID")
                    Spacer()
                    Text(deviceCode).foregroundStyle(DriftAppleChrome.cyan)
                }
                HStack(alignment: .top) {
                    Text(DriftDeviceIdentity.macFieldTitle)
                    Spacer()
                    VStack(alignment: .trailing, spacing: 4) {
                        Text(macAddress).foregroundStyle(.secondary)
                        Text(DriftDeviceIdentity.hardwareUnavailableDetail)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.trailing)
                    }
                }
                HStack {
                    Text("Language")
                    Spacer()
                    Button(DriftUILanguage.current().uppercased(), action: onLanguage)
                }
                HStack {
                    Text("Profile")
                    Spacer()
                    Button(profileName, action: onProfiles)
                }
                HStack {
                    Button(kidsModeOn ? DriftUILanguage.text("kidsOn") : DriftUILanguage.text("kidsOff"), action: onKidsMode)
                    Button(hasKidsPIN ? "Change your PIN" : DriftUILanguage.text("setKidsPin"), action: onKidsPIN)
                }
                Text("Kids Mode uses a PIN stored on this device. Hardware MAC lock is not used.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack(alignment: .top, spacing: 18) {
                    VStack(spacing: 8) {
                        if let qrImage {
                            Image(uiImage: qrImage)
                                .interpolation(.none)
                                .resizable()
                                .frame(width: 110, height: 110)
                                .background(.white)
                        }
                        Text("Add or update playlists").font(.caption)
                        Text("Device ID \(deviceCode)").font(.caption2).foregroundStyle(DriftAppleChrome.cyan)
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text(licenceStatus).font(.caption)
                        Button("Premium / activation", action: onPremium)
                        Button("Change Playlist", action: onChangePlaylist)
                    }
                }
                Button(DriftUILanguage.text("close"), action: onClose)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            .padding(22)
            .frame(maxWidth: 640)
            .background(Color(red: 0.10, green: 0.13, blue: 0.22), in: RoundedRectangle(cornerRadius: 18))
            .foregroundStyle(.white)
        }
    }
}

struct IOSMovieDetailsView: View {
    let title: String
    let category: String
    let logoURL: URL?
    let progressFraction: Double?
    let isFavorite: Bool
    let onContinue: () -> Void
    let onPlayBeginning: () -> Void
    let onFavourite: () -> Void
    let onBack: () -> Void

    var body: some View {
        ZStack {
            DriftAppleChrome.navy.ignoresSafeArea()
            HStack(alignment: .top, spacing: 24) {
                AsyncImage(url: logoURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    DriftAppleChrome.panel
                }
                .frame(width: 220, height: 320)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 12) {
                    Text(title).font(.largeTitle.bold())
                    Text(category).foregroundStyle(.secondary)
                    if let progressFraction, progressFraction > 0 {
                        ProgressView(value: min(progressFraction, 1))
                        Text("\(Int((progressFraction * 100).rounded()))% watched")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    HStack(spacing: 12) {
                        if progressFraction != nil {
                            Button("Continue", action: onContinue)
                                .buttonStyle(.borderedProminent)
                        }
                        Button("Play from beginning", action: onPlayBeginning)
                            .buttonStyle(.borderedProminent)
                        Button(isFavorite ? "Remove favourite" : "Favourite", action: onFavourite)
                            .buttonStyle(.bordered)
                        Button("Back", action: onBack)
                            .buttonStyle(.bordered)
                    }
                    Spacer()
                }
                Spacer()
            }
            .padding(28)
            .foregroundStyle(.white)
        }
    }
}
