import Observation

@MainActor
@Observable
final class NoteListModel {
    enum Row {
        case note(Note)
        case banner(String)
    }

    private(set) var rows: [Row] = []
    private(set) var state: SyncState = .idle
    private let service: NoteService
    private var request = 0

    init(service: NoteService) {
        self.service = service
    }

    /// True when the last request failed and the retry button should be shown.
    var canRetry: Bool { state == .failed("") }

    func load() async {
        state = .loading
        do {
            rows = try await service.notes().map(Row.note)
            state = .idle
        } catch {
            state = .failed(error.localizedDescription)
        }
    }

    /// Runs on every key press; an answer that arrives after a newer request is dropped.
    func search(_ text: String) async {
        request += 1
        let mine = request
        state = .loading
        do {
            let found = try await service.search(text)
            guard mine == request else { return }
            rows = found.map(Row.note)
            state = .idle
        } catch {
            guard mine == request else { return }
            state = .failed(error.localizedDescription)
        }
    }

    func clear() {
        request += 1
        rows = []
        state = .idle
    }

    /// Shows a message below the first note.
    func show(banner text: String) {
        rows.insert(.banner(text), at: 1)
    }
}
