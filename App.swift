import SwiftUI
import WebKit
import AVFoundation
import MetalKit
import CoreImage
import Photos

@main
struct FiddaApp: App {
    var body: some Scene {
        WindowGroup { CameraScreen().preferredColorScheme(.dark) }
    }
}

let gold = Color(red: 0.91, green: 0.81, blue: 0.60)

// MARK: - Film simulations

struct Film {
    let name: String
    var wb: [Float] = [1, 1, 1]
    var sat: Float = 1
    var con: Float = 1
    var tint: [Float] = [0, 0, 0]
    var htint: [Float] = [0, 0, 0]
    var hs: [Float] = [1, 1, 1]
    var mono = false
    var red = false
    var halation: Float = 0.15
    var group = "فيلم"
    var fade: Float = 0
    var vignette: Float = 0
    var leak: Float = 0
    var soft: Float = 0
    var shift: Float = 0
    var lines = false
    var stamp = false
    var border = false
}

let groups = ["فيلم", "ديجيتال قديم", "8mm و VHS", "فوري", "سينما"]

let films: [Film] = [
    Film(name: "Provia", sat: 1.08, con: 1.05),
    Film(name: "Velvia", sat: 1.38, con: 1.22, tint: [0.008, -0.006, 0.012], hs: [1.08, 1.1, 1.12]),
    Film(name: "Astia", sat: 1.1, con: 0.9, htint: [0.012, 0, -0.004], hs: [0.94, 1.04, 1.06]),
    Film(name: "Classic Chrome", sat: 0.74, con: 1.12, tint: [-0.01, 0.008, 0.012], htint: [0.008, 0.003, -0.014], hs: [0.88, 0.9, 0.82]),
    Film(name: "Classic Neg", sat: 0.92, con: 1.2, tint: [-0.018, 0.016, 0.018], htint: [0.026, 0, -0.014], hs: [1.08, 0.78, 0.95]),
    Film(name: "Eterna", sat: 0.72, con: 0.8, tint: [-0.006, 0.006, 0.016]),
    Film(name: "Acros", con: 1.12, mono: true),
    Film(name: "Amman 640T", wb: [1.22, 1, 0.74], sat: 1.05, tint: [0, 0.01, 0.025], halation: 0.55),
    Film(name: "Petra Blue", wb: [0.9, 1, 1.2], sat: 1.15, tint: [-0.015, 0.005, 0.06], halation: 0.9),
    Film(name: "Wadi Red", sat: 1.1, tint: [0.02, 0, -0.01], red: true, halation: 0.45),
    Film(name: "Golden 200", wb: [1.12, 1, 0.86], sat: 1.15, con: 1.05, htint: [0.02, 0.008, -0.02], vignette: 0.5),
    Film(name: "Portrait 400", sat: 0.95, con: 0.88, htint: [0.015, 0.004, -0.008], hs: [0.92, 1, 1], fade: 0.03),
    Film(name: "Street 400", con: 1.3, mono: true, vignette: 0.8),

    Film(name: "CCD 2003", sat: 1.18, con: 1.15, tint: [-0.01, 0, 0.02], halation: 0.6, group: "ديجيتال قديم", soft: 0.6, shift: 0.5, stamp: true),
    Film(name: "D Classic", wb: [1.05, 1, 0.95], sat: 1.05, con: 1.1, group: "ديجيتال قديم", vignette: 0.6, soft: 0.4, stamp: true),
    Film(name: "Cyber Shot", wb: [0.93, 1, 1.1], sat: 1.25, con: 1.12, halation: 0.8, group: "ديجيتال قديم", soft: 0.8),
    Film(name: "Pocket Flash", sat: 1.1, con: 1.3, halation: 0.3, group: "ديجيتال قديم", vignette: 1.4, stamp: true),

    Film(name: "Super 8", wb: [1.15, 1, 0.82], sat: 1.1, con: 1.1, halation: 0.6, group: "8mm و VHS", fade: 0.07, vignette: 1.6, leak: 0.7, soft: 1.2),
    Film(name: "8mm Mono", con: 1.2, mono: true, group: "8mm و VHS", fade: 0.06, vignette: 1.6, soft: 1),
    Film(name: "VHS 90s", sat: 1.3, con: 0.95, group: "8mm و VHS", fade: 0.08, soft: 1.6, shift: 2.2, lines: true, stamp: true),
    Film(name: "DV Cam", wb: [0.95, 1, 1.07], sat: 0.95, group: "8mm و VHS", soft: 0.8, shift: 1, lines: true, stamp: true),

    Film(name: "Instant", wb: [1.06, 1, 0.94], sat: 0.95, con: 0.92, tint: [0, 0.01, 0.03], group: "فوري", fade: 0.08, vignette: 0.5, soft: 0.5, border: true),
    Film(name: "Instant Cool", wb: [0.92, 1, 1.08], sat: 0.85, con: 0.95, group: "فوري", fade: 0.1, border: true),
    Film(name: "Toy Cam", sat: 1.35, con: 1.2, tint: [0.02, 0.01, -0.01], group: "فوري", vignette: 2, leak: 1, soft: 0.6),

    Film(name: "Teal Orange", sat: 1.1, con: 1.12, tint: [-0.03, 0.012, 0.045], htint: [0.04, 0.004, -0.035], halation: 0.4, group: "سينما"),
    Film(name: "Noir", con: 1.45, mono: true, halation: 0.5, group: "سينما", vignette: 1.2),
    Film(name: "Bleach", sat: 0.45, con: 1.4, halation: 0.3, group: "سينما"),
    Film(name: "Neon Night", wb: [1.1, 0.96, 1.08], sat: 1.3, con: 1.1, tint: [0.005, -0.01, 0.05], halation: 1.1, group: "سينما")
]

