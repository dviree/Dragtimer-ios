import ActivityKit
import AVFoundation
import Foundation
import OSLog
import SwiftUI
import UIKit
import UserNotifications

@MainActor
final class WorkoutModel: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published private(set) var frame = WorkoutTimeline.frame(at: -1)
    @Published private(set) var muted = UserDefaults.standard.bool(forKey: "muted")
    @Published private(set) var reminderText = "09:00 · 13:00 · 19:00"
    @Published private(set) var remindersDenied = false
    @Published private(set) var liveStatus = "Live Activity"
    @Published private(set) var liveDetail = "Ingen aktivitet har begärts ännu."
    @Published private(set) var liveStatusOK = false
    @Published private(set) var voiceDetail = "Svenska"
    @Published private(set) var enhancedVoiceAvailable = false
    private let liveLogger = Logger(subsystem: "se.dviree.dragtimer", category: "LiveActivity")
    private var liveStateObserver: Task<Void, Never>?
    private var diagnosticSmokeStarted = false

    private var startDate: Date?
    private var timer: Timer?
    private var backgroundTask: UIBackgroundTaskIdentifier = .invalid
    private var activity: Activity<WorkoutAttributes>?
    private var liveUpdate: Task<Void, Never>?
    private let speech = AVSpeechSynthesizer()
    private var swedishVoice: AVSpeechSynthesisVoice?
    private var player: AVAudioPlayer?
    private var audioActive = false
    private var isBackground = false
    private var hasRestored = false
    private var remindersSyncing = false
    private let startKey = "workoutStartEpoch"

    @Published private(set) var completedPasses: [Date] = (UserDefaults.standard.array(forKey: "completedPasses") as? [Date]) ?? []

    private func recordPass(_ date: Date) {
        completedPasses.append(date)
        UserDefaults.standard.set(completedPasses, forKey: "completedPasses")
    }

    var running: Bool { startDate != nil }

    var installedWidgetIDs: [String] {
        guard let directory = Bundle.main.builtInPlugInsURL,
              let urls = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)
        else { return [] }
        return urls.filter { $0.pathExtension == "appex" }.compactMap { url in
            guard let bundle = Bundle(url: url),
                  let info = bundle.infoDictionary,
                  let extensionInfo = info["NSExtension"] as? [String: Any],
                  extensionInfo["NSExtensionPointIdentifier"] as? String == "com.apple.widgetkit-extension"
            else { return nil }
            return bundle.bundleIdentifier
        }
    }

    var liveAllowed: Bool { ActivityAuthorizationInfo().areActivitiesEnabled }

    private func refreshLiveAvailability() {
        if installedWidgetIDs.isEmpty {
            liveStatusOK = false
            liveStatus = "Live Activity-tillägg saknas"
        } else if !liveAllowed {
            liveStatusOK = false
            liveStatus = "Live Activity är avstängd"
        } else if !running {
            liveStatusOK = true
            liveStatus = "Live Activity redo"
        }
    }

    func openAppSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
    }


    func sceneChanged(_ phase: ScenePhase) {
        switch phase {
        case .active:
            isBackground = false
            if !running { refreshSwedishVoice() }
            if !hasRestored {
                hasRestored = true
                restore()
            }
            if running {
                UIApplication.shared.isIdleTimerDisabled = true
                beginBackgroundAllowance()
                scheduleTimer(interval: 0.05)
                tick()
                if running && !muted && player?.isPlaying != true { startAudio() }
            }
            refreshLiveAvailability()
            if running && activity == nil { startLiveActivity() }
            #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("--live-smoke") {
                if !diagnosticSmokeStarted {
                    diagnosticSmokeStarted = true
                    Task {
                        try? await Task.sleep(nanoseconds: 1_000_000_000)
                        if !running { start() }
                    }
                }
                return
            }
            #endif
            Task { await refreshReminders(prompt: true) }
        case .background:
            isBackground = true
            UIApplication.shared.isIdleTimerDisabled = false
            if running {
                tick()
                if running { scheduleTimer(interval: 0.1) }
            }
        case .inactive:
            break
        @unknown default:
            break
        }
    }

    func primaryTapped() {
        if running {
            finish(completed: false)
        } else if frame.phase == .done {
            frame = WorkoutTimeline.frame(at: -1)
        } else {
            start()
        }
    }

    private func start() {
        guard !running else { return }
        refreshSwedishVoice()
        let oldActivities = Activity<WorkoutAttributes>.activities
        Task {
            for old in oldActivities { await old.end(nil, dismissalPolicy: .immediate) }
        }
        let now = Date()
        startDate = now
        persistStart(now)
        frame = WorkoutTimeline.frame(at: 0)
        UIApplication.shared.isIdleTimerDisabled = true
        beginBackgroundAllowance()
        startLiveActivity()
        startAudio()
        announce(frame.phase)
        scheduleTimer(interval: 0.05)
    }

    func skipPreparation() {
        guard running, frame.phase == .ready else { return }
        startDate = Date().addingTimeInterval(-WorkoutTimeline.readyDuration)
        if let date = startDate { persistStart(date) }
        startAudio()
        tick(forceActivity: true)
    }

    func toggleSound() {
        muted.toggle()
        UserDefaults.standard.set(muted, forKey: "muted")
        if muted { stopAudio() }
        else if running {
            startAudio()
            announce(frame.phase)
        }
    }

    private func persistStart(_ date: Date) {
        UserDefaults.standard.set(date.timeIntervalSince1970, forKey: startKey)
    }

    private func restore() {
        let saved = UserDefaults.standard.double(forKey: startKey)
        let now = Date()
        if saved > 0 {
            let date = Date(timeIntervalSince1970: saved)
            let elapsed = now.timeIntervalSince(date)
            if elapsed >= 0 && elapsed < WorkoutTimeline.duration {
                startDate = date
                frame = WorkoutTimeline.frame(at: elapsed)
                activity = Activity<WorkoutAttributes>.activities.first
                if activity == nil { startLiveActivity() } else { updateLiveActivity() }
                return
            }
            if elapsed >= WorkoutTimeline.duration { recordPass(date.addingTimeInterval(WorkoutTimeline.duration)) }
            UserDefaults.standard.removeObject(forKey: startKey)
            frame = WorkoutTimeline.frame(at: WorkoutTimeline.duration)
        }
        let abandoned = Activity<WorkoutAttributes>.activities
        Task {
            for old in abandoned { await old.end(nil, dismissalPolicy: .immediate) }
        }
    }

    private func scheduleTimer(interval: TimeInterval) {
        timer?.invalidate()
        guard running else { return }
        let clock = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        timer = clock
        RunLoop.main.add(clock, forMode: .common)
    }

    private func tick(forceActivity: Bool = false) {
        guard let start = startDate else { return }
        let next = WorkoutTimeline.frame(at: max(0, Date().timeIntervalSince(start)))
        if next.phase == .done {
            finish(completed: true)
            return
        }
        let changed = next.phase != frame.phase || next.round != frame.round
        frame = next
        if changed { announce(next.phase) }
        if changed || forceActivity { updateLiveActivity() }
    }

    private func beginBackgroundAllowance() {
        guard running, backgroundTask == .invalid else { return }
        backgroundTask = UIApplication.shared.beginBackgroundTask(withName: "Finish current workout") { [weak self] in
            // The system can suspend a muted session early. The absolute date
            // remains authoritative and the Live Activity timer still reaches 0.
            self?.tick()
            self?.endBackgroundAllowance()
        }
    }

    private func endBackgroundAllowance() {
        let token = backgroundTask
        backgroundTask = .invalid
        if token != .invalid { UIApplication.shared.endBackgroundTask(token) }
    }

    private func finish(completed: Bool) {
        guard running else { return }
        let end = startDate?.addingTimeInterval(WorkoutTimeline.duration)
        if completed, let end { recordPass(end) }
        timer?.invalidate()
        timer = nil
        startDate = nil
        UserDefaults.standard.removeObject(forKey: startKey)
        UIApplication.shared.isIdleTimerDisabled = false
        finishAudio(completed: completed, end: end)
        frame = WorkoutTimeline.frame(at: completed ? WorkoutTimeline.duration : -1)
        let finishingActivities = Activity<WorkoutAttributes>.activities
        activity = nil
        liveStateObserver?.cancel()
        liveStateObserver = nil
        if !finishingActivities.isEmpty {
            liveDetail += "\nAktiviteten avslutades."
        }
        refreshLiveAvailability()
        liveUpdate?.cancel()
        liveUpdate = nil
        let token = backgroundTask
        backgroundTask = .invalid
        Task {
            // End the Live Activity before releasing the finite background task.
            for item in finishingActivities {
                await item.end(nil, dismissalPolicy: .immediate)
            }
            if token != .invalid { UIApplication.shared.endBackgroundTask(token) }
        }
    }

    private func activityContent() -> ActivityContent<WorkoutAttributes.ContentState>? {
        guard let start = startDate else { return nil }
        let end = start.addingTimeInterval(WorkoutTimeline.duration)
        let state = WorkoutAttributes.ContentState(
            started: start, ends: end, phase: frame.phase, round: frame.round,
            phaseStarted: start.addingTimeInterval(frame.phaseStart),
            phaseEnds: start.addingTimeInterval(frame.phaseEnd))
        return ActivityContent(state: state, staleDate: end, relevanceScore: 100)
    }

    private func startLiveActivity() {
        guard activity == nil, let content = activityContent() else { return }
        guard !installedWidgetIDs.isEmpty else {
            liveStatusOK = false
            liveStatus = "Live Activity-tillägg saknas"
            liveDetail = "Ingen WidgetKit-extension finns i den installerade appen."
            liveLogger.error("No installed WidgetKit extension")
            return
        }
        guard liveAllowed else {
            liveStatusOK = false
            liveStatus = "Live Activity är avstängd"
            liveDetail = "ActivityAuthorizationInfo.areActivitiesEnabled = false. Tillåt liveaktiviteter i iOS-inställningarna."
            liveLogger.error("Live Activities are disabled")
            return
        }
        do {
            let item = try Activity.request(attributes: WorkoutAttributes(name: "Dragtimer"),
                                            content: content, pushType: nil)
            activity = item
            liveStatus = "Live Activity startad"
            liveStatusOK = true
            liveDetail = "ActivityKit skapade en aktivitet. Status: \(String(describing: item.activityState))"
            liveLogger.notice("ActivityKit request succeeded: \(item.id, privacy: .public)")
            liveStateObserver?.cancel()
            liveStateObserver = Task { [weak self] in
                for await state in item.activityStateUpdates {
                    guard !Task.isCancelled, let self else { return }
                    self.liveDetail = "ActivityKit-status: \(String(describing: state))"
                    self.liveLogger.notice("Activity state: \(String(describing: state), privacy: .public)")
                    if state == .dismissed || state == .ended {
                        self.liveStatus = "Live Activity avslutad"
                        self.liveStatusOK = false
                    }
                }
            }
        } catch {
            let failure = error as NSError
            liveStatusOK = false
            liveStatus = "Live Activity kunde inte starta"
            liveDetail = "\(failure.localizedDescription) (\(failure.domain), \(failure.code))"
            liveLogger.error("Activity request failed: \(self.liveDetail, privacy: .public)")
        }
    }

    private func updateLiveActivity() {
        guard let live = activity, let content = activityContent() else { return }
        liveUpdate?.cancel()
        liveUpdate = Task {
            if !Task.isCancelled { await live.update(content) }
        }
    }

    private func startAudio() {
        guard !muted, let start = startDate else { return }
        playAudio(at: max(0, Date().timeIntervalSince(start)))
    }

    private func playAudio(at offset: TimeInterval) {
        guard !muted,
              let url = Bundle.main.url(forResource: "WorkoutCues", withExtension: "wav") else { return }
        stopAudio()
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
            audioActive = true
            let cuePlayer = try AVAudioPlayer(contentsOf: url)
            cuePlayer.delegate = self
            cuePlayer.volume = 0.8
            cuePlayer.prepareToPlay()
            cuePlayer.currentTime = min(cuePlayer.duration, max(0, offset))
            player = cuePlayer
            if !cuePlayer.play() { stopAudio() }
        } catch {
            print("Audio unavailable: \(error)")
            stopAudio()
        }
    }

    private func finishAudio(completed: Bool, end: Date?) {
        speech.stopSpeaking(at: .immediate)
        guard completed, !muted, let end,
              Date().timeIntervalSince(end) < 1 else {
            stopAudio()
            return
        }

        // The workout ends at 39 s, but the distinct completion signal lives
        // after that point in the cue track. Do not cut it off at timer zero.
        if let cuePlayer = player, cuePlayer.isPlaying {
            if cuePlayer.currentTime < WorkoutTimeline.duration - 0.1 {
                cuePlayer.currentTime = WorkoutTimeline.duration
            }
        } else {
            playAudio(at: WorkoutTimeline.duration)
        }

        // The delegate releases the audio session when playback finishes.
        // Also bound the cleanup if playback is interrupted or no callback arrives.
        guard let cuePlayer = player else { return }
        let cueID = ObjectIdentifier(cuePlayer)
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            guard let self, !self.running, let current = self.player,
                  ObjectIdentifier(current) == cueID else { return }
            self.stopAudio()
        }
    }

    private func stopAudio() {
        speech.stopSpeaking(at: .immediate)
        player?.stop()
        player = nil
        if audioActive {
            try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
            audioActive = false
        }
    }

    // Select the best installed Swedish voice, not just the compact default.
    // Re-evaluate on foreground entry and each new workout, so a newly
    // downloaded voice takes effect automatically.
    private func refreshSwedishVoice() {
        let defaultVoice = AVSpeechSynthesisVoice(language: "sv-SE")
        let defaultID = defaultVoice?.identifier
        let candidates = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.lowercased() == "sv-se" || $0.language.lowercased().hasPrefix("sv-")
        }
        let best = candidates.sorted { lhs, rhs in
            if lhs.quality != rhs.quality {
                return lhs.quality.rawValue > rhs.quality.rawValue
            }
            if (lhs.identifier == defaultID) != (rhs.identifier == defaultID) {
                return lhs.identifier == defaultID
            }
            if (lhs.language == "sv-SE") != (rhs.language == "sv-SE") {
                return lhs.language == "sv-SE"
            }
            return lhs.identifier < rhs.identifier
        }.first ?? defaultVoice
        swedishVoice = best
        if let voice = best {
            enhancedVoiceAvailable = voice.quality.rawValue > AVSpeechSynthesisVoiceQuality.default.rawValue
            let quality: String
            switch voice.quality {
            case .premium: quality = "Premium"
            case .enhanced: quality = "Förbättrad"
            default: quality = "Standard"
            }
            voiceDetail = "\(voice.name) · \(quality)"
        } else {
            enhancedVoiceAvailable = false
            voiceDetail = "Ingen svensk röst installerad"
        }
    }

    private func announce(_ phase: WorkoutPhase) {
        guard !muted, running else { return }
        if swedishVoice == nil { refreshSwedishVoice() }
        guard let voice = swedishVoice else { return }
        let words: String
        switch phase {
        case .ready: words = "Gör dig redo."
        case .pull: words = "Dra nu."
        case .rest: words = "Vila nu."
        case .idle, .done: return
        }
        speech.stopSpeaking(at: .immediate)
        let line = AVSpeechUtterance(string: words)
        line.voice = voice
        line.rate = AVSpeechUtteranceDefaultSpeechRate * 0.90
        line.pitchMultiplier = 1.0
        line.volume = 1.0
        // Let the short phase beep finish first so the first syllable is clear.
        line.preUtteranceDelay = 0.18
        speech.speak(line)
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        let cueID = ObjectIdentifier(player)
        Task { @MainActor [weak self] in
            guard let self, let current = self.player,
                  ObjectIdentifier(current) == cueID else { return }
            if self.running { self.tick() }
            // tick() can start replacement audio if playback failed.
            // Never stop a different player or a newer workout.
            if let current = self.player, ObjectIdentifier(current) == cueID {
                self.stopAudio()
            }
        }
    }

    func reminderTapped() {
        if remindersDenied {
            if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
        } else {
            Task { await refreshReminders(prompt: true) }
        }
    }

    func refreshReminders(prompt: Bool) async {
        guard !remindersSyncing else { return }
        remindersSyncing = true
        defer { remindersSyncing = false }
        let center = UNUserNotificationCenter.current()
        var settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined && prompt {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
            settings = await center.notificationSettings()
        }
        switch settings.authorizationStatus {
        case .authorized, .provisional, .ephemeral:
            remindersDenied = false
            do {
                for hour in [9, 13, 19] {
                    var components = DateComponents()
                    components.hour = hour
                    components.minute = 0
                    let content = UNMutableNotificationContent()
                    content.title = "Dags för Dragtimer"
                    content.body = "Ta en kort stund för dagens dragövning."
                    content.sound = .default
                    let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: true)
                    let request = UNNotificationRequest(identifier: "daily-workout-\(hour)", content: content, trigger: trigger)
                    try await center.add(request)
                }
                reminderText = "09:00 · 13:00 · 19:00"
            } catch {
                reminderText = "Kunde inte schemalägga påminnelser – tryck för att försöka igen"
            }
        case .denied:
            remindersDenied = true
            reminderText = "Påminnelser av – aktivera i Inställningar"
        default:
            remindersDenied = false
            reminderText = "Aktivera påminnelser 09:00 · 13:00 · 19:00"
        }
    }
}
