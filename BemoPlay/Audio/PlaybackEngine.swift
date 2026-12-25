import AVFoundation
import Foundation
import MediaPlayer

/// The playback engine: AVAudioEngine with two player nodes so tracks can be
/// preloaded (gapless) or overlapped (crossfade), a ten band equalizer, a playback
/// rate control, and Now Playing / remote command integration.
@MainActor
final class PlaybackEngine: ObservableObject {
    // Published state for the UI
    @Published private(set) var currentTrack: Track?
    @Published private(set) var isPlaying = false
    @Published private(set) var currentTime: Double = 0
    @Published private(set) var duration: Double = 0
    @Published private(set) var errorMessage: String?
    @Published private(set) var isSleepTimerActive = false
    @Published private(set) var sleepTimerEndDate: Date?
    @Published var volume: Float = 1.0 {
        didSet { engine.mainMixerNode.outputVolume = volume }
    }
    @Published private(set) var queue: PlaybackQueue

    // Collaborators
    weak var library: LibraryStore?
    weak var stats: StatsStore?
    weak var settings: SettingsStore?

    // Audio graph
    private let engine = AVAudioEngine()
    private let subMixer = AVAudioMixerNode()
    private let equalizer = AVAudioUnitEQ(numberOfBands: 10)
    private let timePitch = AVAudioUnitTimePitch()
    private var players: [AVAudioPlayerNode] = [AVAudioPlayerNode(), AVAudioPlayerNode()]
    private var activeSlot = 0

    /// Playback rate, 0.5× to 2×, pitch preserved.
    @Published private(set) var rate: Float = 1.0

    // Per-slot playback bookkeeping
    private struct Slot {
        var file: AVAudioFile?
        var startFrame: AVAudioFramePosition = 0
        var generation: UInt64 = 0
        var track: Track?
        var prepared = false
    }
    private var slots = [Slot(), Slot()]
    private var generationCounter: UInt64 = 0

    // Crossfade state
    private var crossfading = false
    private var crossfadeTimer: Timer?
    private var crossfadeTarget: Track?

    // Timers and session
    private var progressTimer: Timer?
    private var sleepTimer: Timer?
    private var engineStarted = false
    private var lastRegisteredSeconds: Double = 0

    init() {
        self.queue = PlaybackQueue(trackIDs: [])
        configureGraph()
        observeAudioSession()
        NowPlayingCenter.shared.attach(engine: self)
    }

    // MARK: - Graph

    private func configureGraph() {
        engine.attach(subMixer)
        engine.attach(equalizer)
        engine.attach(timePitch)
        for player in players { engine.attach(player) }
        let standard = AVAudioFormat(standardFormatWithSampleRate: 44_100, channels: 2)
        for index in 0..<players.count {
            engine.connect(players[index], to: subMixer, format: standard)
        }
        engine.connect(subMixer, to: equalizer, format: standard)
        engine.connect(equalizer, to: timePitch, format: standard)
        engine.connect(timePitch, to: engine.mainMixerNode, format: standard)
        equalizer.bypass = true
        timePitch.pitch = 0
        timePitch.rate = 1
        engine.prepare()
    }

