//
//  LanguageCatalog.swift
//  SuperFlowKeyboard
//
//  Copy of the shared language catalog. The keyboard extension is a separate
//  target/folder (synchronized groups don't share single files), so the demo
//  keeps a small duplicate here rather than introducing an App Group.
//

import Foundation

struct SFLanguage: Identifiable, Hashable {
    let id: String           // BCP-47 base, e.g. "gu"
    let speechLocale: String // SFSpeechRecognizer locale, e.g. "gu-IN"
    let displayName: String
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
        .init(id: "ru", speechLocale: "ru-RU", displayName: "Russian",   nativeName: "Русский"),
        .init(id: "el", speechLocale: "el-GR", displayName: "Greek",     nativeName: "Ελληνικά"),
        .init(id: "ja", speechLocale: "ja-JP", displayName: "Japanese",  nativeName: "日本語"),
        .init(id: "ko", speechLocale: "ko-KR", displayName: "Korean",    nativeName: "한국어"),
        .init(id: "he", speechLocale: "he-IL", displayName: "Hebrew",    nativeName: "עברית"),
        .init(id: "th", speechLocale: "th-TH", displayName: "Thai",      nativeName: "ไทย"),
    ]

    static func language(for id: String) -> SFLanguage {
        all.first { $0.id == id } ?? all[0]
    }
}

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
