import Foundation

struct DictionaryEntryDTO: Decodable {
    let word: String
    let phonetic: String?
    let phonetics: [PhoneticDTO]
    let meanings: [MeaningDTO]
    let sourceUrls: [String]?
}

struct PhoneticDTO: Decodable {
    let text: String?
    let audio: String?
}

struct MeaningDTO: Decodable {
    let partOfSpeech: String
    let definitions: [DefinitionDTO]
    let synonyms: [String]?
    let antonyms: [String]?
}

struct DefinitionDTO: Decodable {
    let definition: String
    let example: String?
    let synonyms: [String]?
    let antonyms: [String]?
}

enum DictionaryMapper {
    static func map(dto: DictionaryEntryDTO) -> WordEntry {
        WordEntry(
            word: dto.word,
            phonetic: dto.phonetic,
            phonetics: dto.phonetics.map {
                PhoneticDetail(
                    text: $0.text,
                    audioURL: URL(string: $0.audio ?? "")
                )
            },
            meanings: dto.meanings.map {
                MeaningSection(
                    partOfSpeech: $0.partOfSpeech.capitalized,
                    definitions: $0.definitions.map {
                        DefinitionItem(
                            definition: $0.definition,
                            example: $0.example,
                            synonyms: $0.synonyms ?? [],
                            antonyms: $0.antonyms ?? []
                        )
                    },
                    synonyms: $0.synonyms ?? [],
                    antonyms: $0.antonyms ?? []
                )
            },
            sourceURLs: (dto.sourceUrls ?? []).compactMap(URL.init(string:))
        )
    }
}

protocol DictionaryRemoteDataSourceProtocol {
    func searchWord(_ word: String) async throws -> WordEntry
}

struct DictionaryRemoteDataSource: DictionaryRemoteDataSourceProtocol {
    let networkManager: NetworkManaging

    func searchWord(_ word: String) async throws -> WordEntry {
        let endpoint = APIEndpoint.dictionary(word: word)
        let entries: [DictionaryEntryDTO] = try await networkManager.request(endpoint)
        guard let first = entries.first else {
            throw APIError.emptyData
        }
        return DictionaryMapper.map(dto: first)
    }
}

protocol DictionaryLocalDataSourceProtocol {
    func fetchCachedWord(for word: String) async throws -> WordEntry?
    func saveCachedWord(_ entry: WordEntry) async throws
    func fetchBookmarks() async throws -> [WordEntry]
    func isBookmarked(word: String) async throws -> Bool
    func setBookmarked(_ isBookmarked: Bool, for entry: WordEntry) async throws
    func addSearchHistory(query: String) async throws
    func fetchSearchHistory() async throws -> [SearchHistoryItem]
    func fetchSuggestions(prefix: String) async throws -> [String]
}

struct DictionaryLocalDataSource: DictionaryLocalDataSourceProtocol {
    let store: DictionaryStore

    func fetchCachedWord(for word: String) async throws -> WordEntry? {
        try await store.fetchCachedWord(for: word)
    }

    func saveCachedWord(_ entry: WordEntry) async throws {
        try await store.saveCachedWord(entry)
    }

    func fetchBookmarks() async throws -> [WordEntry] {
        try await store.fetchBookmarks()
    }

    func isBookmarked(word: String) async throws -> Bool {
        try await store.isBookmarked(word: word)
    }

    func setBookmarked(_ isBookmarked: Bool, for entry: WordEntry) async throws {
        try await store.setBookmarked(isBookmarked, wordEntry: entry)
    }

    func addSearchHistory(query: String) async throws {
        try await store.addSearchHistory(query: query)
    }

    func fetchSearchHistory() async throws -> [SearchHistoryItem] {
        try await store.fetchSearchHistory(limit: 30)
    }

    func fetchSuggestions(prefix: String) async throws -> [String] {
        try await store.fetchSuggestions(prefix: prefix, limit: 8)
    }
}

struct DictionaryRepository: DictionaryRepositoryProtocol {
    let remote: DictionaryRemoteDataSourceProtocol
    let local: DictionaryLocalDataSourceProtocol
    let logger: Logging

    func search(word: String, forceRefresh: Bool = false) async throws -> WordEntry {
        let normalizedWord = word.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !normalizedWord.isEmpty else { throw APIError.emptyData }

        if !forceRefresh, let cached = try await local.fetchCachedWord(for: normalizedWord) {
            try? await local.addSearchHistory(query: normalizedWord)
            return cached
        }

        do {
            let remoteWord = try await remote.searchWord(normalizedWord)
            try await local.saveCachedWord(remoteWord)
            try? await local.addSearchHistory(query: normalizedWord)
            return remoteWord
        } catch {
            logger.error("Remote fetch failed for \(normalizedWord): \(error.localizedDescription)")
            if let cached = try await local.fetchCachedWord(for: normalizedWord) {
                return cached
            }
            throw error
        }
    }

    func fetchBookmarks() async throws -> [WordEntry] {
        try await local.fetchBookmarks()
    }

    func isBookmarked(word: String) async throws -> Bool {
        try await local.isBookmarked(word: word)
    }

    func setBookmarked(_ isBookmarked: Bool, for wordEntry: WordEntry) async throws {
        try await local.setBookmarked(isBookmarked, for: wordEntry)
        if isBookmarked {
            try? await local.saveCachedWord(wordEntry)
        }
    }

    func fetchSearchHistory() async throws -> [SearchHistoryItem] {
        try await local.fetchSearchHistory()
    }

    func fetchSuggestions(prefix: String) async throws -> [String] {
        try await local.fetchSuggestions(prefix: prefix.lowercased())
    }
}
