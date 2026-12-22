//
//  LanguageCatalog.swift
//  SuperFlowVoiceTyping
//
//  Shared list of languages the demo supports. Availability for speech
//  recognition and translation is checked at runtime, so this list can be
//  generous — unsupported entries are filtered out in the UI.
//

import Foundation

struct SFLanguage: Identifiable, Hashable {
    /// BCP-47 base code, used for the Translation framework (e.g. "gu").
    let id: String
    /// SFSpeechRecognizer locale identifier (e.g. "gu-IN").
    let speechLocale: String
    /// English display name.
    let displayName: String
    /// Name in the language's own script.
    let nativeName: String
}

enum LanguageCatalog {
    static let all: [SFLanguage] = [
        .init(id: "en", speechLocale: "en-US", displayName: "English",   nativeName: "English"),
        .init(id: "gu", speechLocale: "gu-IN", displayName: "Gujarati",  nativeName: "ગુજરાતી"),
        .init(id: "hi", speechLocale: "hi-IN", displayName: "Hindi",     nativeName: "हिन्दी"),
        .init(id: "mr", speechLocale: "mr-IN", displayName: "Marathi",   nativeName: "मराठी"),
        .init(id: "bn", speechLocale: "bn-IN", displayName: "Bengali",   nativeName: "বাংলা"),
        .init(id: "ta", speechLocale: "ta-IN", displayName: "Tamil",     nativeName: "தமிழ்"),
        .init(id: "te", speechLocale: "te-IN", displayName: "Telugu",    nativeName: "తెలుగు"),
        .init(id: "kn", speechLocale: "kn-IN", displayName: "Kannada",   nativeName: "ಕನ್ನಡ"),
        .init(id: "ml", speechLocale: "ml-IN", displayName: "Malayalam", nativeName: "മലയാളം"),
        .init(id: "pa", speechLocale: "pa-IN", displayName: "Punjabi",   nativeName: "ਪੰਜਾਬੀ"),
        .init(id: "es", speechLocale: "es-ES", displayName: "Spanish",   nativeName: "Español"),
        .init(id: "fr", speechLocale: "fr-FR", displayName: "French",    nativeName: "Français"),
        .init(id: "de", speechLocale: "de-DE", displayName: "German",    nativeName: "Deutsch"),
        .init(id: "ar", speechLocale: "ar-SA", displayName: "Arabic",    nativeName: "العربية"),
        .init(id: "zh", speechLocale: "zh-CN", displayName: "Chinese",   nativeName: "中文"),
    ]

    static func language(for id: String) -> SFLanguage {
        all.first { $0.id == id } ?? all[0]
    }
}

/// Lightweight preference store. Container app and keyboard each keep their
/// own copy (no App Group needed for the demo); the keyboard's own pickers
/// are the source of truth while typing.
enum AppConfig {
    static let kInputLang  = "superflow.inputLanguageID"
    static let kOutputLang = "superflow.outputLanguageID"

    static var inputLanguageID: String {
        get { UserDefaults.standard.string(forKey: kInputLang) ?? "hi" }
        set { UserDefaults.standard.set(newValue, forKey: kInputLang) }
    }
    static var outputLanguageID: String {
        get { UserDefaults.standard.string(forKey: kOutputLang) ?? "gu" }
        set { UserDefaults.standard.set(newValue, forKey: kOutputLang) }
    }
}
