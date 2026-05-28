import AppKit

class PreferencesWindowController: NSWindowController {
    private var localRecordingMonitor: Any?
    private var globalRecordingMonitor: Any?
    private var shortcutLabel: NSTextField!
    private var statusLabel: NSTextField!
    private var recordButton: NSButton!
    private var providerPopup: NSPopUpButton!
    private var apiKeyField: NSSecureTextField!
    private var apiKeyStatusLabel: NSTextField!
    private var isRecordingShortcut = false
    var onConfigChanged: ((HotkeyConfig) -> Void)?
    var onSettingsChanged: (() -> Void)?

    convenience init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 300),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "VoicePaste Preferences"
        window.center()
        self.init(window: window)
        buildUI()
    }

    private func buildUI() {
        guard let v = window?.contentView else { return }

        let heading = NSTextField(labelWithString: "Hold-to-dictate shortcut")
        heading.font = .boldSystemFont(ofSize: 13)
        heading.frame = NSRect(x: 20, y: 260, width: 340, height: 18)
        v.addSubview(heading)

        shortcutLabel = NSTextField(labelWithString: currentLabel())
        shortcutLabel.frame = NSRect(x: 20, y: 234, width: 340, height: 18)
        v.addSubview(shortcutLabel)

        statusLabel = NSTextField(labelWithString: "Press any modifier key to record…")
        statusLabel.textColor = .secondaryLabelColor
        statusLabel.font = .systemFont(ofSize: 11)
        statusLabel.frame = NSRect(x: 20, y: 210, width: 340, height: 16)
        statusLabel.isHidden = true
        v.addSubview(statusLabel)

        recordButton = NSButton(title: "Record New Shortcut", target: self, action: #selector(startRecording))
        recordButton.bezelStyle = .rounded
        recordButton.frame = NSRect(x: 20, y: 174, width: 170, height: 28)
        v.addSubview(recordButton)

        let transcriptionHeading = NSTextField(labelWithString: "Transcription")
        transcriptionHeading.font = .boldSystemFont(ofSize: 13)
        transcriptionHeading.frame = NSRect(x: 20, y: 136, width: 340, height: 18)
        v.addSubview(transcriptionHeading)

        let providerLabel = NSTextField(labelWithString: "Provider")
        providerLabel.frame = NSRect(x: 20, y: 104, width: 78, height: 22)
        v.addSubview(providerLabel)

        providerPopup = NSPopUpButton(frame: NSRect(x: 104, y: 100, width: 210, height: 28), pullsDown: false)
        for provider in TranscriptionProvider.allCases {
            providerPopup.addItem(withTitle: provider.displayName)
            providerPopup.lastItem?.representedObject = provider.rawValue
        }
        selectCurrentProvider()
        providerPopup.target = self
        providerPopup.action = #selector(providerChanged)
        v.addSubview(providerPopup)

        let apiKeyLabel = NSTextField(labelWithString: "OpenAI Key")
        apiKeyLabel.frame = NSRect(x: 20, y: 68, width: 78, height: 22)
        v.addSubview(apiKeyLabel)

        apiKeyField = NSSecureTextField(frame: NSRect(x: 104, y: 66, width: 178, height: 24))
        apiKeyField.placeholderString = OpenAIAPIKeyStore.load() == nil ? "sk-..." : "Key saved"
        v.addSubview(apiKeyField)

        let saveButton = NSButton(title: "Save", target: self, action: #selector(saveAPIKey))
        saveButton.bezelStyle = .rounded
        saveButton.frame = NSRect(x: 290, y: 64, width: 70, height: 28)
        v.addSubview(saveButton)

        apiKeyStatusLabel = NSTextField(labelWithString: apiKeyStatus())
        apiKeyStatusLabel.textColor = .secondaryLabelColor
        apiKeyStatusLabel.font = .systemFont(ofSize: 11)
        apiKeyStatusLabel.frame = NSRect(x: 104, y: 40, width: 256, height: 16)
        v.addSubview(apiKeyStatusLabel)
    }

    private func currentLabel() -> String {
        "Current shortcut: \(HotkeyConfig.load().displayName)"
    }

    private func selectCurrentProvider() {
        let current = TranscriptionProvider.load()
        for item in providerPopup.itemArray {
            if item.representedObject as? String == current.rawValue {
                providerPopup.select(item)
                return
            }
        }
    }

    private func apiKeyStatus() -> String {
        OpenAIAPIKeyStore.load() == nil ? "OpenAI modes use each user's own key." : "OpenAI API key saved locally."
    }

    @objc private func providerChanged() {
        guard let rawValue = providerPopup.selectedItem?.representedObject as? String,
              let provider = TranscriptionProvider(rawValue: rawValue)
        else { return }
        provider.save()
        onSettingsChanged?()
    }

    @objc private func saveAPIKey() {
        guard OpenAIAPIKeyStore.save(apiKeyField.stringValue) else {
            apiKeyStatusLabel.stringValue = "Could not save OpenAI API key."
            return
        }

        apiKeyField.stringValue = ""
        apiKeyField.placeholderString = OpenAIAPIKeyStore.load() == nil ? "sk-..." : "Key saved"
        apiKeyStatusLabel.stringValue = apiKeyStatus()
        onSettingsChanged?()
    }

    @objc private func startRecording() {
        stopRecording()
        isRecordingShortcut = true
        recordButton.isEnabled = false
        statusLabel.isHidden = false
        statusLabel.stringValue = "Press any modifier key to record…"

        localRecordingMonitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.captureShortcut(from: event)
            return event
        }

        globalRecordingMonitor = NSEvent.addGlobalMonitorForEvents(matching: .flagsChanged) { [weak self] event in
            self?.captureShortcut(from: event)
        }
    }

    private func captureShortcut(from event: NSEvent) {
        guard isRecordingShortcut,
              let entry = HotkeyConfig.knownKeys[event.keyCode],
              event.modifierFlags.contains(entry.flag)
        else { return }

        isRecordingShortcut = false
        let config = HotkeyConfig(keyCode: event.keyCode, displayName: entry.name)
        config.save()

        DispatchQueue.main.async {
            self.shortcutLabel.stringValue = self.currentLabel()
            self.statusLabel.stringValue = "Shortcut saved: \(entry.name)"
            self.recordButton.isEnabled = true
            self.stopRecording()
            self.onConfigChanged?(config)
        }
    }

    private func stopRecording() {
        if let m = localRecordingMonitor { NSEvent.removeMonitor(m) }
        if let m = globalRecordingMonitor { NSEvent.removeMonitor(m) }
        localRecordingMonitor = nil
        globalRecordingMonitor = nil
        isRecordingShortcut = false
    }

    override func close() {
        stopRecording()
        super.close()
    }
}
