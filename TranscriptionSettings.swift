import Foundation

enum TranscriptionProvider: String, CaseIterable {
    case appleOnDevice
    case openAIMini
    case openAI

    static let userDefaultsKey = "transcriptionProvider"

    var displayName: String {
        switch self {
        case .appleOnDevice:
            return "Apple On-Device"
        case .openAIMini:
            return "OpenAI Mini"
        case .openAI:
            return "OpenAI"
        }
    }

    var openAIModel: String? {
        switch self {
        case .appleOnDevice:
            return nil
        case .openAIMini:
            return "gpt-4o-mini-transcribe"
        case .openAI:
            return "gpt-4o-transcribe"
        }
    }

    static func load() -> TranscriptionProvider {
        guard let rawValue = UserDefaults.standard.string(forKey: userDefaultsKey),
              let provider = TranscriptionProvider(rawValue: rawValue)
        else { return .appleOnDevice }
        return provider
    }

    func save() {
        UserDefaults.standard.set(rawValue, forKey: Self.userDefaultsKey)
    }
}

enum OpenAIAPIKeyStore {
    private static let userDefaultsKey = "openaiApiKey"

    static func load() -> String? {
        guard let key = UserDefaults.standard.string(forKey: userDefaultsKey),
              !key.isEmpty
        else { return nil }
        return key
    }

    static func save(_ key: String) -> Bool {
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            delete()
            return true
        }

        UserDefaults.standard.set(trimmed, forKey: userDefaultsKey)
        return true
    }

    static func delete() {
        UserDefaults.standard.removeObject(forKey: userDefaultsKey)
    }
}