/// Builds a 3D lookup table for one film (characteristic curve + colour)
func makeCube(_ film: Film, size: Int = 32) -> Data {
    func linear(_ c: Float) -> Float { c <= 0.04045 ? c / 12.92 : powf((c + 0.055) / 1.055, 2.4) }
    func curve(_ h: Float) -> Float {
        let x: Float = log2f(max(h, 0.00001) / 0.18)
        let z: Float = 0.15 + (1 - film.con) * 0.16
        return 1 / (1 + expf(-1.1 * film.con * (x - z)))
    }
    var cube = [Float]()
    cube.reserveCapacity(size * size * size * 4)
    let top = Float(size - 1)
    for bi in 0..<size {
        for gi in 0..<size {
            for ri in 0..<size {
                let r0 = linear(Float(ri) / top) * film.wb[0]
                let g0 = linear(Float(gi) / top) * film.wb[1]
                let b0 = linear(Float(bi) / top) * film.wb[2]
                var r: Float = 0.94 * r0 + 0.05 * g0 + 0.01 * b0
                var g: Float = 0.03 * r0 + 0.94 * g0 + 0.03 * b0
                var b: Float = 0.01 * r0 + 0.05 * g0 + 0.94 * b0
                if film.red {
                    let nr: Float = 0.95 * r + 0.35 * g
                    let ng: Float = 0.55 * g + 0.04 * r
                    let nb: Float = 0.14 * b + 0.03 * g
                    r = nr; g = ng; b = nb
                }
                var out: [Float]
                if film.mono {
                    let y: Float = curve(0.28 * r + 0.45 * g + 0.27 * b)
                    out = [y, y, y]
                } else {
                    out = [curve(r), curve(g), curve(b)]
                    let y: Float = 0.3 * out[0] + 0.59 * out[1] + 0.11 * out[2]
                    let d: [Float] = [out[0] - y, out[1] - y, out[2] - y]
                    var w: [Float] = [max(d[0], 0), max(d[1], 0), max(d[2], 0)]
                    let total: Float = max(w[0] + w[1] + w[2], 0.0001)
                    w = [w[0] / total, w[1] / total, w[2] / total]
                    let hue: Float = w[0] * film.hs[0] + w[1] * film.hs[1] + w[2] * film.hs[2]
                    for i in 0..<3 { out[i] = y + d[i] * film.sat * hue }
                }
                for i in 0..<3 {
                    let c = min(max(out[i], 0), 1)
                    let shadow: Float = film.tint[i] * (1 - c) * (1 - c)
                    let high: Float = film.htint[i] * c * c * (1.5 - c)
                    let toned: Float = min(max(c + shadow + high, 0), 1)
                    cube.append(film.fade + (1 - film.fade) * toned)
                }
                cube.append(1)
            }
        }
    }
    return cube.withUnsafeBufferPointer { Data(buffer: $0) }
}

struct Look {
    var cube: Data = makeCube(films[0])
    var halation: Float = films[0].halation
    var grain: Float = 0.5
    var film: Film = films[0]
}

func develop(_ input: CIImage, _ look: Look) -> CIImage {
    let extent = input.extent
    var image = input

    if look.halation > 0.01 {
        let k = CGFloat(look.halation)
        let bright = input.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 1.2 * k, y: 1.2 * k, z: 1.2 * k, w: 0),
            "inputGVector": CIVector(x: 0.07 * k, y: 0.07 * k, z: 0.07 * k, w: 0),
            "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputBiasVector": CIVector(x: -2.8 * k, y: -0.17 * k, z: 0, w: 0)
        ]).applyingFilter("CIColorClamp")
        let glow = bright.clampedToExtent()
            .applyingGaussianBlur(sigma: Double(extent.width) * 0.008)
            .cropped(to: extent)
        image = glow.applyingFilter("CIScreenBlendMode", parameters: ["inputBackgroundImage": image])
    }

    if let space = CGColorSpace(name: CGColorSpace.sRGB) {
        image = image.applyingFilter("CIColorCubeWithColorSpace", parameters: [
            "inputCubeDimension": 32,
            "inputCubeData": look.cube,
            "inputColorSpace": space
        ])
    }

    if look.grain > 0.01, let noise = CIFilter(name: "CIRandomGenerator")?.outputImage {
        let scale = max(extent.width / 1400, 1)
        let amp = CGFloat(look.grain) * 0.35
        let bias = 0.5 - amp / 2
        let moved = noise
            .transformed(by: CGAffineTransform(translationX: CGFloat.random(in: -500...0), y: CGFloat.random(in: -500...0)))
            .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let grain = moved.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: amp, y: 0, z: 0, w: 0),
            "inputGVector": CIVector(x: amp, y: 0, z: 0, w: 0),
            "inputBVector": CIVector(x: amp, y: 0, z: 0, w: 0),
            "inputAVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputBiasVector": CIVector(x: bias, y: bias, z: bias, w: 1)
        ]).cropped(to: extent)
        image = grain.applyingFilter("CISoftLightBlendMode", parameters: ["inputBackgroundImage": image])
    }
    return image.cropped(to: extent)
}

