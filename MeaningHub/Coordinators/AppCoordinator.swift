import Combine
import Foundation
import SwiftUI

@MainActor
final class AppCoordinator: ObservableObject {
    enum AppRoute {
        case splash
        case main
    }

    enum Tab: Hashable {
        case search
        case bookmarks
        case history
        case settings
    }

    enum Route: Hashable {
        case wordDetail(WordEntry)
    }

    @Published var appRoute: AppRoute = .splash
    @Published var selectedTab: Tab = .search
    @Published var path = NavigationPath()
    @Published var deepLinkedWord: String?

    func showMain() {
        withAnimation(.easeInOut(duration: 0.3)) {
            appRoute = .main
        }
    }

    func openWordDetail(_ wordEntry: WordEntry) {
        path.append(Route.wordDetail(wordEntry))
    }

    func handleDeepLink(_ url: URL) {
        guard url.scheme == "meaninghub", url.host == "word" else { return }
        let word = url.lastPathComponent
        guard !word.isEmpty else { return }
        selectedTab = .search
        deepLinkedWord = word
    }
}
