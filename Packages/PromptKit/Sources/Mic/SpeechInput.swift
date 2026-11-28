import AVFoundation
import OSLog
import Observation
import Speech

private let log = Logger(subsystem: Bundle.main.bundleIdentifier ?? "PromptApp", category: "mic")

/// The composer's mic: the microphone into Apple's speech recogniser, the words so far in
/// `transcript` as the person speaks. On-device where the language supports it. Tap to start,
/// tap to stop; pauses don't stop it, and what was heard stays in the box to edit and send.
@Observable
public final class SpeechInput {
    public private(set) var isListening = false
    public private(set) var transcript = ""
    public var error: String?
    /// What the fake mic "hears" in UI tests (`-fake-speech`, DEBUG builds).
    public var fakePhrase = "hello"

    public init() {}

    private let engine = AVAudioEngine()
    private var request: SFSpeechAudioBufferRecognitionRequest?
    private var task: SFSpeechRecognitionTask?
    private var recognizer: SFSpeechRecognizer?

    /// Whether this start asks for on-device recognition. The Simulator offers it but its model
    /// fails to load (kLSRErrorDomain 300), so there, and after such a failure on a device, Apple's
    /// server recognition is used instead.
    private var useOnDevice: Bool = {
        #if targetEnvironment(simulator)
            return false
        #else
            return true
        #endif
    }()

    /// The words heard before the recogniser last restarted or started a new utterance;
    /// `transcript` is these plus `live`.
    private var committed = ""
    /// The current utterance, as the recogniser last reported it.
    private var live = ""
    /// The person tapped stop (as opposed to the recogniser ending on its own).
    private var userStopped = false
    /// Which recognition run a callback belongs to; a late callback from an earlier run is ignored.
    private var generation = 0
    /// Restarts in a row with nothing new heard, so a recogniser that keeps failing can't loop.
    private var emptyRestarts = 0

    /// Starts listening. `isListening` turns on at once, so the mic shows it on the tap, before the
    /// permission check and audio setup finish.
    public func start() async {
        guard !isListening else { return }
        isListening = true
        userStopped = false
        error = nil
        transcript = ""
        committed = ""
        live = ""
        emptyRestarts = 0
        #if DEBUG
            if ProcessInfo.processInfo.arguments.contains("-fake-speech") {
                fakeSpeech()
                return
            }
        #endif
        guard await Self.allowed() else {
            log.error("start: permission refused")
            error = "Allow the microphone and speech recognition in Settings to speak a prompt."
            isListening = false
            return
        }
        guard !userStopped else { return }
        begin()
    }

    /// One recognition run: the microphone into a fresh request. Apple's recogniser ends a run on
    /// its own (after about a minute, or a long pause); `restart()` then starts the next one and
    /// the words carry on, so there's no limit on how long someone speaks.
    private func begin() {
        let recognizer = SFSpeechRecognizer(locale: Locale.current) ?? SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
        guard let recognizer, recognizer.isAvailable else {
            error = "Speech recognition isn’t available right now. Type it instead."
            finish()
            return
        }
        self.recognizer = recognizer
        generation += 1
        let run = generation
        do {
            try AudioSession.forRecording()
            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.addsPunctuation = true
            request.requiresOnDeviceRecognition = useOnDevice && recognizer.supportsOnDeviceRecognition
            self.request = request

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0, format.channelCount > 0 else {
                throw MicError.noInput
            }
            input.removeTap(onBus: 0)
            input.installTap(onBus: 0, bufferSize: 1024, format: format, block: Self.tap(into: request))
            engine.prepare()
            try engine.start()

            task = recognizer.recognitionTask(
                with: request,
                resultHandler: Self.results { [weak self] text, isFinal, error in
                    Task { @MainActor [weak self] in
                        self?.handle(run: run, text: text, isFinal: isFinal, error: error)
                    }
                })
        } catch {
            log.error("begin failed: \(String(describing: error), privacy: .public)")
            self.error = "The microphone isn’t available right now. Check that no other app is using it."
            finish()
        }
    }

    /// The audio tap runs on an audio thread, so it's built outside the main actor.
    private nonisolated static func tap(into request: SFSpeechAudioBufferRecognitionRequest) -> AVAudioNodeTapBlock {
        nonisolated(unsafe) let request = request
        return { buffer, _ in request.append(buffer) }
    }