func finish(_ input: CIImage, _ film: Film) -> CIImage {
    let extent = input.extent
    let unit: CGFloat = extent.width / 1000
    var image = input

    if film.soft > 0 {
        image = image.clampedToExtent()
            .applyingGaussianBlur(sigma: Double(unit * CGFloat(film.soft)))
            .cropped(to: extent)
    }
    if film.shift > 0 {
        let zero = CIVector(x: 0, y: 0, z: 0, w: 0)
        let red = image.applyingFilter("CIColorMatrix", parameters: ["inputGVector": zero, "inputBVector": zero])
            .clampedToExtent()
            .transformed(by: CGAffineTransform(translationX: unit * CGFloat(film.shift) * 3, y: 0))
            .cropped(to: extent)
        let rest = image.applyingFilter("CIColorMatrix", parameters: ["inputRVector": zero])
        image = red.applyingFilter("CIAdditionCompositing", parameters: ["inputBackgroundImage": rest]).cropped(to: extent)
    }
    if film.leak > 0, let gradient = CIFilter(name: "CIRadialGradient", parameters: [
        "inputCenter": CIVector(x: extent.minX, y: extent.minY + extent.height * 0.7),
        "inputRadius0": 0,
        "inputRadius1": extent.width * 0.75,
        "inputColor0": CIColor(red: CGFloat(film.leak) * 0.6, green: CGFloat(film.leak) * 0.18, blue: 0),
        "inputColor1": CIColor(red: 0, green: 0, blue: 0)
    ])?.outputImage {
        image = gradient.cropped(to: extent)
            .applyingFilter("CIScreenBlendMode", parameters: ["inputBackgroundImage": image])
    }
    if film.lines, let stripes = CIFilter(name: "CIStripesGenerator", parameters: [
        "inputColor0": CIColor(red: 1, green: 1, blue: 1),
        "inputColor1": CIColor(red: 0.7, green: 0.7, blue: 0.7),
        "inputWidth": max(unit * 3, 1),
        "inputSharpness": 0.6
    ])?.outputImage {
        image = stripes.transformed(by: CGAffineTransform(rotationAngle: CGFloat.pi / 2))
            .cropped(to: extent)
            .applyingFilter("CIMultiplyBlendMode", parameters: ["inputBackgroundImage": image])
    }
    if film.vignette > 0 {
        image = image.applyingFilter("CIVignette", parameters: ["inputIntensity": film.vignette, "inputRadius": 2])
    }
    if film.stamp {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "''yy MM dd"
        let text = NSAttributedString(string: formatter.string(from: Date()), attributes: [
            .font: UIFont.monospacedSystemFont(ofSize: max(unit * 36, 8), weight: .bold),
            .foregroundColor: UIColor(red: 1, green: 0.55, blue: 0.1, alpha: 1)
        ])
        if let label = CIFilter(name: "CIAttributedTextImageGenerator", parameters: ["inputText": text, "inputScaleFactor": 1])?.outputImage {
            let dx = extent.maxX - label.extent.width - unit * 50
            let dy = extent.minY + unit * 50
            image = label.transformed(by: CGAffineTransform(translationX: dx, y: dy)).composited(over: image)
        }
    }
    if film.border {
        let paper = CIImage(color: CIColor(red: 0.95, green: 0.93, blue: 0.89)).cropped(to: extent)
        let move = CGAffineTransform(translationX: extent.width * 0.06, y: extent.height * 0.14)
        image = image.transformed(by: move.scaledBy(x: 0.88, y: 0.8)).composited(over: paper)
    }
    return image.cropped(to: extent)
}

/// PRO: draws every silver-halide crystal for every pixel and layer
func simulateCrystals(_ pixels: inout [UInt8], width: Int, height: Int, crystals: Int, cell: Int, mono: Bool) {
    let seed = UInt64.random(in: 1...UInt64.max / 2)
    let bands = 48
    pixels.withUnsafeMutableBufferPointer { raw in
        guard let px = raw.baseAddress else { return }
        DispatchQueue.concurrentPerform(iterations: bands) { band in
            let first = band * height / bands
            let last = (band + 1) * height / bands
            for y in first..<last {
                var x = 0
                while x < width {
                    let cx = UInt64(x / cell)
                    let cy = UInt64(y / cell)
                    var state: UInt64 = seed &+ cx &* 0x9E3779B97F4A7C15 &+ cy &* 0xC2B2AE3D27D4EB4F
                    state = (state ^ (state >> 31)) | 1
                    let base = (y * width + x) * 4
                    var delta = 0
                    for layer in 0..<3 {
                        if !mono || layer == 0 {
                            let value = Int(px[base + layer])
                            let threshold = UInt64(value * 257)
                            var developed = 0
                            var bits: UInt64 = 0
                            for n in 0..<crystals {
                                if n % 4 == 0 {
                                    state ^= state << 13
                                    state ^= state >> 7
                                    state ^= state << 17
                                    bits = state
                                }
                                if (bits & 0xFFFF) < threshold { developed += 1 }
                                bits >>= 16
                            }
                            delta = developed * 255 / crystals - value
                        }
                        for dx in 0..<cell where x + dx < width {
                            let at = base + dx * 4 + layer
                            px[at] = UInt8(min(max(Int(px[at]) + delta, 0), 255))
                        }
                    }
                    x += cell
                }
            }
        }
    }
}

