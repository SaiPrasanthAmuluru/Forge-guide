import Foundation

struct WaterBill: Sendable {
    let meter: WaterMeter
    let centsPerLitre: Double

    func cents(plot: Int) -> Int {
        Int((meter.used(plot: plot) * centsPerLitre).rounded())
    }
}
