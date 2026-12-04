import SwiftUI
import AVFoundation
import AVKit
import PhotosUI
import CoreTransferable
import UniformTypeIdentifiers

// MARK: - Local copy of each event's welcome video / photo

/// The booth plays the welcome from a copy on the iPad, so it works even when the venue Wi-Fi is bad.
enum WelcomeCache {
    private static var dir: URL {
        let d = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0].appendingPathComponent("welcome", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        return d
    }
    private static var downloading: Set<String> = []

    static func localURL(_ path: String) -> URL {
        dir.appendingPathComponent(path.replacingOccurrences(of: "/", with: "_"))
    }

    /// The local file, if it's already been downloaded.
    static func file(_ path: String) -> URL? {
        guard !path.isEmpty else { return nil }
        let u = localURL(path)
        return FileManager.default.fileExists(atPath: u.path) ? u : nil
    }

    static func publicURL(_ path: String) -> URL? {
        URL(string: "\(Config.supabaseURL.absoluteString)/storage/v1/object/public/vb-media/\(path)")
    }

    /// Downloads the welcome file if it isn't on the iPad yet.
    static func ensure(_ path: String, done: ((URL?) -> Void)? = nil) {
        guard !path.isEmpty else { done?(nil); return }
        if let f = file(path) { done?(f); return }
        guard let url = publicURL(path), !downloading.contains(path) else { done?(nil); return }
        downloading.insert(path)
        URLSession.shared.downloadTask(with: url) { tmp, resp, err in
            let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
            var saved: URL?
            if let tmp = tmp, err == nil, (200..<300).contains(code) {
                let dest = localURL(path)
                try? FileManager.default.removeItem(at: dest)
                if (try? FileManager.default.moveItem(at: tmp, to: dest)) != nil { saved = dest }
            }
            DispatchQueue.main.async {
                downloading.remove(path)
                done?(saved)
            }
        }.resume()
    }

    /// Puts a file Joey just picked straight into the cache, so there's no re-download.
    static func store(_ file: URL, as path: String) {
        let dest = localURL(path)
        try? FileManager.default.removeItem(at: dest)
        try? FileManager.default.copyItem(at: file, to: dest)
    }
}

// MARK: - Booth: plays the welcome before each guest records

struct PlayerLayerView: UIViewRepresentable {
    let player: AVPlayer
    final class V: UIView {
        override class var layerClass: AnyClass { AVPlayerLayer.self }
        var playerLayer: AVPlayerLayer { layer as! AVPlayerLayer }
    }
    func makeUIView(context: Context) -> V {
        let v = V()
        v.playerLayer.player = player
        v.playerLayer.videoGravity = .resizeAspect
        v.backgroundColor = .black
        return v
    }
    func updateUIView(_ v: V, context: Context) { v.playerLayer.player = player }
}

struct WelcomeStepView: View {
    @ObservedObject var model: BoothModel
    @ObservedObject var settings = BoothSettings.shared
    @State var player: AVPlayer?
    @State var image: UIImage?
    @State var canContinue = false
    @State var endObserver: NSObjectProtocol?

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()
            if let p = player {
                PlayerLayerView(player: p).ignoresSafeArea()
            } else if let img = image {
                Image(uiImage: img).resizable().scaledToFit().ignoresSafeArea()
            }
            VStack {
                Text("A message from \(settings.honoreeOrGuest)")
                    .font(Theme.serifBold(40)).foregroundColor(Theme.cream)
                    .padding(.horizontal, 30).padding(.vertical, 14)
                    .background(.black.opacity(0.5)).clipShape(Capsule())
                    .padding(.top, 60)
                Spacer()
                if image != nil {
                    BigButton(title: "Continue") { model.afterWelcome() }
                        .opacity(canContinue ? 1 : 0.35)
                        .disabled(!canContinue)
                        .padding(.bottom, 80)
                }
            }
            CancelButton { stop(); model.cancel() }
        }
        .onAppear(perform: begin)
        .onDisappear(perform: stop)
    }

    private func begin() {
        guard let url = WelcomeCache.file(settings.welcomePath) else { model.afterWelcome(); return }
        if settings.welcomeKind == "photo" {
            image = UIImage(contentsOfFile: url.path)
            if image == nil { model.afterWelcome(); return }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) { canContinue = true }
        } else {
            try? AVAudioSession.sharedInstance().overrideOutputAudioPort(.speaker)
            let item = AVPlayerItem(url: url)
            let p = AVPlayer(playerItem: item)
            endObserver = NotificationCenter.default.addObserver(forName: .AVPlayerItemDidPlayToEndTime, object: item, queue: .main) { _ in
                model.afterWelcome()
            }
            NotificationCenter.default.addObserver(forName: .AVPlayerItemFailedToPlayToEndTime, object: item, queue: .main) { _ in
                model.afterWelcome()
            }
            player = p
            p.play()
        }
    }

    private func stop() {
        player?.pause()
        if let o = endObserver { NotificationCenter.default.removeObserver(o) }
        endObserver = nil
    }
}

