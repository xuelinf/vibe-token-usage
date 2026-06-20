import AppKit
import SwiftUI

enum VibeAssets {
    static func url(named name: String, withExtension fileExtension: String) -> URL? {
        let fileName = "\(name).\(fileExtension)"

        for directory in candidateDirectories {
            let url = directory.appendingPathComponent(fileName)
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }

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
        var bundles = [Bundle.main]

        for directory in candidateDirectories {
            guard let bundle = Bundle(url: directory) else { continue }
            bundles.append(bundle)
        }

        return bundles
    }

    private static var candidateDirectories: [URL] {
        var directories: [URL] = []

        if let resourceURL = Bundle.main.resourceURL {
            directories.append(resourceURL)
            directories.append(resourceURL.appendingPathComponent("VibeRadarMac_VibeRadarApp.bundle"))
        }

        directories.append(Bundle.main.bundleURL.appendingPathComponent("Contents/Resources"))
        directories.append(Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/VibeRadarMac_VibeRadarApp.bundle"))

        let currentDirectory = URL(fileURLWithPath: FileManager.default.currentDirectoryPath)
        directories.append(currentDirectory.appendingPathComponent("Sources/VibeRadarApp/Resources"))

        return directories.map { $0.standardizedFileURL }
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