// MARK: - Camera

enum Control: String, CaseIterable, Identifiable {
    case iso = "ISO", shutter = "شتر", focus = "فوكس", wb = "أبيض", ev = "EV", grain = "حبيبات", halation = "هالة"
    var id: String { rawValue }
}

let shutterSpeeds: [Double] = [4000, 2000, 1000, 500, 250, 125, 100, 60, 50, 30, 15, 8, 4]

final class Camera: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureAudioDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate {
    let session = AVCaptureSession()
    private let photoOutput = AVCapturePhotoOutput()
    private let videoOutput = AVCaptureVideoDataOutput()
    private let queue = DispatchQueue(label: "fidda.session")
    private let frames = DispatchQueue(label: "fidda.frames")
    private let lock = NSLock()
    private let photoContext = CIContext()
    private var device: AVCaptureDevice?
    private var latestFrame: CIImage?
    private var currentLook = Look()
    private let audioOutput = AVCaptureAudioDataOutput()
    private let videoContext = CIContext()
    // recording state, touched only on the frames queue
    private var writer: AVAssetWriter?
    private var videoWriter: AVAssetWriterInput?
    private var audioWriter: AVAssetWriterInput?
    private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var wantsRecording = false
    private var writing = false

    @Published var videoMode = false
    @Published var recording = false
    @Published var pro = false
    @Published var busy = false

    @Published var filmIndex = 0 { didSet { changeFilm() } }
    @Published var lens = 1
    @Published var message = ""
    @Published var flash = false
    @Published var manualExposure = false
    @Published var manualFocus = false
    @Published var manualWB = false
    @Published var iso: Float = 100
    @Published var shutterIndex: Float = 7
    @Published var focus: Float = 0.5
    @Published var kelvin: Float = 5200
    @Published var ev: Float = 0
    @Published var grain: Float = 0.5
    @Published var halation: Float = 1
    @Published var isoRange: ClosedRange<Float> = 50...3200

    var latest: (CIImage?, Look) {
        lock.lock(); defer { lock.unlock() }
        return (latestFrame, currentLook)
    }

    func start() {
        AVCaptureDevice.requestAccess(for: .video) { granted in
            guard granted else {
                DispatchQueue.main.async { self.message = "فعّل صلاحية الكاميرا من الإعدادات" }
                return
            }
            self.queue.async {
                self.configure(lens: 1, video: false)
                self.session.startRunning()
            }
        }
    }

    private func configure(lens: Int, video: Bool) {
        let type: AVCaptureDevice.DeviceType
        switch lens {
        case 0: type = .builtInUltraWideCamera
        case 2: type = .builtInTelephotoCamera
        default: type = .builtInWideAngleCamera
        }
        guard let next = AVCaptureDevice.default(type, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: next) else { return }
        session.beginConfiguration()
        session.inputs.forEach { session.removeInput($0) }
        session.sessionPreset = .high
        if session.canAddInput(input) { session.addInput(input) }
        if video {
            if let mic = AVCaptureDevice.default(for: .audio),
               let sound = try? AVCaptureDeviceInput(device: mic),
               session.canAddInput(sound) { session.addInput(sound) }
            session.sessionPreset = session.canSetSessionPreset(.hd4K3840x2160) ? .hd4K3840x2160 : .hd1920x1080
        } else {
            session.sessionPreset = .photo
        }
        if session.outputs.isEmpty {
            videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            videoOutput.alwaysDiscardsLateVideoFrames = true
            videoOutput.setSampleBufferDelegate(self, queue: frames)
            if session.canAddOutput(videoOutput) { session.addOutput(videoOutput) }
            if session.canAddOutput(photoOutput) { session.addOutput(photoOutput) }
            audioOutput.setSampleBufferDelegate(self, queue: frames)
            if session.canAddOutput(audioOutput) { session.addOutput(audioOutput) }
        }
        videoOutput.connection(with: .video)?.videoOrientation = .portrait
        photoOutput.connection(with: .video)?.videoOrientation = .portrait
        session.commitConfiguration()
        device = next
        let range = next.activeFormat.minISO...next.activeFormat.maxISO
        DispatchQueue.main.async {
            self.isoRange = range
            self.iso = min(max(self.iso, range.lowerBound), range.upperBound)
            self.auto()
        }
    }

    func select(lens value: Int) {
        guard !recording else { return }
        lens = value
        let video = videoMode
        queue.async { self.configure(lens: value, video: video) }
    }

    func setMode(video: Bool) {
        guard !recording, video != videoMode else { return }
        videoMode = video
        let current = lens
        if video {
            AVCaptureDevice.requestAccess(for: .audio) { _ in
                self.queue.async { self.configure(lens: current, video: true) }
            }
        } else {
            queue.async { self.configure(lens: current, video: false) }
        }
    }

    func toggleRecording() {
        if recording {
            stopRecording()
        } else {
            recording = true
            frames.async { self.wantsRecording = true }
        }
    }

