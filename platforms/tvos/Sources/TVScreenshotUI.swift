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
    var fraction: Double? = nil
    let onCancel: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 16) {
                if let fraction {
                    ProgressView(value: min(max(fraction, 0), 1))
                        .frame(width: 280)
                } else {
                    ProgressView().controlSize(.large)
                }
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
    var selected: Bool = false
    let action: () -> Void
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.title2)
                    .frame(width: 58, height: 58)
                    .background(Color.white.opacity(0.10), in: Circle())
                    .overlay(
                        Circle().stroke(isFocused || selected ? Color.yellow : Color.clear, lineWidth: 4)
                    )
                if isFocused {
                    Text(tooltip)
                        .font(.headline)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(Color.white.opacity(0.16), in: RoundedRectangle(cornerRadius: 8))
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(tooltip)
    }
}

struct TVMovieDetailsView: View {
    let title: String
    let category: String
    let logoURL: URL?
    let plot: String?
    let trailerURL: URL?
    let progressSeconds: Double?
    let isFavorite: Bool
    let onContinue: () -> Void
    let onPlayBeginning: () -> Void
    let onTrailer: () -> Void
    let onFavourite: () -> Void
    let onBack: () -> Void

    var body: some View {
        ZStack {
            TVDriftChrome.navy.ignoresSafeArea()
            HStack(alignment: .center, spacing: 40) {
                VStack(alignment: .leading, spacing: 18) {
                    Text(title).font(.largeTitle.bold())
                    Text(category).foregroundStyle(.secondary)
                    if let plot, !plot.isEmpty {
                        Text(plot)
                            .foregroundStyle(.white.opacity(0.86))
                            .lineLimit(5)
                    }
                    if let progressSeconds, progressSeconds > 30 {
                        Text("Watched \(Int(progressSeconds))s")
                            .foregroundStyle(TVDriftChrome.cyan)
                    }
                    HStack(spacing: 16) {
                        if let progressSeconds, progressSeconds > 30 {
                            Button("Continue", action: onContinue)
                        }
                        Button("Play from beginning", action: onPlayBeginning)
                        if trailerURL != nil {
                            Button("Trailer", action: onTrailer)
                        }
                        Button(isFavorite ? "Remove favourite" : "Favourite", action: onFavourite)
                        Button("Back", action: onBack)
                    }
                    Spacer()
                }
                AsyncImage(url: logoURL) { image in
                    image.resizable().scaledToFill()
                } placeholder: {
                    TVDriftChrome.panel
                }
                .frame(width: 280, height: 400)
                .clipped()
                .clipShape(RoundedRectangle(cornerRadius: 16))
            }
            .padding(48)
            .foregroundStyle(.white)
        }
    }
}

struct TVContinueDialog: View {
    let title: String
    let progressSeconds: Double
    let onContinue: () -> Void
    let onPlayBeginning: () -> Void
    let onClose: () -> Void

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                Text("Do you want to continue from where you left off?")
                    .font(.title2.bold())
                Text(title).font(.headline)
                Text("Watched \(Int(progressSeconds))s")
                    .foregroundStyle(.secondary)
                HStack(spacing: 16) {
                    Button("Continue", action: onContinue)
                    Button("Play from beginning", action: onPlayBeginning)
                    Button("Close", action: onClose)
                }
            }
            .padding(36)
            .background(Color(red: 0.10, green: 0.13, blue: 0.22), in: RoundedRectangle(cornerRadius: 18))
            .foregroundStyle(.white)
        }
    }
}

struct TVSearchOverlay: View {
    @Binding var searchText: String
    let results: [(id: String, title: String)]
    let previewTitle: String?
    let onSelect: (String) -> Void
    let onClose: () -> Void

    private let letterRows = [
        Array("abcdefghi"),
        Array("jklmnopqr"),
        Array("stuvwxyz")
    ]
    private let numberKeys = Array("0123456789")

    var body: some View {
        ZStack {
            TVDriftChrome.navy.ignoresSafeArea()
            HStack(alignment: .top, spacing: 24) {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Image(systemName: "magnifyingglass")
                        Text(searchText.isEmpty ? "Search" : searchText)
                            .font(.title3)
                        Spacer()
                        Button("Close", action: onClose)
                    }
                    .padding(12)
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.yellow, lineWidth: 2))
                    HStack(alignment: .top, spacing: 18) {
                        VStack(alignment: .leading, spacing: 8) {
                            ForEach(letterRows, id: \.self) { row in
                                HStack(spacing: 8) {
                                    ForEach(row, id: \.self) { key in
                                        searchKey(String(key))
                                    }
                                }
                            }
                            HStack(spacing: 8) {
                                searchKey(" ")
                                Button("⌫") {
                                    if !searchText.isEmpty { searchText.removeLast() }
                                }
                                .frame(width: 54, height: 44)
                                Button("Clear") { searchText = "" }
                            }
                        }
                        VStack(spacing: 8) {
                            ForEach(0..<3, id: \.self) { row in
                                HStack(spacing: 8) {
                                    ForEach(0..<3, id: \.self) { column in
                                        searchKey(String(numberKeys[row * 3 + column]))
                                    }
                                }
                            }
                            HStack(spacing: 8) {
                                searchKey("0")
                                searchKey("-")
                                searchKey("_")
                            }
                        }
                    }
                    Text("SEARCH").font(.caption.bold()).foregroundStyle(.secondary)
                    let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
                    if query.count < 3 {
                        Text("No results.")
                        Text("(The minimum length is 3 characters)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    } else if results.isEmpty {
                        Text("No results.")
                    } else {
                        ScrollView {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(results, id: \.id) { item in
                                    Button(item.title) { onSelect(item.id) }
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                }
                            }
                        }
                    }
                    Spacer()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                VStack(alignment: .leading, spacing: 12) {
                    Text("DRIFT").font(.title.bold())
                    RoundedRectangle(cornerRadius: 12)
                        .fill(Color.black)
                        .frame(height: 280)
                        .overlay {
                            Text(previewTitle ?? "Select a result")
                                .foregroundStyle(.secondary)
                        }
                    if let previewTitle {
                        Text(previewTitle).font(.title3.bold())
                    }
                    Spacer()
                }
                .frame(width: 420)
            }
            .padding(36)
            .foregroundStyle(.white)
        }
    }

    private func searchKey(_ value: String) -> some View {
        Button(value == " " ? "␣" : value) {
            searchText.append(value)
        }
        .frame(width: 54, height: 44)
        .background(Color.white.opacity(0.08), in: RoundedRectangle(cornerRadius: 8))
    }
}
