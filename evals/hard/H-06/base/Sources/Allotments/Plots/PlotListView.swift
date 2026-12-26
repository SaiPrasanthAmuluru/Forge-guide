import SwiftUI

struct PlotListView: View {
    let model: PlotListModel

    var body: some View {
        List(model.plots) { plot in
            LabeledContent(plot.number, value: plot.holder?.name ?? "Free")
        }
        .overlay { if let message = model.message { Text(message) } }
        .task { await model.load() }
    }
}
