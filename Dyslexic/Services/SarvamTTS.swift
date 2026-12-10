import CryptoKit
import Foundation
import os

/// Natural Indian English speech from Sarvam AI (Bulbul text to speech).
///
/// Every line is fetched once and saved in the app's Caches folder, so a line that has been
/// heard before plays instantly and also works offline. If the network or the key fails,
/// `audioFile(for:)` returns nil and `SpeechService` falls back to the on-device Indian voice.
///
/// The API key comes from `Secrets.sarvamAPIKey` (Dyslexic/Config/Secrets.swift, kept out of git).
enum SarvamTTS {
    /// The voice, speed and pitch come from `AppSettings` (chosen on the Settings screen).
    static let model = "bulbul:v3"
    static let language = "en-IN"

    private static let endpoint = URL(string: "https://api.sarvam.ai/text-to-speech")!
    private static let log = Logger(subsystem: "Dyslexic", category: "Sarvam")

    static var isConfigured: Bool { !Secrets.sarvamAPIKey.isEmpty }

    /// Returns a local WAV file for `text` (from the cache, or fetched now), or nil on failure.
    static func audioFile(for text: String, pace: Double, speaker: String, pitch: Double) async -> URL? {
        guard isConfigured else { return nil }
        let pace = (pace * 100).rounded() / 100
        let pitch = (pitch * 100).rounded() / 100
        let file = cacheURL(text: text, pace: pace, speaker: speaker, pitch: pitch)
        if FileManager.default.fileExists(atPath: file.path) { return file }

        var request = URLRequest(url: endpoint, timeoutInterval: 8)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(Secrets.sarvamAPIKey, forHTTPHeaderField: "api-subscription-key")
        let body: [String: Any] = [
            "text": text,
            "language_code": language,
            "model": model,
            "speaker": speaker,
            "pace": pace,
            "pitch": pitch,
            "speech_sample_rate": 24000,
        ]
        request.httpBody = try? JSONSerialization.data(withJSONObject: body)

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard status == 200 else {
                log.error("Sarvam TTS failed with HTTP \(status): \(String(decoding: data.prefix(300), as: UTF8.self), privacy: .public)")
                return nil
            }
            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let base64 = (json["audios"] as? [String])?.first,
                  let audio = Data(base64Encoded: base64) else {
                log.error("Sarvam TTS returned no audio")
                return nil
            }
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try audio.write(to: file, options: .atomic)
            return file
        } catch {
            log.error("Sarvam TTS request failed: \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    private static func cacheURL(text: String, pace: Double, speaker: String, pitch: Double) -> URL {
        let key = "\(model)|\(speaker)|\(language)|\(pace)|\(pitch)|\(text)"
        let hash = SHA256.hash(data: Data(key.utf8)).map { String(format: "%02x", $0) }.joined()
        return FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("SarvamSpeech", isDirectory: true)
            .appendingPathComponent(hash + ".wav")
    }
}
