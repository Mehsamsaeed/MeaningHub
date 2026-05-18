//
//  MeaningHubTests.swift
//  MeaningHubTests
//
//  Created by Mehsam Saeed on 18/05/2026.
//

import XCTest
@testable import MeaningHub

final class MeaningHubTests: XCTestCase {
    func testRepositoryReturnsCachedWordWhenOffline() async throws {
        let cached = WordEntry(
            word: "hello",
            phonetic: "/həˈləʊ/",
            phonetics: [],
            meanings: [
                MeaningSection(
                    partOfSpeech: "Interjection",
                    definitions: [DefinitionItem(definition: "Used as a greeting.", example: nil, synonyms: [], antonyms: [])],
                    synonyms: [],
                    antonyms: []
                )
            ],
            sourceURLs: []
        )
        let remote = MockRemoteDataSource(result: .failure(APIError.transportError("No network")))
        let local = MockLocalDataSource(cached: cached)
        let repository = DictionaryRepository(remote: remote, local: local, logger: AppLogger.shared)

        let response = try await repository.search(word: "hello", forceRefresh: true)

        XCTAssertEqual(response.word, "hello")
        XCTAssertEqual(response.meanings.first?.definitions.first?.definition, "Used as a greeting.")
    }

    func testRepositoryCachesSuccessfulRemoteFetch() async throws {
        let remoteWord = WordEntry(
            word: "world",
            phonetic: "/wəːld/",
            phonetics: [],
            meanings: [
                MeaningSection(
                    partOfSpeech: "Noun",
                    definitions: [DefinitionItem(definition: "The earth and all life on it.", example: nil, synonyms: [], antonyms: [])],
                    synonyms: [],
                    antonyms: []
                )
            ],
            sourceURLs: []
        )
        let remote = MockRemoteDataSource(result: .success(remoteWord))
        let local = MockLocalDataSource(cached: nil)
        let repository = DictionaryRepository(remote: remote, local: local, logger: AppLogger.shared)

        _ = try await repository.search(word: "world", forceRefresh: true)

        let savedEntries = await local.fetchSavedEntries()
        XCTAssertEqual(savedEntries.first?.word, "world")
    }
}

private struct MockRemoteDataSource: DictionaryRemoteDataSourceProtocol {
    let result: Result<WordEntry, Error>

    func searchWord(_ word: String) async throws -> WordEntry {
        try result.get()
    }
}

private actor MockLocalStoreState {
    var cachedWord: WordEntry?
    var savedEntries: [WordEntry] = []

    init(cachedWord: WordEntry?) {
        self.cachedWord = cachedWord
    }

    func fetchCachedWord() -> WordEntry? {
        cachedWord
    }

    func appendSavedEntry(_ entry: WordEntry) {
        savedEntries.append(entry)
    }

    func fetchSavedEntries() -> [WordEntry] {
        savedEntries
    }
}

private final class MockLocalDataSource: DictionaryLocalDataSourceProtocol {
    private let state: MockLocalStoreState

    init(cached: WordEntry?) {
        state = MockLocalStoreState(cachedWord: cached)
    }

    func fetchSavedEntries() async -> [WordEntry] {
        await state.fetchSavedEntries()
    }

    func fetchCachedWord(for word: String) async throws -> WordEntry? {
        await state.fetchCachedWord()
    }

    func saveCachedWord(_ entry: WordEntry) async throws {
        await state.appendSavedEntry(entry)
    }

    func fetchBookmarks() async throws -> [WordEntry] { [] }
    func isBookmarked(word: String) async throws -> Bool { false }
    func setBookmarked(_ isBookmarked: Bool, for entry: WordEntry) async throws {}
    func addSearchHistory(query: String) async throws {}
    func fetchSearchHistory() async throws -> [SearchHistoryItem] { [] }
    func fetchSuggestions(prefix: String) async throws -> [String] { [] }
}
