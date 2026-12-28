import SwiftUI

/// The shelf belongs to the diary screen and goes away with it.
struct PhotoGrid: View {
    let names: [String]
    let shelf: PhotoShelf

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 100))]) {
                ForEach(names, id: \.self) { PhotoCell(name: $0, shelf: shelf) }
            }
        }
    }
}

struct PhotoCell: View {
    let name: String
    let shelf: PhotoShelf
    @State private var image: CGImage?

    var body: some View {
        Group {
            if let image {
                Image(decorative: image, scale: 2).resizable().scaledToFill()
            } else {
                Color.secondary.opacity(0.2)
            }
        }
        .frame(width: 100, height: 100)
        .clipped()
        .task(id: name) { image = await shelf.image(name, side: 200) }
    }
}