    /// The recogniser calls back on its own queue; this hands the plain values on.
    private nonisolated static func results(
        _ deliver: @escaping @Sendable (String?, Bool, (any Error)?) -> Void
    ) -> @Sendable (SFSpeechRecognitionResult?, (any Error)?) -> Void {
        { result, error in
            deliver(result?.bestTranscription.formattedString, result?.isFinal ?? false, error)
        }
    }

    private func handle(run: Int, text: String?, isFinal: Bool, error: (any Error)?) {
        guard run == generation else { return }
        if let text, !text.isEmpty {
            // After a pause the recogniser can start a fresh utterance in the same run, and its
            // results then hold only the new words. Keep what came before; never drop words.
            if Self.isNewUtterance(text, after: live) {
                committed = Self.join(committed, live)
            }
            live = text
            transcript = Self.join(committed, live)
            emptyRestarts = 0
        }
        if let error { log.error("recognition error: \(String(describing: error), privacy: .public)") }
        guard isFinal || error != nil else { return }
        // After a tap on stop, this is the run's last result: keep its words and stop here.
        guard isListening, !userStopped else { return }

        let nsError = error as NSError?
        if let nsError, nsError.domain == "kLSRErrorDomain", useOnDevice {
            // The local model wouldn't load: carry on with server recognition.
            useOnDevice = false
            restart()
            return
        }
        if nsError.map(Self.isQuiet) ?? true, emptyRestarts < 3 {
            // The recogniser ended this run itself (a pause, or its time limit): keep listening.
            restart()
            return
        }
        if transcript.isEmpty, let nsError, !Self.isQuiet(nsError) {
            self.error = "Couldn’t hear that. Try again, or type it."
        }
        finish()
    }

    private func restart() {
        committed = transcript
        live = ""
        emptyRestarts += 1
        stopAudio()
        begin()
    }

    #if DEBUG
        /// UI tests can't use a microphone: this "hears" `fakePhrase` a few words at a
        /// time, the way the recogniser's partial results arrive, until stop is tapped.
        private func fakeSpeech() {
            let words = fakePhrase.split(separator: " ")
            Task {
                var count = 0
                while isListening, !userStopped, count < words.count {
                    try? await Task.sleep(for: .milliseconds(300))
                    guard isListening, !userStopped else { return }
                    count = min(words.count, count + Int.random(in: 1...3))
                    transcript = words.prefix(count).joined(separator: " ")
                }
            }
        }
    #endif

    /// Stops listening; what was heard stays in `transcript`.
    public func stop() {
        guard isListening else { return }
        userStopped = true
        request?.endAudio()
        task?.finish()
        finish()
    }

    private func stopAudio() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        request = nil
        task = nil
    }

    private func finish() {
        if request != nil || engine.isRunning { stopAudio() }
        isListening = false
        AudioSession.endRecording()
    }

    private static func join(_ first: String, _ second: String) -> String {
        [first, second].filter { !$0.isEmpty }.joined(separator: " ")
    }

    /// A result that isn't a revision of the last one but the start of a new utterance: much
    /// shorter, and not just the start of what was there ("ten rounds" → "10 rounds" is a revision).
    nonisolated public static func isNewUtterance(_ new: String, after old: String) -> Bool {
        guard old.count >= 4 else { return false }
        let newChars = Array(new.lowercased()), oldChars = Array(old.lowercased())
        guard Double(newChars.count) < Double(oldChars.count) * 0.6 else { return false }
        let shared = zip(newChars, oldChars).prefix { $0 == $1 }.count
        return shared < newChars.count
    }

    /// Cancelling or a pause with no speech is not a failure to show.
    private static func isQuiet(_ error: NSError) -> Bool {
        error.domain == "kAFAssistantErrorDomain" && [203, 216, 1110, 301].contains(error.code)
    }

    private static func allowed() async -> Bool {
        let mic = await AVAudioApplication.requestRecordPermission()
        guard mic else { return false }
        return await speechAuthorization() == .authorized
    }

    /// iOS answers on a background queue the first time it asks. Built outside the main actor, the
    /// callback isn't main-actor code; inside it, Swift traps when the answer comes off the main
    /// thread (the app crashed on the first mic tap).
    private nonisolated static func speechAuthorization() async -> SFSpeechRecognizerAuthorizationStatus {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { @Sendable status in continuation.resume(returning: status) }
        }
    }
}

/// Why the mic couldn't start.
enum MicError: LocalizedError {
    case noInput

    var errorDescription: String? { "No microphone input." }
}
