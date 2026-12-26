import Observation

@MainActor
@Observable
final class NoteListModel {
    enum Row { case note(Note) }

    private(set) var rows: [Row] = []
    private(set) var state: SyncState = .idle
    private let service: NoteService

    init(service: NoteService) {
        self.service = service
    }

    func load() async {
        state = .loading
        do {
            rows = try await service.notes().map(Row.note)
            state = .idle
        } catch {
            state = .failed(error.localizedDescription)
        }
    }
}
