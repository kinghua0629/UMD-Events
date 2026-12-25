import ImageIO
import SwiftUI

/// A publisher's photo. Takes no space when it can't be loaded, and tries again after the next refresh.
struct StoryImage: View {
    enum Style {
        /// Small square at the end of a row.
        case thumbnail
        /// Wide picture above the first story of a list.
        case lead
        /// Top of a story, in the photo's own shape.
        case full

        var maxPixel: Int { self == .thumbnail ? 300 : 1300 }
    }

    @Environment(AppEnvironment.self) private var environment
    private let url: URL
    private let style: Style
    @State private var image: UIImage?
    @State private var failed = false

    init(url: URL, style: Style) {
        self.url = url
        self.style = style
        _image = State(initialValue: ImageLoader.cached(url, maxPixel: style.maxPixel))
    }

    private struct Attempt: Equatable {
        let url: URL
        let refresh: Date?
    }

    var body: some View {
        content
            // The feeds rarely describe their photos, and the title already says what the story is.
            .accessibilityHidden(true)
            .allowsHitTesting(false)
            .task(id: Attempt(url: url, refresh: environment.lastRefresh)) {
                let loaded = await ImageLoader.image(url, maxPixel: style.maxPixel)
                guard !Task.isCancelled else { return }
                if let loaded { image = loaded }
                failed = loaded == nil && image == nil
            }
    }

    @ViewBuilder private var content: some View {
        if failed {
            Color.clear.frame(width: 0, height: 0)
        } else if style == .thumbnail {
            photo.frame(width: 88, height: 88).clipShape(.rect(cornerRadius: 10)).padding(.leading, 12)
        } else {
            photo.aspectRatio(ratio, contentMode: .fit).clipShape(.rect(cornerRadius: 14))
        }
    }

    private var photo: some View {
        // Top alignment keeps faces when a portrait has to be cropped.
        Color(.secondarySystemFill).overlay(alignment: .top) {
            if let image {
                Image(uiImage: image).resizable().scaledToFill()
            }
        }
    }

    private var ratio: CGFloat {
        guard style == .full, let size = image?.size, size.height > 0 else { return 16 / 9 }
        // A taller portrait would push the title off the screen.
        return max(size.width / size.height, 1)
    }
}

/// Downloads photos and shrinks them while decoding: publishers send up to 1920×1080 for an 88-point square.
enum ImageLoader {
    private static let byteLimit = 12_000_000

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.default
        configuration.urlCache = URLCache(memoryCapacity: 0, diskCapacity: 150_000_000,
                                          directory: .cachesDirectory.appending(path: "StoryImages"))
        // A published photo keeps its address, so a stored copy never needs checking again.
        configuration.requestCachePolicy = .returnCacheDataElseLoad
        configuration.timeoutIntervalForRequest = 20
        // Photos are optional: skip them in Low Data Mode.
        configuration.allowsConstrainedNetworkAccess = false
        return URLSession(configuration: configuration)
    }()

    private static let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.totalCostLimit = 60_000_000
        return cache
    }()

    private static func key(_ url: URL, _ maxPixel: Int) -> NSString { "\(maxPixel)|\(url.absoluteString)" as NSString }

    static func cached(_ url: URL, maxPixel: Int) -> UIImage? { memory.object(forKey: key(url, maxPixel)) }

    static func image(_ url: URL, maxPixel: Int) async -> UIImage? {
        if let image = cached(url, maxPixel: maxPixel) { return image }
        guard let (data, response) = try? await session.data(from: url),
              (response as? HTTPURLResponse)?.statusCode == 200, data.count <= byteLimit, !Task.isCancelled,
              let small = downsample(data, maxPixel: maxPixel) else { return nil }
        let image = UIImage(cgImage: small)
        memory.setObject(image, forKey: key(url, maxPixel), cost: small.bytesPerRow * small.height)
        return image
    }

    /// Decodes straight to the smaller size, without holding the full bitmap.
    static func downsample(_ data: Data, maxPixel: Int) -> CGImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary)
        else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel,
        ] as CFDictionary)
    }
}
