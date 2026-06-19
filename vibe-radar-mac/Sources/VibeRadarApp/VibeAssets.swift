import AppKit
import SwiftUI

enum VibeAssets {
    static func url(named name: String, withExtension fileExtension: String) -> URL? {
        for bundle in candidateBundles {
            if let url = bundle.url(forResource: name, withExtension: fileExtension) {
                return url
            }
        }

        return nil
    }

    static func image(named name: String) -> NSImage? {
        guard let url = url(named: name, withExtension: "png") else { return nil }
        return NSImage(contentsOf: url)
    }

    private static var candidateBundles: [Bundle] {
        var bundles = [Bundle.module]

        if let bundleURL = Bundle.main.resourceURL?.appendingPathComponent("VibeRadarMac_VibeRadarApp.bundle"),
           let bundle = Bundle(url: bundleURL) {
            bundles.append(bundle)
        }

        let rootBundleURL = Bundle.main.bundleURL.appendingPathComponent("VibeRadarMac_VibeRadarApp.bundle")
        if let bundle = Bundle(url: rootBundleURL) {
            bundles.append(bundle)
        }

        return bundles
    }
}

struct VibeAssetImage<Placeholder: View>: View {
    let name: String
    @ViewBuilder var placeholder: () -> Placeholder

    var body: some View {
        if let image = VibeAssets.image(named: name) {
            Image(nsImage: image)
                .resizable()
        } else {
            placeholder()
        }
    }
}