    private func startEngineIfNeeded() -> Bool {
        if engineStarted && engine.isRunning { return true }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [])
            try session.setActive(true)
            try engine.start()
            engineStarted = true
            return true
        } catch {
            errorMessage = error.localizedDescription
            return false
        }
    }

    // MARK: - Public transport

    func setQueue(_ ids: [String], startAt index: Int, autoplay: Bool) {
        var newQueue = PlaybackQueue(trackIDs: ids, startAt: index, shuffled: queue.shuffled, repeatMode: queue.repeatMode)
        if queue.shuffled, let current = newQueue.currentTrackID {
            _ = newQueue.jump(to: current)
        }
        queue = newQueue
        if autoplay, let id = queue.currentTrackID {
            play(trackID: id)
        }
    }

    func play(trackID: String) {
        guard let library, let track = library.track(id: trackID) else { return }
        if currentTrack?.id == trackID, isPlaying { return }
        if !queue.trackIDs.contains(trackID) {
            queue = PlaybackQueue(trackIDs: [trackID], startAt: 0, shuffled: false, repeatMode: queue.repeatMode)
        } else {
            _ = queue.jump(to: trackID)
        }
        load(track: track, autoplay: true)
    }

    func togglePlayPause() {
        if isPlaying {
            pause()
        } else if currentTrack == nil, let first = queue.currentTrackID {
            play(trackID: first)
        } else {
            resume()
        }
    }

    func resume() {
        guard let track = currentTrack else {
            if let first = queue.currentTrackID { play(trackID: first) }
            return
        }
        guard startEngineIfNeeded() else { return }
        let slot = activeSlot
        if slots[slot].file == nil {
            load(track: track, autoplay: true)
            return
        }
        players[slot].play()
        isPlaying = true
        startProgressTimer()
        updateNowPlaying()
    }

    func pause() {
        guard isPlaying else { return }
        currentTime = liveTime()
        players[activeSlot].pause()
        isPlaying = false
        stopProgressTimer()
        registerListening()
        updateNowPlaying()
    }

    func next(userInitiated: Bool = true) {
        if crossfading { finishCrossfade(immediately: true) }
        guard let nextID = queue.advance(automatic: !userInitiated) else {
            stopAtEnd()
            return
        }
        if let library, let track = library.track(id: nextID) {
            load(track: track, autoplay: true)
        }
    }

    func previous() {
        if currentTime > 3.0, currentTrack != nil {
            seek(to: 0)
            return
        }
        guard let previousID = queue.goBack(), let library, let track = library.track(id: previousID) else { return }
        load(track: track, autoplay: true)
    }

    func seek(to time: Double) {
        guard let track = currentTrack, let file = slots[activeSlot].file else { return }
        let clamped = min(max(0, time), max(0, duration))
        let wasPlaying = isPlaying
        let frame = AVAudioFramePosition(clamped * file.processingFormat.sampleRate)
        players[activeSlot].stop()
        slots[activeSlot].startFrame = frame
        slots[activeSlot].generation = nextGeneration()
        schedule(slot: activeSlot, from: frame)
        currentTime = clamped
        if wasPlaying {
            players[activeSlot].play()
        }
        updateNowPlaying()
    }

    func setShuffled(_ on: Bool) {
        queue.setShuffled(on)
        objectWillChange.send()
    }

    func setRepeatMode(_ mode: RepeatMode) {
        queue.repeatMode = mode
        objectWillChange.send()
    }

    func clearQueue() {
        let current = currentTrack?.id
        queue = PlaybackQueue(trackIDs: current.map { [$0] } ?? [], startAt: 0, shuffled: false, repeatMode: queue.repeatMode)
        objectWillChange.send()
    }

    func addToQueueNext(_ ids: [String]) {
        queue.insertNext(ids)
        objectWillChange.send()
    }

    func appendToQueue(_ ids: [String]) {
        queue.append(ids)
        objectWillChange.send()
    }

    // MARK: - Loading and scheduling

    private func nextGeneration() -> UInt64 {
        generationCounter += 1
        return generationCounter
    }

    private func load(track: Track, autoplay: Bool) {
        guard let library else { return }
        let url = library.url(for: track)
        guard FileManager.default.fileExists(atPath: url.path) else {
            errorMessage = L10n.t("error.file_missing", language: settings?.language ?? "ar")
            return
        }
        guard let file = try? AVAudioFile(forReading: url) else {
            errorMessage = L10n.t("error.playback_failed", language: settings?.language ?? "ar")
            return
        }
        guard startEngineIfNeeded() else { return }

        crossfading = false
        crossfadeTimer?.invalidate()
        crossfadeTimer = nil

        let slot = activeSlot
        players[slot].stop()
        engine.disconnectNodeOutput(players[slot])
        engine.connect(players[slot], to: subMixer, format: file.processingFormat)
        players[slot].volume = 1

        slots[slot] = Slot(file: file, startFrame: 0, generation: nextGeneration(), track: track, prepared: false)
        // The other slot is now stale.
        players[1 - slot].stop()
        slots[1 - slot] = Slot()

        duration = track.duration > 0 ? track.duration : Double(file.length) / file.processingFormat.sampleRate
        currentTime = 0
        currentTrack = track
        lastRegisteredSeconds = 0
        errorMessage = nil
        schedule(slot: slot, from: 0)

        if autoplay {
            players[slot].play()
            isPlaying = true
            startProgressTimer()
            stats?.registerPlay(trackID: track.id)
        } else {
            isPlaying = false
        }
        updateNowPlaying()
    }

    private func schedule(slot: Int, from frame: AVAudioFramePosition) {
        guard let file = slots[slot].file else { return }
        let remaining = file.length - frame
        guard remaining > 0 else { return }
        let generation = slots[slot].generation
        players[slot].scheduleSegment(
            file,
            startingFrame: frame,
            frameCount: AVAudioFrameCount(remaining),
            at: nil,
            completionCallbackType: .dataPlayedBack
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleSegmentFinished(slot: slot, generation: generation)
            }
        }
    }

    private func handleSegmentFinished(slot: Int, generation: UInt64) {
        guard slots[slot].generation == generation, !crossfading else { return }
        guard slot == activeSlot else { return }
        registerListening()
        guard let nextID = queue.advance(automatic: true) else {
            stopAtEnd()
            return
        }
        if nextID == currentTrack?.id {
            // repeat one
            seek(to: 0)
            players[activeSlot].play()
            isPlaying = true
            return
        }
        if let library, let track = library.track(id: nextID) {
            load(track: track, autoplay: true)
        }
    }

    private func stopAtEnd() {
        players[activeSlot].stop()
        isPlaying = false
        currentTime = 0
        stopProgressTimer()
        updateNowPlaying()
    }

    // MARK: - Progress

    private func liveTime() -> Double {
        let slot = activeSlot
        guard let nodeTime = players[slot].lastRenderTime,
              let playerTime = players[slot].playerTime(forNodeTime: nodeTime) else {
            return currentTime
        }
        let elapsed = Double(playerTime.sampleTime) / playerTime.sampleRate
        let start = Double(slots[slot].startFrame) / (slots[slot].file?.processingFormat.sampleRate ?? 44100)
        return min(duration, max(0, start + elapsed))
    }

    private func startProgressTimer() {
        stopProgressTimer()
        let timer = Timer(timeInterval: 0.2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        progressTimer = timer
    }

    private func stopProgressTimer() {
        progressTimer?.invalidate()
        progressTimer = nil
    }

    private func tick() {
        guard isPlaying else { return }
        currentTime = liveTime()
        let currentSettings = settings
        if !crossfading, let next = upcomingTrackForTransition(), let settings = currentSettings {
            let remaining = duration - currentTime
            if settings.crossfadeSeconds > 0, remaining <= settings.crossfadeSeconds, remaining > 0.05 {
                startCrossfade(to: next, seconds: settings.crossfadeSeconds)
            }
        }
        if Int(currentTime) % 10 == 0, currentTime - lastRegisteredSeconds >= 10, let id = currentTrack?.id {
            stats?.addListening(trackID: id, seconds: currentTime - lastRegisteredSeconds)
            lastRegisteredSeconds = currentTime
        }
    }

    private func upcomingTrackForTransition() -> Track? {
        guard let library else { return nil }
        var probe = queue
        guard let nextID = probe.advance(automatic: true), nextID != currentTrack?.id else { return nil }
        return library.track(id: nextID)
    }

    // MARK: - Crossfade

    private func startCrossfade(to track: Track, seconds: Double) {
        guard let library else { return }
        let url = library.url(for: track)
        guard let file = try? AVAudioFile(forReading: url) else { return }
        let old = activeSlot
        let new = 1 - old

        players[new].stop()
        engine.disconnectNodeOutput(players[new])
        engine.connect(players[new], to: subMixer, format: file.processingFormat)
        players[new].volume = 0
        slots[new] = Slot(file: file, startFrame: 0, generation: nextGeneration(), track: track, prepared: false)
        schedule(slot: new, from: 0)
        players[new].play()

        crossfading = true
        crossfadeTarget = track
        let started = Date()
        let duration = max(0.2, seconds)
        crossfadeTimer?.invalidate()
        let timer = Timer(timeInterval: 0.05, repeats: true) { [weak self] timer in
            Task { @MainActor [weak self] in
                guard let self else { timer.invalidate(); return }
                let progress = min(1.0, Date().timeIntervalSince(started) / duration)
                self.players[old].volume = Float(1 - progress)
                self.players[new].volume = Float(progress)
                if progress >= 1 {
                    timer.invalidate()
                    self.finishCrossfade(immediately: false)
                }
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        crossfadeTimer = timer
    }

    private func finishCrossfade(immediately: Bool) {
        crossfadeTimer?.invalidate()
        crossfadeTimer = nil
        let old = activeSlot
        let new = 1 - old
        players[old].stop()
        players[old].volume = 1
        slots[old] = Slot()
        activeSlot = new
        if let track = crossfadeTarget {
            currentTrack = track
            duration = track.duration > 0 ? track.duration : Double(slots[new].file?.length ?? 0) / (slots[new].file?.processingFormat.sampleRate ?? 44100)
            currentTime = 0
            stats?.registerPlay(trackID: track.id)
            _ = queue.jump(to: track.id)
        }
        crossfadeTarget = nil
        crossfading = false
        isPlaying = true
        updateNowPlaying()
    }

    // MARK: - Listening stats

    private func registerListening() {
        guard let id = currentTrack?.id else { return }
        let listened = max(0, currentTime - lastRegisteredSeconds)
        if listened > 0.5 {
            stats?.addListening(trackID: id, seconds: listened)
        }
        lastRegisteredSeconds = currentTime
    }

    // MARK: - Sleep timer

    func startSleepTimer(minutes: Int) {
        cancelSleepTimer()
        let end = Date().addingTimeInterval(Double(minutes) * 60)
        sleepTimerEndDate = end
        isSleepTimerActive = true
        let timer = Timer(timeInterval: max(1, end.timeIntervalSinceNow), repeats: false) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.pause()
                self.isSleepTimerActive = false
                self.sleepTimerEndDate = nil
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        sleepTimer = timer
    }

    func startSleepTimerEndOfTrack() {
        cancelSleepTimer()
        isSleepTimerActive = true
        sleepTimerEndDate = nil
        endOfTrackStop = true
    }

    private var endOfTrackStop = false

    func cancelSleepTimer() {
        sleepTimer?.invalidate()
        sleepTimer = nil
        isSleepTimerActive = false
        sleepTimerEndDate = nil
        endOfTrackStop = false
    }

    func consumeEndOfTrackStop() -> Bool {
        guard endOfTrackStop else { return false }
        endOfTrackStop = false
        isSleepTimerActive = false
        return true
    }

    /// Picks up metadata the library just changed (a song info edit) without
    /// interrupting playback.
    func refreshCurrentTrack() {
        guard let id = currentTrack?.id, let library, let updated = library.track(id: id) else { return }
        currentTrack = updated
        updateNowPlaying()
    }

    // MARK: - Equalizer

    func applyEqualizer(enabled: Bool, gains: [Double]) {
        equalizer.bypass = !enabled
        let frequencies = SettingsStore.equalizerFrequencies
        for (index, band) in equalizer.bands.enumerated() where index < frequencies.count {
            band.filterType = .parametric
            band.frequency = frequencies[index]
            band.bandwidth = 1.0
            band.gain = Float(index < gains.count ? gains[index] : 0)
            band.bypass = false
        }
    }

    /// Sets the playback rate. Pitch stays at its natural value, so speech and music
    /// keep their tone.
    func setRate(_ newRate: Float) {
        let clamped = min(max(newRate, 0.5), 2.0)
        rate = clamped
        timePitch.rate = clamped
    }

    // MARK: - Now Playing

    private func updateNowPlaying() {
        NowPlayingCenter.shared.update(track: currentTrack, duration: duration, elapsed: currentTime, isPlaying: isPlaying)
    }

    // MARK: - Audio session

    private var sessionObservers: [NSObjectProtocol] = []

    private func observeAudioSession() {
        let center = NotificationCenter.default
        let interruption = center.addObserver(forName: AVAudioSession.interruptionNotification, object: nil, queue: .main) { [weak self] notification in
            guard let info = notification.userInfo,
                  let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
                  let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
            let optionsRaw = info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            let shouldResume = AVAudioSession.InterruptionOptions(rawValue: optionsRaw).contains(.shouldResume)
            Task { @MainActor [weak self] in
                guard let self else { return }
                if type == .began {
                    self.pause()
                } else if shouldResume {
                    self.resume()
                }
            }
        }
        let route = center.addObserver(forName: AVAudioSession.routeChangeNotification, object: nil, queue: .main) { [weak self] notification in
            guard let info = notification.userInfo,
                  let raw = info[AVAudioSessionRouteChangeReasonKey] as? UInt,
                  let reason = AVAudioSession.RouteChangeReason(rawValue: raw),
                  reason == .oldDeviceUnavailable else { return }
            Task { @MainActor [weak self] in self?.pause() }
        }
        sessionObservers = [interruption, route]
    }
}
