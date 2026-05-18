import Foundation

struct WordPreviewUIModel: Identifiable, Hashable {
    var id: String { word }
    let word: String
    let phonetic: String
    let partOfSpeech: String
    let definition: String

    init(wordEntry: WordEntry) {
        self.word = wordEntry.word.capitalized
        self.phonetic = wordEntry.phonetic ?? "No phonetic"
        self.partOfSpeech = wordEntry.meanings.first?.partOfSpeech ?? "Unknown"
        self.definition = wordEntry.meanings.first?.definitions.first?.definition ?? "No definition found."
    }
}
