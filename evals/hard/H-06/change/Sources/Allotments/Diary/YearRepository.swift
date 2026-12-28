struct YearRepository: Sendable {
    let store: Store

    func summary(of year: Int) -> YearSummary {
        let diary = (try? store.rowsNow("diary", as: DiaryEntry.self)) ?? []
        return YearSummary(diary, year: year)
    }
}
