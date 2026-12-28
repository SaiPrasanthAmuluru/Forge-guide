import SwiftUI

struct WaterView: View {
    let plot: Plot
    let meter: WaterMeter

    var body: some View {
        LabeledContent("Water used", value: "\(Int(meter.used(plot: plot.id))) l")
    }
}
