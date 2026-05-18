import SwiftUI

struct AppRootView: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        Group {
            switch coordinator.appRoute {
            case .splash:
                SplashScreen(viewModel: container.makeSplashViewModel())
            case .main:
                MainTabScreen()
            }
        }
        .onOpenURL { coordinator.handleDeepLink($0) }
    }
}

struct SplashScreen: View {
    @StateObject var viewModel: SplashViewModel
    @State private var animate = false

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [.accentColor.opacity(0.9), .purple.opacity(0.8)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 14) {
                Image(systemName: "book.closed.fill")
                    .font(.system(size: 52, weight: .bold))
                    .foregroundStyle(.white)
                    .scaleEffect(animate ? 1 : 0.75)
                Text("MeaningHub")
                    .font(.system(.largeTitle, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                Text("Dictionary, phonetics, and pronunciation")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.85))
            }
            .opacity(animate ? 1 : 0.6)
        }
        .onAppear {
            withAnimation(.spring(duration: 0.8)) {
                animate = true
            }
            viewModel.start()
        }
    }
}

struct MainTabScreen: View {
    @EnvironmentObject private var container: AppContainer
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        NavigationStack(path: $coordinator.path) {
            TabView(selection: $coordinator.selectedTab) {
                SearchScreen(viewModel: container.makeSearchViewModel())
                    .tabItem { Label("Search", systemImage: "magnifyingglass") }
                    .tag(AppCoordinator.Tab.search)

                BookmarksScreen(viewModel: container.makeBookmarksViewModel())
                    .tabItem { Label("Bookmarks", systemImage: "bookmark.fill") }
                    .tag(AppCoordinator.Tab.bookmarks)

                SearchHistoryScreen(viewModel: container.makeSearchHistoryViewModel())
                    .tabItem { Label("History", systemImage: "clock.fill") }
                    .tag(AppCoordinator.Tab.history)

                SettingsScreen(viewModel: container.makeSettingsViewModel())
                    .tabItem { Label("Settings", systemImage: "gearshape.fill") }
                    .tag(AppCoordinator.Tab.settings)
            }
            .navigationDestination(for: AppCoordinator.Route.self) { route in
                switch route {
                case let .wordDetail(word):
                    WordDetailScreen(viewModel: container.makeWordDetailViewModel(word: word))
                }
            }
        }
    }
}

struct SearchScreen: View {
    @StateObject var viewModel: SearchViewModel
    @EnvironmentObject private var coordinator: AppCoordinator

    var body: some View {
        ScrollView {
            VStack(spacing: 16) {
                CardContainer {
                    VStack(alignment: .leading, spacing: 12) {
                        Text("Find Meaning")
                            .font(.title2.weight(.semibold))

                        HStack(spacing: 10) {
                            Image(systemName: "magnifyingglass")
                                .foregroundStyle(.secondary)
                            TextField("Search English word", text: $viewModel.query)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                                .submitLabel(.search)
                                .onSubmit { viewModel.search() }
                                .onChange(of: viewModel.query) { _, newValue in
                                    viewModel.onQueryChanged(newValue)
                                }
                                .accessibilityIdentifier("search_text_field")
                        }
                        .padding(12)
                        .background(Color.secondary.opacity(0.1), in: RoundedRectangle(cornerRadius: 10))

                        Button("Search") {
                            viewModel.search()
                        }
                        .buttonStyle(PrimaryButtonStyle())
                        .accessibilityIdentifier("search_button")
                    }
                }

                if !viewModel.suggestions.isEmpty {
                    CardContainer {
                        Text("Suggestions")
                            .font(.headline)
                        FlowSuggestionsView(suggestions: viewModel.suggestions) { tapped in
                            viewModel.query = tapped
                            viewModel.search()
                        }
                    }
                }

                searchResultContent
            }
            .padding()
        }
        .navigationTitle("Dictionary")
        .refreshable { viewModel.search(forceRefresh: true) }
        .onChange(of: coordinator.deepLinkedWord) { _, word in
            guard let word else { return }
            viewModel.query = word
            viewModel.search()
            coordinator.deepLinkedWord = nil
        }
    }

    @ViewBuilder
    private var searchResultContent: some View {
        switch viewModel.state {
        case .idle:
            EmptyStateView(title: "Search a word to view details.", systemImage: "text.book.closed")
                .frame(height: 220)
        case .loading:
            CardContainer {
                VStack(alignment: .leading, spacing: 10) {
                    RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.2)).frame(height: 24)
                    RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.2)).frame(height: 16)
                    RoundedRectangle(cornerRadius: 8).fill(Color.secondary.opacity(0.2)).frame(height: 16)
                }
                .shimmer(active: true)
            }
        case let .loaded(word):
            WordPreviewCard(model: WordPreviewUIModel(wordEntry: word)) {
                viewModel.openWordDetail(word)
            }
        case let .empty(message):
            EmptyStateView(title: message, systemImage: "text.cursor")
                .frame(height: 220)
        case let .failed(message):
            ErrorStateView(message: message) { viewModel.search() }
                .frame(height: 220)
        }
    }
}

struct WordPreviewCard: View {
    let model: WordPreviewUIModel
    let openDetail: () -> Void

    var body: some View {
        CardContainer {
            VStack(alignment: .leading, spacing: 10) {
                Text(model.word)
                    .font(.title3.weight(.semibold))
                Text(model.phonetic)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Text(model.partOfSpeech)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Text(model.definition)
                    .lineLimit(3)
                Button("Open Details", action: openDetail)
                    .buttonStyle(PrimaryButtonStyle())
            }
        }
    }
}

