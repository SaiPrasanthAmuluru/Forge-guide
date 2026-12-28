import SwiftUI

struct HarvestView: View {
    let model: HarvestModel
    @State private var crop = ""
    @State private var grams: Int?

    var body: some View {
        Form {
            TextField("Crop", text: $crop)
            TextField("Grams", value: $grams, format: .number)
            Button("Add") {
                guard let grams, grams > 0 else { return }
                let name = crop.trimmingCharacters(in: .whitespaces)
                Task {
                    if await model.add(crop: name, grams: grams) {
                        crop = ""
                        self.grams = nil
                    }
                }
            }
            .disabled(crop.trimmingCharacters(in: .whitespaces).isEmpty || (grams ?? 0) <= 0 || model.saving)
            if let message = model.message { Text(message) }
            ForEach(model.totals) { total in
                LabeledContent(total.crop, value: Measurement(value: Double(total.grams), unit: UnitMass.grams).formatted())
            }
        }
        .task { await model.load() }
    }
}
