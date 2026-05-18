import Combine
import Foundation
import SwiftUI

enum LoadableState<Value> {
    case idle
    case loading
    case loaded(Value)
    case empty(String)
    case failed(String)
}

@MainActor
final class SplashViewModel: ObservableObject {
    private unowned let coordinator: AppCoordinator

    init(coordinator: AppCoordinator) {
        self.coordinator = coordinator
    }

    func start() {
        Task {
            try? await Task.sleep(for: .seconds(1.2))
            coordinator.showMain()
        }
    }
}

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var query = ""
    @Published var suggestions: [String] = []
    @Published var state: LoadableState<WordEntry> = .idle

    private let searchWordUseCase: SearchWordUseCase
    private let suggestionUseCase: FetchSearchSuggestionsUseCase
    private unowned let coordinator: AppCoordinator
    private let debouncer = Debouncer()

    init(
        searchWordUseCase: SearchWordUseCase,
        suggestionUseCase: FetchSearchSuggestionsUseCase,
        coordinator: AppCoordinator
    ) {
        self.searchWordUseCase = searchWordUseCase
        self.suggestionUseCase = suggestionUseCase
        self.coordinator = coordinator
    }

    func onQueryChanged(_ newValue: String) {
        query = newValue
        Task {
            await debouncer.schedule(delayNanoseconds: 350_000_000) { [weak self] in
                guard let self else { return }
                await self.loadSuggestions()
            }
        }
    }

    func search(forceRefresh: Bool = false) {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            state = .empty("Type a word to search.")
            return
        }
        state = .loading

        Task {
            do {
                let word = try await searchWordUseCase.execute(word: query, forceRefresh: forceRefresh)
                state = .loaded(word)
            } catch {
                state = .failed(error.localizedDescription)
            }
        }
    }

    func openWordDetail(_ wordEntry: WordEntry) {
        coordinator.openWordDetail(wordEntry)
    }

    private func loadSuggestions() async {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            suggestions = []
            return
        }
        do {
            suggestions = try await suggestionUseCase.execute(prefix: query)
        } catch {
            suggestions = []
        }
    }
}

@MainActor
final class WordDetailViewModel: ObservableObject {
    @Published private(set) var word: WordEntry
    @Published var isBookmarked: Bool = false
    @Published var isLoadingBookmark = false
    @Published var toastMessage: String?

    private let repository: DictionaryRepositoryProtocol
    private let audioService: AudioPlaying

    init(word: WordEntry, repository: DictionaryRepositoryProtocol, audioService: AudioPlaying) {
        self.word = word
        self.repository = repository
        self.audioService = audioService
    }

    func refresh() {
        Task {
            do {
                let latest = try await repository.search(word: word.word, forceRefresh: true)
                word = latest
                isBookmarked = try await repository.isBookmarked(word: word.word)
            } catch {
                toastMessage = error.localizedDescription
            }
        }
    }

    func loadBookmarkStatus() {
        Task {
            do {
                isBookmarked = try await repository.isBookmarked(word: word.word)
            } catch {
                isBookmarked = false
            }
        }
    }

    func toggleBookmark() {
        isLoadingBookmark = true
        Task {
            defer { isLoadingBookmark = false }
            do {
                try await repository.setBookmarked(!isBookmarked, for: word)
                isBookmarked.toggle()
                toastMessage = isBookmarked ? "Saved to bookmarks." : "Removed bookmark."
            } catch {
                toastMessage = "Bookmark action failed."
            }
        }
    }

    func playAudio(from phonetic: PhoneticDetail) {
        guard let audioURL = phonetic.audioURL else {
            toastMessage = "No audio available."
            return
        }
        Task {
            do {
                try await audioService.play(url: audioURL)
            } catch {
                toastMessage = "Unable to play audio."
            }
        }
    }
}

@MainActor
final class BookmarksViewModel: ObservableObject {
    @Published var state: LoadableState<[WordEntry]> = .idle

    private let fetchBookmarksUseCase: FetchBookmarksUseCase
    private unowned let coordinator: AppCoordinator

    init(fetchBookmarksUseCase: FetchBookmarksUseCase, coordinator: AppCoordinator) {
        self.fetchBookmarksUseCase = fetchBookmarksUseCase
        self.coordinator = coordinator
    }

    func load() {
        state = .loading
        Task {
            do {
                let entries = try await fetchBookmarksUseCase.execute()
                state = entries.isEmpty ? .empty("No bookmarks yet.") : .loaded(entries)
            } catch {
                state = .failed(error.localizedDescription)
            }
        }
    }

    func open(_ word: WordEntry) {
        coordinator.openWordDetail(word)
    }
}

@MainActor
final class SearchHistoryViewModel: ObservableObject {
    @Published var state: LoadableState<[SearchHistoryItem]> = .idle

    private let fetchHistoryUseCase: FetchSearchHistoryUseCase
    private let searchWordUseCase: SearchWordUseCase
    private unowned let coordinator: AppCoordinator

    init(
        fetchHistoryUseCase: FetchSearchHistoryUseCase,
        searchWordUseCase: SearchWordUseCase,
        coordinator: AppCoordinator
    ) {
        self.fetchHistoryUseCase = fetchHistoryUseCase
        self.searchWordUseCase = searchWordUseCase
        self.coordinator = coordinator
    }

    func load() {
        state = .loading
        Task {
            do {
                let items = try await fetchHistoryUseCase.execute()
                state = items.isEmpty ? .empty("Search history is empty.") : .loaded(items)
            } catch {
                state = .failed(error.localizedDescription)
            }
        }
    }

    func searchFromHistory(_ query: String) {
        Task {
            do {
                let word = try await searchWordUseCase.execute(word: query)
                coordinator.openWordDetail(word)
            } catch {
                state = .failed(error.localizedDescription)
            }
        }
    }
}

@MainActor
final class SettingsViewModel: ObservableObject {
    @Published var selectedTheme: ThemeManager.ThemeMode

    private let themeManager: ThemeManager

    init(themeManager: ThemeManager) {
        self.themeManager = themeManager
        self.selectedTheme = themeManager.themeMode
    }

    func updateTheme(_ mode: ThemeManager.ThemeMode) {
        selectedTheme = mode
        themeManager.themeMode = mode
    }
}