struct WordDetailScreen: View {
    @StateObject var viewModel: WordDetailViewModel

    var body: some View {
        List {
            Section("Word") {
                VStack(alignment: .leading, spacing: 6) {
                    Text(viewModel.word.word.capitalized)
                        .font(.largeTitle.weight(.bold))
                    if let phonetic = viewModel.word.phonetic {
                        Text(phonetic)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if !viewModel.word.phonetics.isEmpty {
                Section("Pronunciation") {
                    ForEach(viewModel.word.phonetics) { phonetic in
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(phonetic.text ?? "N/A")
                                    .font(.body.weight(.medium))
                                Text(phonetic.audioURL?.absoluteString ?? "No audio URL")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            Button {
                                viewModel.playAudio(from: phonetic)
                            } label: {
                                Image(systemName: "play.circle.fill")
                                    .font(.title3)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
            }

            ForEach(viewModel.word.meanings) { meaning in
                Section(meaning.partOfSpeech) {
                    if !meaning.synonyms.isEmpty {
                        LabelRow(title: "Synonyms", value: meaning.synonyms.joined(separator: ", "))
                    }
                    if !meaning.antonyms.isEmpty {
                        LabelRow(title: "Antonyms", value: meaning.antonyms.joined(separator: ", "))
                    }

                    ForEach(Array(meaning.definitions.enumerated()), id: \.offset) { index, definition in
                        VStack(alignment: .leading, spacing: 8) {
                            Text("\(index + 1). \(definition.definition)")
                            if let example = definition.example {
                                Text("Example: \(example)")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                            if !definition.synonyms.isEmpty {
                                LabelRow(title: "Synonyms", value: definition.synonyms.joined(separator: ", "))
                            }
                            if !definition.antonyms.isEmpty {
                                LabelRow(title: "Antonyms", value: definition.antonyms.joined(separator: ", "))
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            }

            if !viewModel.word.sourceURLs.isEmpty {
                Section("Sources") {
                    ForEach(viewModel.word.sourceURLs, id: \.absoluteString) { url in
                        Link(url.absoluteString, destination: url)
                            .font(.footnote)
                    }
                }
            }
        }
        .navigationTitle("Details")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    viewModel.toggleBookmark()
                } label: {
                    if viewModel.isLoadingBookmark {
                        ProgressView()
                    } else {
                        Image(systemName: viewModel.isBookmarked ? "bookmark.fill" : "bookmark")
                    }
                }
                .accessibilityIdentifier("bookmark_toggle")
            }
        }
        .onAppear { viewModel.loadBookmarkStatus() }
        .refreshable { viewModel.refresh() }
        .overlay(alignment: .bottom) {
            if let toast = viewModel.toastMessage {
                Text(toast)
                    .font(.caption.weight(.medium))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())
                    .padding(.bottom, 12)
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            viewModel.toastMessage = nil
                        }
                    }
            }
        }
    }
}

struct BookmarksScreen: View {
    @StateObject var viewModel: BookmarksViewModel

    var body: some View {
        Group {
            switch viewModel.state {
            case .idle, .loading:
                ProgressView("Loading bookmarks...")
            case let .loaded(entries):
                List(entries) { entry in
                    Button {
                        viewModel.open(entry)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(entry.word.capitalized)
                            Text(entry.phonetic ?? "No phonetic")
                                .foregroundStyle(.secondary)
                                .font(.caption)
                        }
                    }
                }
            case let .empty(message):
                EmptyStateView(title: message, systemImage: "bookmark.slash")
            case let .failed(message):
                ErrorStateView(message: message, retry: viewModel.load)
            }
        }
        .navigationTitle("Bookmarks")
        .onAppear { viewModel.load() }
        .refreshable { viewModel.load() }
    }
}

struct SearchHistoryScreen: View {
    @StateObject var viewModel: SearchHistoryViewModel

    var body: some View {
        Group {
            switch viewModel.state {
            case .idle, .loading:
                ProgressView("Loading history...")
            case let .loaded(items):
                List(items) { item in
                    Button {
                        viewModel.searchFromHistory(item.query)
                    } label: {
                        VStack(alignment: .leading) {
                            Text(item.query.capitalized)
                            Text(item.searchedAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            case let .empty(message):
                EmptyStateView(title: message, systemImage: "clock.arrow.circlepath")
            case let .failed(message):
                ErrorStateView(message: message, retry: viewModel.load)
            }
        }
        .navigationTitle("History")
        .onAppear { viewModel.load() }
        .refreshable { viewModel.load() }
    }
}

struct SettingsScreen: View {
    @StateObject var viewModel: SettingsViewModel

    var body: some View {
        Form {
            Section("Appearance") {
                Picker("Theme", selection: $viewModel.selectedTheme) {
                    ForEach(ThemeManager.ThemeMode.allCases, id: \.self) { mode in
                        Text(mode.rawValue.capitalized).tag(mode)
                    }
                }
                .onChange(of: viewModel.selectedTheme) { _, newValue in
                    viewModel.updateTheme(newValue)
                }
            }

            Section("About") {
                Text("MeaningHub")
                Text("Built with SwiftUI, async/await, and Core Data caching.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
    }
}

struct LabelRow: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.footnote)
        }
    }
}

struct FlowSuggestionsView: View {
    let suggestions: [String]
    let onTap: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(suggestions, id: \.self) { suggestion in
                Button(suggestion.capitalized) {
                    onTap(suggestion)
                }
                .font(.caption)
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(Color.accentColor.opacity(0.12), in: Capsule())
                .buttonStyle(.plain)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
