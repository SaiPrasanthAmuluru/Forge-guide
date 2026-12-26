import SwiftUI

struct WaterView: View {
    let plot: Plot
    let meter: WaterMeter

    var body: some View {
        LabeledContent("Water used", value: meter.used(plot: plot.id).formatted(.number.precision(.fractionLength(1))) + " m³")
    }
}
