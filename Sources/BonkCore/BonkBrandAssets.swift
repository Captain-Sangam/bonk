import AppKit
import SwiftUI

public enum BonkBrandAssets {
    public static let foxLogo = loadImage(named: "bonk-fox-logo")
    public static let appIcon = loadImage(named: "bonk-app-icon")
    /// The agents-screen whale, as two layers: the body, and the near flipper that paddles on its own.
    public static let whaleBody = loadImage(named: "bonk-whale-body")
    public static let whaleFin = loadImage(named: "bonk-whale-fin")
    public static let menuBarLogo: NSImage? = {
        guard let image = foxLogo?.copy() as? NSImage else { return nil }
        image.size = NSSize(width: 18, height: 18)
        return image
    }()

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