// MARK: - Picking / recording the welcome in the event screen

struct PickedMovie: Transferable {
    let url: URL
    static var transferRepresentation: some TransferRepresentation {
        FileRepresentation(contentType: .movie) { movie in
            SentTransferredFile(movie.url)
        } importing: { received in
            let ext = received.file.pathExtension.isEmpty ? "mov" : received.file.pathExtension
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent("picked-\(UUID().uuidString).\(ext)")
            try? FileManager.default.removeItem(at: dest)
            try FileManager.default.copyItem(at: received.file, to: dest)
            return PickedMovie(url: dest)
        }
    }
}

enum MediaPrep {
    /// Converts any video to a 720p .mp4 so it uploads fast and plays everywhere.
    static func mp4(_ src: URL, done: @escaping (URL?) -> Void) {
        let asset = AVURLAsset(url: src)
        let preset = AVAssetExportSession.exportPresets(compatibleWith: asset).contains(AVAssetExportPreset1280x720)
            ? AVAssetExportPreset1280x720 : AVAssetExportPresetMediumQuality
        guard let ex = AVAssetExportSession(asset: asset, presetName: preset) else { done(nil); return }
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("welcome-\(UUID().uuidString).mp4")
        ex.outputURL = out
        ex.outputFileType = .mp4
        ex.shouldOptimizeForNetworkUse = true
        ex.exportAsynchronously {
            DispatchQueue.main.async { done(ex.status == .completed ? out : nil) }
        }
    }

    /// Shrinks a photo to at most 2000px and saves it as a JPEG.
    static func jpeg(_ img: UIImage) -> URL? {
        let maxSide: CGFloat = 2000
        let scale = min(1, maxSide / max(img.size.width, img.size.height))
        let size = CGSize(width: img.size.width * scale, height: img.size.height * scale)
        let fmt = UIGraphicsImageRendererFormat()
        fmt.scale = 1
        let resized = UIGraphicsImageRenderer(size: size, format: fmt).image { _ in img.draw(in: CGRect(origin: .zero, size: size)) }
        guard let data = resized.jpegData(compressionQuality: 0.88) else { return nil }
        let out = FileManager.default.temporaryDirectory.appendingPathComponent("welcome-\(UUID().uuidString).jpg")
        return (try? data.write(to: out)) != nil ? out : nil
    }
}

/// Camera screen for recording a welcome video right in the app.
struct VideoRecorder: UIViewControllerRepresentable {
    let done: (URL?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(done: done) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let p = UIImagePickerController()
        p.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        p.mediaTypes = [UTType.movie.identifier]
        if p.sourceType == .camera {
            p.cameraCaptureMode = .video
            p.cameraDevice = UIImagePickerController.isCameraDeviceAvailable(.front) ? .front : .rear
        }
        p.videoQuality = .typeHigh
        p.videoMaximumDuration = 90
        p.delegate = context.coordinator
        return p
    }

    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let done: (URL?) -> Void
        init(done: @escaping (URL?) -> Void) { self.done = done }
        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            done(info[.mediaURL] as? URL)
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { done(nil) }
    }
}

/// Lets Joey watch the saved welcome video from the event screen.
struct WelcomePreview: View {
    let url: URL
    let isPhoto: Bool
    @Environment(\.dismiss) var dismiss
    var body: some View {
        NavigationStack {
            Group {
                if isPhoto, let img = UIImage(contentsOfFile: url.path) {
                    Image(uiImage: img).resizable().scaledToFit()
                } else {
                    VideoPlayer(player: AVPlayer(url: url))
                }
            }
            .background(Color.black)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
        }
    }
}
