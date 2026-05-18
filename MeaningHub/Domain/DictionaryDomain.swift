import Foundation

struct WordEntry: Codable, Hashable, Identifiable {
    var id: String { word.lowercased() }
    let word: String
    let phonetic: String?
    let phonetics: [PhoneticDetail]
    let meanings: [MeaningSection]
    let sourceURLs: [URL]
}

struct PhoneticDetail: Codable, Hashable, Identifiable {
    var id: String { "\(text ?? "unknown")-\(audioURL?.absoluteString ?? "na")" }
    let text: String?
    let audioURL: URL?
}

struct MeaningSection: Codable, Hashable, Identifiable {
    var id: String { "\(partOfSpeech)-\(definitions.count)" }
    let partOfSpeech: String
    let definitions: [DefinitionItem]
    let synonyms: [String]
    let antonyms: [String]
}

struct DefinitionItem: Codable, Hashable, Identifiable {
    var id: String { "\(definition)-\(example ?? "na")" }
    let definition: String
    let example: String?
    let synonyms: [String]
    let antonyms: [String]
}

struct SearchHistoryItem: Codable, Hashable, Identifiable {
    let id: UUID
    let query: String
    let searchedAt: Date
}

protocol DictionaryRepositoryProtocol {
    func search(word: String, forceRefresh: Bool) async throws -> WordEntry
    func fetchBookmarks() async throws -> [WordEntry]
    func isBookmarked(word: String) async throws -> Bool
    func setBookmarked(_ isBookmarked: Bool, for wordEntry: WordEntry) async throws
    func fetchSearchHistory() async throws -> [SearchHistoryItem]
    func fetchSuggestions(prefix: String) async throws -> [String]
}

struct SearchWordUseCase {
    let repository: DictionaryRepositoryProtocol

    func execute(word: String, forceRefresh: Bool = false) async throws -> WordEntry {
        try await repository.search(word: word, forceRefresh: forceRefresh)
    }
}

struct FetchBookmarksUseCase {
    let repository: DictionaryRepositoryProtocol

    func execute() async throws -> [WordEntry] {
        try await repository.fetchBookmarks()
    }
}

struct FetchSearchHistoryUseCase {
    let repository: DictionaryRepositoryProtocol

    func execute() async throws -> [SearchHistoryItem] {
        try await repository.fetchSearchHistory()
    }
}

struct FetchSearchSuggestionsUseCase {
    let repository: DictionaryRepositoryProtocol

    func execute(prefix: String) async throws -> [String] {
        try await repository.fetchSuggestions(prefix: prefix)
    }
}
