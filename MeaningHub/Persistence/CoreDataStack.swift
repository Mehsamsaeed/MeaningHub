import CoreData
import Foundation

protocol DictionaryStore {
    func fetchCachedWord(for word: String) async throws -> WordEntry?
    func saveCachedWord(_ entry: WordEntry) async throws
    func fetchBookmarks() async throws -> [WordEntry]
    func setBookmarked(_ isBookmarked: Bool, wordEntry: WordEntry) async throws
    func isBookmarked(word: String) async throws -> Bool
    func addSearchHistory(query: String) async throws
    func fetchSearchHistory(limit: Int) async throws -> [SearchHistoryItem]
    func fetchSuggestions(prefix: String, limit: Int) async throws -> [String]
}

final class CoreDataStack {
    let container: NSPersistentContainer
    let store: DictionaryStore

    init(modelName: String) {
        let model = ManagedModelFactory.makeModel()
        container = NSPersistentContainer(name: modelName, managedObjectModel: model)
        container.loadPersistentStores { _, error in
            if let error {
                fatalError("Unresolved Core Data error: \(error.localizedDescription)")
            }
        }
        container.viewContext.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        container.viewContext.automaticallyMergesChangesFromParent = true
        store = CoreDataDictionaryStore(container: container)
    }
}

actor CoreDataDictionaryStore: DictionaryStore {
    private let container: NSPersistentContainer
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init(container: NSPersistentContainer) {
        self.container = container
    }

    func fetchCachedWord(for word: String) async throws -> WordEntry? {
        try await perform { context in
            let request = CachedWordEntity.fetchRequest()
            request.predicate = NSPredicate(format: "word ==[c] %@", word)
            request.fetchLimit = 1
            guard let entity = try context.fetch(request).first else {
                return nil
            }
            return try self.decoder.decode(WordEntry.self, from: entity.payload)
        }
    }

    func saveCachedWord(_ entry: WordEntry) async throws {
        try await perform { context in
            let request = CachedWordEntity.fetchRequest()
            request.predicate = NSPredicate(format: "word ==[c] %@", entry.word)
            let entity = try context.fetch(request).first ?? CachedWordEntity(context: context)
            entity.word = entry.word.lowercased()
            entity.updatedAt = Date()
            entity.payload = try self.encoder.encode(entry)
            try context.save()
        }
    }

    func fetchBookmarks() async throws -> [WordEntry] {
        try await perform { context in
            let request = BookmarkedWordEntity.fetchRequest()
            request.sortDescriptors = [NSSortDescriptor(keyPath: \BookmarkedWordEntity.createdAt, ascending: false)]
            return try context.fetch(request).compactMap { entity in
                try? self.decoder.decode(WordEntry.self, from: entity.payload)
            }
        }
    }

    func setBookmarked(_ isBookmarked: Bool, wordEntry: WordEntry) async throws {
        try await perform { context in
            let request = BookmarkedWordEntity.fetchRequest()
            request.predicate = NSPredicate(format: "word ==[c] %@", wordEntry.word)
            let existing = try context.fetch(request).first

            if isBookmarked {
                let entity = existing ?? BookmarkedWordEntity(context: context)
                entity.word = wordEntry.word.lowercased()
                entity.createdAt = entity.createdAt ?? Date()
                entity.payload = try self.encoder.encode(wordEntry)
            } else if let existing {
                context.delete(existing)
            }
            try context.save()
        }
    }

    func isBookmarked(word: String) async throws -> Bool {
        try await perform { context in
            let request = BookmarkedWordEntity.fetchRequest()
            request.predicate = NSPredicate(format: "word ==[c] %@", word)
            request.fetchLimit = 1
            return try context.count(for: request) > 0
        }
    }

    func addSearchHistory(query: String) async throws {
        try await perform { context in
            let entity = SearchHistoryEntity(context: context)
            entity.id = UUID()
            entity.query = query.lowercased()
            entity.searchedAt = Date()
            try context.save()
        }
    }

    func fetchSearchHistory(limit: Int = 30) async throws -> [SearchHistoryItem] {
        try await perform { context in
            let request = SearchHistoryEntity.fetchRequest()
            request.fetchLimit = limit
            request.sortDescriptors = [NSSortDescriptor(keyPath: \SearchHistoryEntity.searchedAt, ascending: false)]
            return try context.fetch(request).map {
                SearchHistoryItem(id: $0.id, query: $0.query, searchedAt: $0.searchedAt)
            }
        }
    }

    func fetchSuggestions(prefix: String, limit: Int = 8) async throws -> [String] {
        guard !prefix.isEmpty else { return [] }
        return try await perform { context in
            let request = SearchHistoryEntity.fetchRequest()
            request.predicate = NSPredicate(format: "query BEGINSWITH[cd] %@", prefix.lowercased())
            request.fetchLimit = limit * 3
            request.sortDescriptors = [NSSortDescriptor(keyPath: \SearchHistoryEntity.searchedAt, ascending: false)]

            var unique: [String] = []
            for item in try context.fetch(request) where !unique.contains(item.query) {
                unique.append(item.query)
                if unique.count >= limit {
                    break
                }
            }
            return unique
        }
    }

    private func perform<T>(_ operation: @escaping (NSManagedObjectContext) throws -> T) async throws -> T {
        let context = container.newBackgroundContext()
        context.mergePolicy = NSMergeByPropertyObjectTrumpMergePolicy
        return try await withCheckedThrowingContinuation { continuation in
            context.perform {
                do {
                    let result = try operation(context)
                    continuation.resume(returning: result)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }
    }
}

enum ManagedModelFactory {
    static func makeModel() -> NSManagedObjectModel {
        let model = NSManagedObjectModel()

        let cachedWord = NSEntityDescription()
        cachedWord.name = "CachedWordEntity"
        cachedWord.managedObjectClassName = NSStringFromClass(CachedWordEntity.self)
        cachedWord.properties = [
            makeAttribute(name: "word", type: .stringAttributeType, isOptional: false),
            makeAttribute(name: "updatedAt", type: .dateAttributeType, isOptional: false),
            makeAttribute(name: "payload", type: .binaryDataAttributeType, isOptional: false)
        ]

        let bookmark = NSEntityDescription()
        bookmark.name = "BookmarkedWordEntity"
        bookmark.managedObjectClassName = NSStringFromClass(BookmarkedWordEntity.self)
        bookmark.properties = [
            makeAttribute(name: "word", type: .stringAttributeType, isOptional: false),
            makeAttribute(name: "createdAt", type: .dateAttributeType, isOptional: false),
            makeAttribute(name: "payload", type: .binaryDataAttributeType, isOptional: false)
        ]

        let searchHistory = NSEntityDescription()
        searchHistory.name = "SearchHistoryEntity"
        searchHistory.managedObjectClassName = NSStringFromClass(SearchHistoryEntity.self)
        searchHistory.properties = [
            makeAttribute(name: "id", type: .UUIDAttributeType, isOptional: false),
            makeAttribute(name: "query", type: .stringAttributeType, isOptional: false),
            makeAttribute(name: "searchedAt", type: .dateAttributeType, isOptional: false)
        ]

        model.entities = [cachedWord, bookmark, searchHistory]
        return model
    }

    private static func makeAttribute(name: String, type: NSAttributeType, isOptional: Bool) -> NSAttributeDescription {
        let attribute = NSAttributeDescription()
        attribute.name = name
        attribute.attributeType = type
        attribute.isOptional = isOptional
        return attribute
    }
}

@objc(CachedWordEntity)
final class CachedWordEntity: NSManagedObject {
    @NSManaged var word: String
    @NSManaged var updatedAt: Date
    @NSManaged var payload: Data
}

extension CachedWordEntity {
    @nonobjc class func fetchRequest() -> NSFetchRequest<CachedWordEntity> {
        NSFetchRequest<CachedWordEntity>(entityName: "CachedWordEntity")
    }
}

@objc(BookmarkedWordEntity)
final class BookmarkedWordEntity: NSManagedObject {
    @NSManaged var word: String
    @NSManaged var createdAt: Date
    @NSManaged var payload: Data
}

extension BookmarkedWordEntity {
    @nonobjc class func fetchRequest() -> NSFetchRequest<BookmarkedWordEntity> {
        NSFetchRequest<BookmarkedWordEntity>(entityName: "BookmarkedWordEntity")
    }
}

@objc(SearchHistoryEntity)
final class SearchHistoryEntity: NSManagedObject {
    @NSManaged var id: UUID
    @NSManaged var query: String
    @NSManaged var searchedAt: Date
}

extension SearchHistoryEntity {
    @nonobjc class func fetchRequest() -> NSFetchRequest<SearchHistoryEntity> {
        NSFetchRequest<SearchHistoryEntity>(entityName: "SearchHistoryEntity")
    }
}
