// Letter videos: short 2D films that introduce a letter and its character (e.g. Danny the dog for D).
// They are made in the LetterVideos/ folder (Remotion) and copied to Resources/Videos/.
//
// • The film plays full screen with no player controls, so a child can't get lost in menus.
// • The film is 16:9 and the iPad is not, so the space around it is filled with the film's own sky
//   and grass colours and blends in.
// • Back (top left) returns to the learning path. Skip (top right) goes straight on.
// • When the film ends, the next screen fades in by itself.

import AVFoundation
import SwiftUI

/// Plays a letter video first, then shows `next` in the same place. Back on `next` still returns
/// to the screen that opened this one.
struct PlayVideoFirst<Next: View>: View {
    let video: String // file name in Resources/Videos, without ".mp4"
    @ViewBuilder var next: () -> Next

    @State private var finished = false

    var body: some View {
        ZStack {
            if finished {
                next()
                    .transition(.opacity)
            } else {
                LetterVideoView(video: video) {
                    withAnimation(.easeInOut(duration: 0.5)) { finished = true }
                }
                .transition(.opacity)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Full-screen player for one letter video. Calls `onDone` when the film ends or the child taps Skip.
struct LetterVideoView: View {
    let video: String
    let onDone: () -> Void

    @State private var player: AVPlayer?
    @State private var done = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase

    // Top and bottom colours of the film, used to fill the space around it.
    private let sky = Color(hex: 0xC6E7FA)
    private let grass = Color(hex: 0xAFD98B)
    private let ink = Color(hex: 0x2F2B25)
    private let border = Color(hex: 0xECE5D5)

    var body: some View {
        GeometryReader { geo in
            let s = min(geo.size.width / 1366, geo.size.height / 1024)
            ZStack {
                if let player {
                    PlayerLayerView(player: player)
                        .accessibilityLabel("Video about the letter \(video.split(separator: "-").last.map { $0.uppercased() } ?? "")")
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .background {
                VStack(spacing: 0) {
                    sky
                    grass
                }
                .ignoresSafeArea()
            }
            .overlay(alignment: .top) {
                HStack {
                    Button {
                        finish(goOn: false)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 22 * s, weight: .semibold))
                            .foregroundStyle(ink)
                            .frame(width: 58 * s, height: 58 * s)
                            .background(RoundedRectangle(cornerRadius: 18 * s, style: .continuous).fill(.white))
                            .overlay(RoundedRectangle(cornerRadius: 18 * s, style: .continuous).strokeBorder(border, lineWidth: 1.5 * s))
                    }
                    .accessibilityLabel("Back")

                    Spacer()

                    Button {
                        finish(goOn: true)
                    } label: {
                        HStack(spacing: 8 * s) {
                            Text("Skip")
                            Image(systemName: "forward.fill")
                        }
                        .font(.system(size: 20 * s, weight: .bold, design: .rounded))
                        .foregroundStyle(ink)
                        .padding(.horizontal, 22 * s)
                        .frame(height: 58 * s)
                        .background(Capsule().fill(.white.opacity(0.9)))
                        .overlay(Capsule().strokeBorder(border, lineWidth: 1.5 * s))
                    }
                    .accessibilityLabel("Skip video")
                }
                .padding(.horizontal, 46 * s)
                .padding(.top, 24 * s)
            }
        }
        .toolbar(.hidden, for: .navigationBar)
        .onAppear(perform: start)
        .onDisappear { player?.pause() }
        .onChange(of: scenePhase) { _, phase in
            guard !done else { return }
            if phase == .active { player?.play() } else { player?.pause() }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVPlayerItem.didPlayToEndTimeNotification)) { note in
            if let item = note.object as? AVPlayerItem, item === player?.currentItem {
                finish(goOn: true)
            }
        }
    }

    private func start() {
        guard player == nil else { return }
        SpeechService.shared.stop() // don't talk over the film
        guard let url = Bundle.main.url(forResource: video, withExtension: "mp4") else {
            // No film in the app: go straight on rather than show an empty screen.
            finish(goOn: true)
            return
        }
        Self.useSpeakerAudio()
        let player = AVPlayer(url: url)
        player.preventsDisplaySleepDuringVideoPlayback = true
        self.player = player
        player.play()
    }

    private func finish(goOn: Bool) {
        guard !done else { return }
        done = true
        player?.pause()
        if goOn { onDone() } else { dismiss() }
    }

    /// Makes sure the film's sound plays (also when the iPad is set to silent). Done off the main
    /// thread because changing the audio session can take a moment.
    private static func useSpeakerAudio() {
        DispatchQueue.global(qos: .userInitiated).async {
            let session = AVAudioSession.sharedInstance()
            if session.category != .playback {
                try? session.setCategory(.playback, mode: .default)
            }
            try? session.setActive(true)
        }
    }
}

/// Shows an AVPlayer's picture with no controls, scaled to fit.
private struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer

    func makeUIView(context: Context) -> PlayerUIView {
        let view = PlayerUIView()
        view.playerLayer.player = player
        view.playerLayer.videoGravity = .resizeAspect
        view.backgroundColor = .clear
        return view
    }

    func updateUIView(_ uiView: PlayerUIView, context: Context) {
        uiView.playerLayer.player = player
    }

    final class PlayerUIView: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
}

#Preview {
    NavigationStack {
        PlayVideoFirst(video: "letter-d") {
            Text("Next screen")
        }
    }
}
