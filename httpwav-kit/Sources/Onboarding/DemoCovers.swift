import CoreGraphics
import Foundation
import ImageIO

enum DemoCovers {
    static let images: [CGImage] = {
        guard let url = Bundle.module.url(forResource: "DemoCovers", withExtension: "jpg"),
              let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let sheet = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return [] }
        let side = sheet.width / columns
        return DemoAlbum.all.indices.compactMap { index in
            sheet.cropping(to: CGRect(x: index % columns * side, y: index / columns * side, width: side, height: side))
        }
    }()

    private static let columns = 7
}
