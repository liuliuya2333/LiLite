import AVFoundation
import UIKit

/// The app's one owner of the shared audio session. Every player used to change it for itself:
/// mpv made it mixable each time a file opened and shut it off each time one closed, and the
/// listening queue shut it off between two tracks. In the background either one hands the sound
/// to another app, and iOS may then refuse to give it back.
@MainActor final class PlaybackAudioSession {
  static let shared = PlaybackAudioSession()
  private var holders = Set<UUID>()
  private var closing: Task<Void, Never>?
  private var reclaims: [UUID: Task<Void, Never>] = [:]
  private var cover = UIBackgroundTaskIdentifier.invalid
  private var session: AVAudioSession { .sharedInstance() }

  /// Takes the session for `id` as the phone's main audio (never mixed with other apps).
  func activate(_ id: UUID, mode: AVAudioSession.Mode) throws {
    try session.setCategory(.playback, mode: mode)
    try session.setActive(true)
    closing?.cancel()
    closing = nil
    holders.insert(id)
    endCover()
  }

  /// `id` has nothing left to play. The session closes only once nobody has asked for it again:
  /// the next video or track usually does, a network request later.
  func release(_ id: UUID) {
    cancelReclaim(id)
    guard holders.remove(id) != nil, holders.isEmpty else { return }
    let background = UIApplication.shared.applicationState == .background
    if background { coverGap() }
    closing?.cancel()
    closing = Task { [weak self] in
      do { try await Task.sleep(for: .seconds(background ? 20 : 2)) } catch { return }
      guard let self, self.holders.isEmpty else { return }
      self.closing = nil
      if !VideoInterruptionRecovery.shared.anyPlaying {
        try? self.session.setActive(false, options: .notifyOthersOnDeactivation)
      }
      self.endCover()
    }
  }

  /// Between two items nothing sounds, and iOS suspends a silent app in the background within
  /// seconds: ask for the time the next one needs to load.
  func coverGap() {
    guard cover == .invalid, UIApplication.shared.applicationState == .background else { return }
    cover = UIApplication.shared.beginBackgroundTask(withName: "Next audio item") { [weak self] in
      MainActor.assumeIsolated {
        self?.reclaims.values.forEach { $0.cancel() }
        self?.reclaims.removeAll()
        self?.endCover()
      }
    }
  }
  private func endCover() {
    guard cover != .invalid, reclaims.isEmpty else { return }
    let ended = cover
    cover = .invalid
    UIApplication.shared.endBackgroundTask(ended)
  }

  /// Another app took the sound while this one played in the background. Many only hold it for a
  /// moment (a launch sound, a muted clip) and hand it back without telling anyone, so no resume
  /// advice ever arrives. Try again for a short while. The session is not mixable, so iOS refuses
  /// for as long as the other app really holds it: a call, a recording or its music is never
  /// talked over. In the foreground only the system's own advice counts.
  func reclaim(_ id: UUID, mode: AVAudioSession.Mode, resume: @escaping @MainActor () -> Void) {
    cancelReclaim(id)
    guard UIApplication.shared.applicationState == .background else { return }
    coverGap()
    reclaims[id] = Task { [weak self] in
      for wait in [1.0, 1, 2, 2, 3, 3, 4, 4, 4] {
        do { try await Task.sleep(for: .seconds(wait)) } catch { return }
        guard let self, UIApplication.shared.applicationState == .background else { break }
        guard !self.session.isOtherAudioPlaying, (try? self.activate(id, mode: mode)) != nil else { continue }
        self.reclaims[id] = nil
        resume()
        self.endCover()
        return
      }
      guard let self, !Task.isCancelled else { return }
      self.reclaims[id] = nil
      self.endCover()
    }
  }
  func isReclaiming(_ id: UUID) -> Bool { reclaims[id] != nil }
  func cancelReclaim(_ id: UUID) {
    guard let task = reclaims.removeValue(forKey: id) else { return }
    task.cancel()
    if closing == nil { endCover() }
  }
}