    func stopRecording() {
        guard recording else { return }
        recording = false
        frames.async {
            self.wantsRecording = false
            guard let writer = self.writer else { return }
            let started = self.writing
            self.writer = nil
            self.writing = false
            guard started, writer.status == .writing else {
                writer.cancelWriting()
                return
            }
            self.videoWriter?.markAsFinished()
            self.audioWriter?.markAsFinished()
            writer.finishWriting {
                if writer.status == .completed {
                    self.save(video: writer.outputURL)
                } else {
                    self.show("ما زبط حفظ الفيديو")
                }
            }
        }
    }

    private func makeWriter(width: Int, height: Int) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("fidda-\(Int(Date().timeIntervalSince1970)).mov")
        guard let next = try? AVAssetWriter(outputURL: url, fileType: .mov) else { return }
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.hevc,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height
        ])
        video.expectsMediaDataInRealTime = true
        let buffers = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height
        ])
        if next.canAdd(video) { next.add(video) }
        let settings = audioOutput.recommendedAudioSettingsForAssetWriter(writingTo: .mov)
        let audio = AVAssetWriterInput(mediaType: .audio, outputSettings: settings)
        audio.expectsMediaDataInRealTime = true
        if next.canAdd(audio) { next.add(audio) }
        writer = next
        videoWriter = video
        audioWriter = audio
        adaptor = buffers
        writing = false
    }

    private func save(video url: URL) {
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                self.show("فعّل صلاحية الصور من الإعدادات")
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetCreationRequest.forAsset().addResource(with: .video, fileURL: url, options: nil)
            }, completionHandler: { done, _ in
                self.show(done ? "انحفظ الفيديو ✓" : "ما انحفظ")
            })
        }
    }

    private func withDevice(_ body: @escaping (AVCaptureDevice) -> Void) {
        queue.async {
            guard let d = self.device, (try? d.lockForConfiguration()) != nil else { return }
            body(d)
            d.unlockForConfiguration()
        }
    }

    func applyExposure() {
        manualExposure = true
        let wanted = iso
        let speed = shutterSpeeds[Int(shutterIndex.rounded())]
        withDevice { d in
            guard d.isExposureModeSupported(.custom) else { return }
            let f = d.activeFormat
            var time = CMTime(seconds: 1 / speed, preferredTimescale: 1_000_000)
            time = CMTimeMaximum(f.minExposureDuration, CMTimeMinimum(time, f.maxExposureDuration))
            let value = min(max(wanted, f.minISO), f.maxISO)
            d.setExposureModeCustom(duration: time, iso: value, completionHandler: nil)
        }
    }

    func applyFocus() {
        manualFocus = true
        let value = focus
        withDevice { d in
            guard d.isLockingFocusWithCustomLensPositionSupported else { return }
            d.setFocusModeLocked(lensPosition: value, completionHandler: nil)
        }
    }

    func applyWB() {
        manualWB = true
        let value = kelvin
        withDevice { d in
            guard d.isLockingWhiteBalanceWithCustomDeviceGainsSupported else { return }
            let wanted = AVCaptureDevice.WhiteBalanceTemperatureAndTintValues(temperature: value, tint: 0)
            var gains = d.deviceWhiteBalanceGains(for: wanted)
            let top = d.maxWhiteBalanceGain
            gains.redGain = min(max(gains.redGain, 1), top)
            gains.greenGain = min(max(gains.greenGain, 1), top)
            gains.blueGain = min(max(gains.blueGain, 1), top)
            d.setWhiteBalanceModeLocked(with: gains, completionHandler: nil)
        }
    }

    func applyEV() {
        let value = ev
        withDevice { d in
            let bias = min(max(value, d.minExposureTargetBias), d.maxExposureTargetBias)
            d.setExposureTargetBias(bias, completionHandler: nil)
        }
    }

    func auto() {
        manualExposure = false
        manualFocus = false
        manualWB = false
        ev = 0
        withDevice { d in
            if d.isExposureModeSupported(.continuousAutoExposure) { d.exposureMode = .continuousAutoExposure }
            if d.isFocusModeSupported(.continuousAutoFocus) { d.focusMode = .continuousAutoFocus }
            if d.isWhiteBalanceModeSupported(.continuousAutoWhiteBalance) { d.whiteBalanceMode = .continuousAutoWhiteBalance }
            d.setExposureTargetBias(0, completionHandler: nil)
        }
    }

    /// point is normalised in the portrait preview
    func tap(_ point: CGPoint) {
        manualFocus = false
        let target = CGPoint(x: point.y, y: 1 - point.x)
        let keepExposure = manualExposure
        withDevice { d in
            if d.isFocusPointOfInterestSupported {
                d.focusPointOfInterest = target
                d.focusMode = .autoFocus
            }
            if !keepExposure && d.isExposurePointOfInterestSupported {
                d.exposurePointOfInterest = target
                d.exposureMode = .continuousAutoExposure
            }
        }
    }

    private func changeFilm() {
        let film = films[filmIndex]
        let amount = halation
        frames.async {
            let cube = makeCube(film)
            self.lock.lock()
            self.currentLook.cube = cube
            self.currentLook.halation = film.halation * amount
            self.currentLook.film = film
            self.lock.unlock()
        }
    }

    func updateEffects() {
        let film = films[filmIndex]
        lock.lock()
        currentLook.grain = grain
        currentLook.halation = film.halation * halation
        lock.unlock()
    }

    func capture() {
        guard !busy else { return }
        busy = true
        let wantsFlash = flash
        queue.async {
            guard self.session.isRunning else { return }
            let settings = AVCapturePhotoSettings()
            if wantsFlash && self.photoOutput.supportedFlashModes.contains(.on) { settings.flashMode = .on }
            self.photoOutput.capturePhoto(with: settings, delegate: self)
        }
        message = "جاري التحميض…"
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        if output === audioOutput {
            if writing, let audio = audioWriter, audio.isReadyForMoreMediaData {
                audio.append(sampleBuffer)
            }
            return
        }
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let image = CIImage(cvPixelBuffer: buffer)
        lock.lock(); latestFrame = image; let look = currentLook; lock.unlock()
        if wantsRecording { record(image, look, CMSampleBufferGetPresentationTimeStamp(sampleBuffer)) }
    }

    private func record(_ image: CIImage, _ look: Look, _ time: CMTime) {
        if writer == nil { makeWriter(width: Int(image.extent.width), height: Int(image.extent.height)) }
        guard let writer = writer, let video = videoWriter, let adaptor = adaptor else { return }
        if !writing {
            guard writer.startWriting() else {
                wantsRecording = false
                self.writer = nil
                show("ما قدرت أبدأ التسجيل")
                DispatchQueue.main.async { self.recording = false }
                return
            }
            writer.startSession(atSourceTime: time)
            writing = true
        }
        guard video.isReadyForMoreMediaData, let pool = adaptor.pixelBufferPool else { return }
        var target: CVPixelBuffer?
        CVPixelBufferPoolCreatePixelBuffer(nil, pool, &target)
        guard let out = target else { return }
        let result = finish(develop(image, look), look.film)
        videoContext.render(result, to: out, bounds: result.extent, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        adaptor.append(out, withPresentationTime: time)
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation(),
              let original = CIImage(data: data, options: [.applyOrientationProperty: true]),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            done("ما زبطت اللقطة")
            return
        }
        let base = latest.1
        DispatchQueue.main.async {
            let usePro = self.pro
            let amount = self.grain
            if usePro { self.message = "PRO: عم أحاكي كل بيكسل…" }
            DispatchQueue.global(qos: .userInitiated).async {
                var look = base
                if usePro { look.grain = 0 }
                var result = develop(original, look)
                if usePro {
                    let width = Int(result.extent.width)
                    let height = Int(result.extent.height)
                    var pixels = [UInt8](repeating: 0, count: width * height * 4)
                    self.photoContext.render(result, toBitmap: &pixels, rowBytes: width * 4,
                                             bounds: result.extent, format: .RGBA8, colorSpace: space)
                    let crystals = max(24, Int(160 - 128 * amount))
                    simulateCrystals(&pixels, width: width, height: height, crystals: crystals,
                                     cell: max(1, width / 2000), mono: look.film.mono)
                    result = CIImage(bitmapData: Data(pixels), bytesPerRow: width * 4,
                                     size: CGSize(width: width, height: height), format: .RGBA8, colorSpace: space)
                }
                self.store(finish(result, look.film), space)
            }
        }
    }

    private func store(_ result: CIImage, _ space: CGColorSpace) {
        guard let jpeg = photoContext.jpegRepresentation(of: result, colorSpace: space, options: [:]) else {
            done("ما زبط التحميض")
            return
        }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                self.done("فعّل صلاحية الصور من الإعدادات")
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: jpeg, options: nil)
            }, completionHandler: { saved, _ in
                self.done(saved ? "انحفظت بالصور ✓" : "ما انحفظت")
            })
        }
    }

    private func done(_ text: String) {
        DispatchQueue.main.async { self.busy = false }
        show(text)
    }

    private func show(_ text: String) {
        DispatchQueue.main.async {
            self.message = text
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { self.message = "" }
        }
    }
}

