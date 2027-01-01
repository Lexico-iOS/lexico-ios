import AVFoundation

/// Plays the recorded voice pack in `Resources/Voices` (letter names `name_a`…`name_z`, instructions `vo_…`,
/// words `word_…`, stories `story_…` and effects `sfx_…`), one clip after another.
///
/// Used by Tap the Letter, Sound Safari, Listen & Match and Bubble Pop instead of the text-to-speech voice:
/// a single letter always plays its recorded name, because a speech voice garbles single letters.
@MainActor
final class VoicePack: NSObject, AVAudioPlayerDelegate {
    static let shared = VoicePack()

    private var player: AVAudioPlayer?
    private var queue: [URL] = []

    /// Plays clips in order, e.g. ["vo_touch_letter", "name_d"] ("Touch the letter you hear!" "D").
    /// A missing clip is left out. Returns how long the whole line takes, so a game can wait for it.
    @discardableResult
    func say(_ clips: [String]) -> Double {
        stop()
        SpeechService.shared.stop()   // never two voices at once
        let urls = clips.compactMap { Bundle.main.url(forResource: $0, withExtension: "m4a") }
        let seconds = urls.reduce(0) { $0 + ((try? AVAudioPlayer(contentsOf: $1))?.duration ?? 0) }
        guard let first = urls.first else { return 0 }
        try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
        try? AVAudioSession.sharedInstance().setActive(true)
        queue = Array(urls.dropFirst())
        start(first)
        return seconds
    }

    func stop() {
        queue = []
        player?.stop()
        player = nil
    }

    private func start(_ url: URL) {
        guard let player = try? AVAudioPlayer(contentsOf: url) else { return }
        player.delegate = self
        player.play()
        self.player = player
    }

    nonisolated func audioPlayerDidFinishPlaying(_ finished: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor in
            guard finished === self.player, !self.queue.isEmpty else { return }
            self.start(self.queue.removeFirst())
        }
    }
}
