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
    var fraction: Double? = nil
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 12) {
                if let fraction {
                    ProgressView(value: min(max(fraction, 0), 1))
                        .progressViewStyle(.linear)
                        .frame(width: 220)
                } else {
                    ProgressView().controlSize(.large)
                }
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
    let playlistQR: UIImage?
    let pinQR: UIImage?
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
            VStack(spacing: 12) {
                HStack {
                    Text("Settings").font(.title2.bold())
                    Spacer()
                    Button(DriftUILanguage.text("close"), action: onClose)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.12), in: Capsule())
                }
                ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Toggle("Play last played channel on startup", isOn: $playLastChannel)
                    Toggle("Search within the selected category", isOn: $searchWithinCategory)
                    Toggle(DriftUILanguage.text("autoRefresh"), isOn: $autoRefreshEnabled)
                    HStack {
                        Text("Time zone")
                        Spacer()
                        Text(TimeZone.current.identifier)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .background(Color.white.opacity(0.08), in: Capsule())
                    }
                    HStack {
                        Text("Language")
                        Spacer()
                        Button(DriftUILanguage.current().uppercased(), action: onLanguage)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 6)
                            .overlay(Capsule().stroke(Color.yellow.opacity(0.8), lineWidth: 1))
                    }
                    HStack {
                        Text("Kids PIN lock")
                        Spacer()
                        Button(kidsModeOn ? DriftUILanguage.text("kidsOn") : DriftUILanguage.text("kidsOff"), action: onKidsMode)
                    }
                    HStack {
                        Text("Profile")
                        Spacer()
                        Button(profileName, action: onProfiles)
                    }
                    HStack(alignment: .top, spacing: 16) {
                        settingsQRCard(
                            title: "Add or update playlists",
                            image: playlistQR,
                            caption: "Device ID \(deviceCode)",
                            actionTitle: "Change Playlist",
                            action: onChangePlaylist
                        )
                        settingsQRCard(
                            title: "Change your PIN",
                            image: pinQR,
                            caption: hasKidsPIN ? "Kids PIN is stored on this device" : "Set a Kids PIN on this device",
                            actionTitle: hasKidsPIN ? "Change your PIN" : DriftUILanguage.text("setKidsPin"),
                            action: onKidsPIN
                        )
                    }
                    Text("Kids Mode uses a PIN stored on this device. Hardware MAC lock is not used.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack {
                        Text(licenceStatus).font(.caption).foregroundStyle(.secondary)
                        Spacer()
                        Button("Premium / activation", action: onPremium)
                    }
                }
                }
                Text("MAC \(macAddress)  ·  Device ID \(deviceCode)  ·  © DRIFT")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(22)
            .frame(maxWidth: 720)
            .background(Color(red: 0.10, green: 0.13, blue: 0.22), in: RoundedRectangle(cornerRadius: 18))
            .foregroundStyle(.white)
        }
    }

    private func settingsQRCard(
        title: String,
        image: UIImage?,
        caption: String,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: 8) {
            Text(title).font(.caption.bold())
            if let image {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .frame(width: 110, height: 110)
                    .background(.white)
            }
            Text(caption)
                .font(.caption2)
                .foregroundStyle(DriftAppleChrome.cyan)
                .multilineTextAlignment(.center)
            Button(actionTitle, action: action)
                .font(.caption.bold())
        }
        .padding(12)
        .frame(maxWidth: .infinity)
        .background(Color.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 14))
    }
}

struct IOSMovieDetailsView: View {
    let title: String
    let category: String
    let logoURL: URL?
    let plot: String?
    let trailerURL: URL?
    let progressFraction: Double?
    let isFavorite: Bool
    let onContinue: () -> Void
    let onPlayBeginning: () -> Void
    let onTrailer: () -> Void
    let onFavourite: () -> Void
    let onBack: () -> Void

    var body: some View {
        ZStack {
            DriftAppleChrome.navy.ignoresSafeArea()
            HStack(alignment: .center, spacing: 28) {
                VStack(alignment: .leading, spacing: 14) {
                    Text(title).font(.largeTitle.bold())
                    Text(category).foregroundStyle(.secondary)
                    if let plot, !plot.isEmpty {
                        Text(plot)
                            .font(.body)
                            .foregroundStyle(.white.opacity(0.86))
                            .lineLimit(5)
                    }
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
                        if trailerURL != nil {
                            Button("Trailer", action: onTrailer)
                                .buttonStyle(.bordered)
                        }
                        Button(isFavorite ? "Remove favourite" : "Favourite", action: onFavourite)
                            .buttonStyle(.bordered)
                        Button("Back", action: onBack)
                            .buttonStyle(.bordered)
                    }
                    Spacer()
                }
                AsyncImage(url: logoURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    DriftAppleChrome.panel
                }
                .frame(width: 220, height: 320)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
            .padding(28)
            .foregroundStyle(.white)
        }
    }
}