// MARK: - Live preview (Metal)

struct Preview: UIViewRepresentable {
    let camera: Camera

    func makeCoordinator() -> Renderer { Renderer(camera: camera) }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: context.coordinator.device)
        view.framebufferOnly = false
        view.preferredFramesPerSecond = 30
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {}
}

final class Renderer: NSObject, MTKViewDelegate {
    let camera: Camera
    let device = MTLCreateSystemDefaultDevice()
    private lazy var commands: MTLCommandQueue? = device?.makeCommandQueue()
    private lazy var context: CIContext? = device.map { CIContext(mtlDevice: $0) }

    init(camera: Camera) { self.camera = camera }

    func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

    func draw(in view: MTKView) {
        let (frame, look) = camera.latest
        guard let frame = frame, let context = context,
              let buffer = commands?.makeCommandBuffer(),
              let drawable = view.currentDrawable else { return }
        let size = view.drawableSize
        let scale = max(size.width / frame.extent.width, size.height / frame.extent.height)
        let small = frame.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let image = finish(develop(small, look), look.film)
        let destination = CIRenderDestination(width: Int(size.width), height: Int(size.height),
                                              pixelFormat: view.colorPixelFormat, commandBuffer: buffer,
                                              mtlTextureProvider: { drawable.texture })
        destination.isFlipped = true
        destination.colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
        _ = try? context.startTask(toRender: image, to: destination)
        buffer.present(drawable)
        buffer.commit()
    }
}

// MARK: - Screen

struct CameraScreen: View {
    @StateObject private var camera = Camera()
    @State private var control: Control = .ev
    @State private var showLab = false
    @State private var showShelf = false
    @Environment(\.scenePhase) private var phase

