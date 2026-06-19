import AVKit
import SwiftUI

struct LoopingVideoView: NSViewRepresentable {
    let name: String
    let fileExtension: String

    func makeCoordinator() -> Coordinator {
        Coordinator()
    }

    func makeNSView(context: Context) -> AVPlayerView {
        let view = AVPlayerView()
        view.controlsStyle = .none
        view.videoGravity = .resizeAspectFill
        view.player = context.coordinator.player
        context.coordinator.configure(name: name, fileExtension: fileExtension)
        view.player = context.coordinator.player
        context.coordinator.play()
        return view
    }

    func updateNSView(_ view: AVPlayerView, context: Context) {
        context.coordinator.configure(name: name, fileExtension: fileExtension)
        view.player = context.coordinator.player
        context.coordinator.play()
    }

    final class Coordinator {
        var player: AVQueuePlayer?
        private var looper: AVPlayerLooper?
        private var currentURL: URL?

        func configure(name: String, fileExtension: String) {
            guard let url = VibeAssets.url(named: name, withExtension: fileExtension),
                  url != currentURL
            else {
                return
            }

            let item = AVPlayerItem(url: url)
            let queue = AVQueuePlayer()
            queue.isMuted = true
            queue.actionAtItemEnd = .none

            looper = AVPlayerLooper(player: queue, templateItem: item)
            player = queue
            currentURL = url
        }

        func play() {
            player?.play()
        }
    }
}
