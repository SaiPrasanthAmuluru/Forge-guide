import SwiftUI

struct ToolListView: View {
    let model: ToolListModel
    let member: Member

    var body: some View {
        List {
            if let message = model.message { Text(message) }
            ForEach(model.tools) { tool in
                ToolRow(tool: tool, loan: model.loan(of: tool), member: member, model: model)
                    .disabled(model.busy.contains(tool.id))
            }
        }
        .refreshable { await model.load() }
        .task { await model.load() }
    }
}

struct ToolRow: View {
    let tool: Tool
    let loan: ToolLoan?
    let member: Member
    let model: ToolListModel

    var body: some View {
        HStack {
            VStack(alignment: .leading) {
                Text(tool.name)
                Text(place).font(.caption)
            }
            Spacer()
            if let loan {
                if loan.member.id == member.id {
                    Button("Bring back") { Task { await model.bringBack(loan) } }
                }
            } else {
                Button("Take") { Task { await model.take(tool) } }
            }
        }
        .buttonStyle(.borderless)
    }

    private var place: String {
        guard let loan else { return "Shelf \(tool.shelf)" }
        let cents = ToolFee.cents(for: loan, on: .now)
        let fee = cents == 0 ? "" : ", fee " + (Decimal(cents) / 100).formatted(.currency(code: "EUR"))
        return "With \(loan.member.name)\(fee)"
    }
}