    var body: some View {
        VStack(spacing: 8) {
            topBar
            preview
            modeBar
            filmStrip
            controlTabs
            slider.frame(height: 34).padding(.horizontal)
            bottomBar
        }
        .background(Color(red: 0.09, green: 0.075, blue: 0.06).ignoresSafeArea())
        .onAppear { camera.start() }
        .sheet(isPresented: $showLab) { LabWebView().ignoresSafeArea(edges: .bottom) }
        .sheet(isPresented: $showShelf) { Shelf(camera: camera) }
        .onChange(of: phase) { value in
            UIApplication.shared.isIdleTimerDisabled = value == .active
            if value != .active { camera.stopRecording() }
        }
    }

    private var topBar: some View {
        HStack {
            Button { camera.flash.toggle() } label: {
                Image(systemName: camera.flash ? "bolt.fill" : "bolt.slash")
            }
            Spacer()
            Text(camera.message.isEmpty ? films[camera.filmIndex].name : camera.message)
                .font(.headline)
            Spacer()
            Button("AUTO") { camera.auto() }.font(.caption.bold())
        }
        .foregroundColor(gold)
        .padding(.horizontal)
    }

    private var preview: some View {
        GeometryReader { geo in
            Preview(camera: camera)
                .contentShape(Rectangle())
                .gesture(SpatialTapGesture().onEnded { tap in
                    let x = tap.location.x / geo.size.width
                    let y = tap.location.y / geo.size.height
                    camera.tap(CGPoint(x: x, y: y))
                })
        }
        .aspectRatio(camera.videoMode ? 9.0 / 16.0 : 3.0 / 4.0, contentMode: .fit)
        .cornerRadius(10)
    }

    private var modeBar: some View {
        HStack(spacing: 10) {
            lensPicker
            Spacer()
            chip("صورة", selected: !camera.videoMode) { camera.setMode(video: false) }
            chip("فيديو 4K", selected: camera.videoMode) { camera.setMode(video: true) }
            chip("PRO", selected: camera.pro) { camera.pro.toggle() }
        }
        .padding(.horizontal)
    }

    private var lensPicker: some View {
        HStack(spacing: 4) {
            lensButton(0, "0.5×")
            lensButton(1, "1×")
            lensButton(2, "3×")
        }
    }

    private func lensButton(_ value: Int, _ title: String) -> some View {
        Button(title) { camera.select(lens: value) }
            .font(.footnote.bold())
            .foregroundColor(camera.lens == value ? .black : .white)
            .frame(width: 38, height: 30)
            .background(camera.lens == value ? gold : Color.white.opacity(0.1))
            .clipShape(Capsule())
    }

    private var filmStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(films.indices.filter { films[$0].group == films[camera.filmIndex].group }, id: \.self) { i in
                    chip(films[i].name, selected: camera.filmIndex == i) { camera.filmIndex = i }
                }
            }
            .padding(.horizontal)
        }
    }

    private var controlTabs: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(Control.allCases) { item in
                    chip(item.rawValue, selected: control == item) { control = item }
                }
            }
            .padding(.horizontal)
        }
    }

    private func chip(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .font(.footnote)
            .foregroundColor(selected ? .black : gold)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(selected ? gold : Color.white.opacity(0.08))
            .clipShape(Capsule())
    }

    @ViewBuilder private var slider: some View {
        switch control {
        case .iso:
            row("\(Int(camera.iso))", $camera.iso, camera.isoRange) { camera.applyExposure() }
        case .shutter:
            row("1/\(Int(shutterSpeeds[Int(camera.shutterIndex.rounded())]))", $camera.shutterIndex, 0...Float(shutterSpeeds.count - 1)) { camera.applyExposure() }
        case .focus:
            row(String(format: "%.2f", camera.focus), $camera.focus, 0...1) { camera.applyFocus() }
        case .wb:
            row("\(Int(camera.kelvin))K", $camera.kelvin, 2500...9000) { camera.applyWB() }
        case .ev:
            row(String(format: "%+.1f", camera.ev), $camera.ev, -3...3) { camera.applyEV() }
        case .grain:
            row(String(format: "%.1f", camera.grain), $camera.grain, 0...1) { camera.updateEffects() }
        case .halation:
            row(String(format: "%.1f", camera.halation), $camera.halation, 0...2) { camera.updateEffects() }
        }
    }

    private func row(_ label: String, _ value: Binding<Float>, _ range: ClosedRange<Float>, changed: @escaping () -> Void) -> some View {
        let binding = Binding<Float>(get: { value.wrappedValue }, set: { new in
            value.wrappedValue = new
            changed()
        })
        return HStack {
            Slider(value: binding, in: range).tint(gold)
            Text(label).font(.footnote.monospacedDigit()).frame(width: 60)
        }
    }

    private var bottomBar: some View {
        HStack {
            Button { showShelf = true } label: {
                VStack(spacing: 2) {
                    Image(systemName: "camera.on.rectangle").font(.title3)
                    Text("الكاميرات").font(.caption2)
                }
            }
            .frame(maxWidth: .infinity)
            Button {
                if camera.videoMode { camera.toggleRecording() } else { camera.capture() }
            } label: {
                Circle().fill(camera.videoMode ? Color.red : Color.white)
                    .frame(width: camera.recording ? 40 : 66, height: camera.recording ? 40 : 66)
                    .frame(width: 66, height: 66)
                    .overlay(Circle().stroke(gold, lineWidth: 4).padding(-6))
                    .opacity(camera.busy ? 0.4 : 1)
            }
            Button { showLab = true } label: {
                VStack(spacing: 2) {
                    Image(systemName: "slider.horizontal.3").font(.title3)
                    Text("المعمل").font(.caption2)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .foregroundColor(gold)
        .padding(.bottom, 6)
    }
}

// MARK: - Camera shelf

struct Shelf: View {
    @ObservedObject var camera: Camera
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .trailing, spacing: 22) {
                ForEach(groups, id: \.self) { group in
                    Text(group).font(.headline).foregroundColor(gold).padding(.horizontal)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 18) {
                            ForEach(films.indices.filter { films[$0].group == group }, id: \.self) { i in
                                item(i)
                            }
                        }
                        .padding(.horizontal)
                    }
                }
            }
            .padding(.vertical, 24)
        }
        .background(Color.black.ignoresSafeArea())
    }

    private func item(_ i: Int) -> some View {
        let selected = camera.filmIndex == i
        return Button {
            camera.filmIndex = i
            dismiss()
        } label: {
            VStack(spacing: 8) {
                CameraIcon(film: films[i], group: films[i].group, hue: Double(i) * 0.137)
                Text(films[i].name)
                    .font(.caption.bold())
                    .foregroundColor(selected ? .black : .white)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(selected ? Color.white : Color.clear)
                    .clipShape(Capsule())
            }
        }
    }
}

