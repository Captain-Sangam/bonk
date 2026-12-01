import AppKit
import SwiftUI

public enum BonkBrandAssets {
    public static let foxLogo = loadImage(named: "bonk-fox-logo")
    public static let appIcon = loadImage(named: "bonk-app-icon")
    public static let runner = loadImage(named: "bonk-runner")
    /// The agents-screen runner's frames; empty when the art is missing or malformed.
    static let runnerFrames: [NSImage] = runner?
        .cgImage(forProposedRect: nil, context: nil, hints: nil)
        .flatMap(runFrames(from:))?
        .map { NSImage(cgImage: $0, size: NSSize(width: $0.width, height: $0.height)) } ?? []
    public static let menuBarLogo: NSImage? = {
        guard let image = foxLogo?.copy() as? NSImage else { return nil }
        image.size = NSSize(width: 18, height: 18)
        return image
    }()

    /// Crops the runner sheet (4x2 cells) in row-major order, excluding cell margins.
    public static func runFrames(from image: CGImage) -> [CGImage]? {
        guard image.width == image.height * 2,
              image.width / 4 > 24,
              image.height / 2 > 24
        else { return nil }

        var frames: [CGImage] = []
        for index in 0..<FoxRunPath.frameCount {
            let column = index % 4
            let row = index / 4
            let x0 = (Double(column) * Double(image.width) / 4).rounded()
            let x1 = (Double(column + 1) * Double(image.width) / 4).rounded()
            let y0 = (Double(row) * Double(image.height) / 2).rounded()
            let y1 = (Double(row + 1) * Double(image.height) / 2).rounded()
            let rect = CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0).insetBy(dx: 12, dy: 12)
            guard let frame = image.cropping(to: rect) else { return nil }
            frames.append(frame)
        }
        return frames
    }

    static func loadImage(named name: String) -> NSImage? {
        let packagedBundleURL = Bundle.main.resourceURL?
            .appendingPathComponent("Bonk_BonkCore.bundle", isDirectory: true)
        let resourceURL: URL?
        var isDirectory: ObjCBool = false
        if let packagedBundleURL,
           FileManager.default.fileExists(atPath: packagedBundleURL.path, isDirectory: &isDirectory),
           isDirectory.boolValue {
            // A packaged app may have no SwiftPM build directory. Do not invoke
            // Bundle.module's fatal accessor when an optional PNG is absent.
            resourceURL = Bundle(url: packagedBundleURL)?.url(forResource: name, withExtension: "png")
        } else {
            resourceURL = Bundle.module.url(forResource: name, withExtension: "png")
        }

        guard let resourceURL else { return nil }
        return NSImage(contentsOf: resourceURL)
    }
}

public struct BonkLogoView: View {
    private let size: CGFloat

    public init(size: CGFloat) {
        self.size = size
    }

    public var body: some View {
        Group {
            if let logo = BonkBrandAssets.foxLogo {
                Image(nsImage: logo)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                Image(systemName: "pawprint.fill")
                    .resizable()
                    .scaledToFit()
            }
        }
        .frame(width: size, height: size)
    }
}

public struct BonkAppIconView: View {
    private let size: CGFloat

    public init(size: CGFloat) {
        self.size = size
    }

    public var body: some View {
        Group {
            if let icon = BonkBrandAssets.appIcon {
                Image(nsImage: icon)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                BonkLogoView(size: size)
            }
        }
        .frame(width: size, height: size)
    }
}
