import Foundation
import SwiftUI
import Combine

@MainActor
final class AppContainer: ObservableObject {
    let objectWillChange = ObservableObjectPublisher()

    let environment: AppEnvironment
    let networkManager: NetworkManaging
    let dictionaryRepository: DictionaryRepositoryProtocol
    let audioService: AudioPlaying

    let coordinator: AppCoordinator
    let themeManager: ThemeManager

    private init(
        environment: AppEnvironment,
        networkManager: NetworkManaging,
        dictionaryRepository: DictionaryRepositoryProtocol,
        audioService: AudioPlaying,
        coordinator: AppCoordinator,
        themeManager: ThemeManager
    ) {
        self.environment = environment
        self.networkManager = networkManager
        self.dictionaryRepository = dictionaryRepository
        self.audioService = audioService
        self.coordinator = coordinator
        self.themeManager = themeManager
    }

    static func bootstrap() -> AppContainer {
        let environment = AppEnvironment.current
        let networkManager = URLSessionNetworkManager(configuration: .default, logger: AppLogger.shared)
        let coreDataStack = CoreDataStack(modelName: AppConstants.Persistence.modelName)
        let localDataSource = DictionaryLocalDataSource(store: coreDataStack.store)
        let remoteDataSource = DictionaryRemoteDataSource(networkManager: networkManager)
        let repository = DictionaryRepository(remote: remoteDataSource, local: localDataSource, logger: AppLogger.shared)
        let audioService = AVAudioPlayerService(logger: AppLogger.shared)
        let coordinator = AppCoordinator()
        let themeManager = ThemeManager()

        return AppContainer(
            environment: environment,
            networkManager: networkManager,
            dictionaryRepository: repository,
            audioService: audioService,
            coordinator: coordinator,
            themeManager: themeManager
        )
    }

    func makeSplashViewModel() -> SplashViewModel {
        SplashViewModel(coordinator: coordinator)
    }

    func makeSearchViewModel() -> SearchViewModel {
        SearchViewModel(
            searchWordUseCase: SearchWordUseCase(repository: dictionaryRepository),
            suggestionUseCase: FetchSearchSuggestionsUseCase(repository: dictionaryRepository),
            coordinator: coordinator
        )
    }

    func makeWordDetailViewModel(word: WordEntry) -> WordDetailViewModel {
        WordDetailViewModel(
            word: word,
            repository: dictionaryRepository,
            audioService: audioService
        )
    }

    func makeBookmarksViewModel() -> BookmarksViewModel {
        BookmarksViewModel(
            fetchBookmarksUseCase: FetchBookmarksUseCase(repository: dictionaryRepository),
            coordinator: coordinator
        )
    }

    func makeSearchHistoryViewModel() -> SearchHistoryViewModel {
        SearchHistoryViewModel(
            fetchHistoryUseCase: FetchSearchHistoryUseCase(repository: dictionaryRepository),
            searchWordUseCase: SearchWordUseCase(repository: dictionaryRepository),
            coordinator: coordinator
        )
    }

    func makeSettingsViewModel() -> SettingsViewModel {
        SettingsViewModel(themeManager: themeManager)
    }
}