/// Small camera drawings, one shape per group
struct CameraIcon: View {
    let film: Film
    let group: String
    let hue: Double

    var body: some View {
        let accent = Color(hue: hue.truncatingRemainder(dividingBy: 1), saturation: film.mono ? 0 : 0.65, brightness: 0.85)
        let video = group == "8mm و VHS" || group == "سينما"
        let instant = group == "فوري"
        let width: CGFloat = instant ? 70 : 82
        let height: CGFloat = instant ? 70 : 54
        return ZStack {
            RoundedRectangle(cornerRadius: instant ? 18 : 10)
                .fill(LinearGradient(colors: [Color(white: 0.85), Color(white: 0.55)], startPoint: .top, endPoint: .bottom))
                .frame(width: width, height: height)
            Rectangle().fill(accent).frame(width: width, height: 12).offset(y: -height / 2 + 14)
            Circle().fill(Color.black).frame(width: 36, height: 36).offset(x: video ? -14 : 0, y: 6)
            Circle().stroke(Color(white: 0.35), lineWidth: 4).frame(width: 36, height: 36).offset(x: video ? -14 : 0, y: 6)
            Circle().fill(accent.opacity(0.7)).frame(width: 9, height: 9).offset(x: video ? -19 : -5, y: 1)
            if video {
                RoundedRectangle(cornerRadius: 3).fill(Color(white: 0.2)).frame(width: 20, height: 22).offset(x: 24, y: 8)
            } else {
                Circle().fill(Color.red).frame(width: 7, height: 7).offset(x: 27, y: -height / 2 + 4)
            }
        }
        .frame(width: 90, height: 78)
    }
}

// MARK: - Lab (the previous web darkroom)

struct LabWebView: UIViewRepresentable {
    func makeCoordinator() -> LabCoordinator { LabCoordinator() }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        config.setURLSchemeHandler(context.coordinator, forURLScheme: "fidda")
        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = context.coordinator
        web.isOpaque = false
        web.backgroundColor = .clear
        web.load(URLRequest(url: URL(string: "fidda://app/index.html")!))
        return web
    }

    func updateUIView(_ uiView: WKWebView, context: Context) {}
}

final class LabCoordinator: NSObject, WKURLSchemeHandler, WKNavigationDelegate, WKDownloadDelegate {
    private var savedFile: URL?

    // Serve the bundled page
    func webView(_ webView: WKWebView, start task: WKURLSchemeTask) {
        guard let url = task.request.url,
              let file = Bundle.main.url(forResource: "index", withExtension: "html"),
              let data = try? Data(contentsOf: file) else {
            task.didFailWithError(URLError(.fileDoesNotExist))
            return
        }
        let response = URLResponse(url: url, mimeType: "text/html",
                                   expectedContentLength: data.count, textEncodingName: "utf-8")
        task.didReceive(response)
        task.didReceive(data)
        task.didFinish()
    }

    func webView(_ webView: WKWebView, stop task: WKURLSchemeTask) {}

    // Turn the page's "save" links into the iOS share sheet
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction,
                 decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
        decisionHandler(action.shouldPerformDownload ? .download : .allow)
    }

    func webView(_ webView: WKWebView, navigationAction: WKNavigationAction,
                 didBecome download: WKDownload) {
        download.delegate = self
    }

    func download(_ download: WKDownload, decideDestinationUsing response: URLResponse,
                  suggestedFilename: String, completionHandler: @escaping (URL?) -> Void) {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(suggestedFilename)
        try? FileManager.default.removeItem(at: url)
        savedFile = url
        completionHandler(url)
    }

    func downloadDidFinish(_ download: WKDownload) {
        guard let file = savedFile,
              let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              var root = scene.windows.first?.rootViewController else { return }
        while let next = root.presentedViewController { root = next }
        let sheet = UIActivityViewController(activityItems: [file], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = root.view
        root.present(sheet, animated: true)
    }
}
