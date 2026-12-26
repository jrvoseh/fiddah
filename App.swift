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
}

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
    Film(name: "Wadi Red", sat: 1.1, tint: [0.02, 0, -0.01], red: true, halation: 0.45)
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
                    cube.append(min(max(c + shadow + high, 0), 1))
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
}

func develop(_ input: CIImage, _ look: Look) -> CIImage {
    let extent = input.extent
    var image = input

    if look.halation > 0.01 {
        let k = CGFloat(look.halation)
        let bright = input.applyingFilter("CIColorMatrix", parameters: [
            "inputRVector": CIVector(x: 1.2 * k, y: 1.2 * k, z: 1.2 * k, w: 0),
            "inputGVector": CIVector(x: 0.25 * k, y: 0.25 * k, z: 0.25 * k, w: 0),
            "inputBVector": CIVector(x: 0, y: 0, z: 0, w: 0),
            "inputBiasVector": CIVector(x: -2.8 * k, y: -0.6 * k, z: 0, w: 0)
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

// MARK: - Camera

enum Control: String, CaseIterable, Identifiable {
    case iso = "ISO", shutter = "شتر", focus = "فوكس", wb = "أبيض", ev = "EV", grain = "حبيبات", halation = "هالة"
    var id: String { rawValue }
}

let shutterSpeeds: [Double] = [4000, 2000, 1000, 500, 250, 125, 100, 60, 50, 30, 15, 8, 4]

final class Camera: NSObject, ObservableObject, AVCaptureVideoDataOutputSampleBufferDelegate, AVCapturePhotoCaptureDelegate {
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
                self.configure(lens: 1)
                self.session.startRunning()
            }
        }
    }

    private func configure(lens: Int) {
        let type: AVCaptureDevice.DeviceType
        switch lens {
        case 0: type = .builtInUltraWideCamera
        case 2: type = .builtInTelephotoCamera
        default: type = .builtInWideAngleCamera
        }
        guard let next = AVCaptureDevice.default(type, for: .video, position: .back),
              let input = try? AVCaptureDeviceInput(device: next) else { return }
        session.beginConfiguration()
        session.sessionPreset = .photo
        session.inputs.forEach { session.removeInput($0) }
        if session.canAddInput(input) { session.addInput(input) }
        if session.outputs.isEmpty {
            videoOutput.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA]
            videoOutput.alwaysDiscardsLateVideoFrames = true
            videoOutput.setSampleBufferDelegate(self, queue: frames)
            if session.canAddOutput(videoOutput) { session.addOutput(videoOutput) }
            if session.canAddOutput(photoOutput) { session.addOutput(photoOutput) }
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
        lens = value
        queue.async { self.configure(lens: value) }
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
        guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
        let image = CIImage(cvPixelBuffer: buffer)
        lock.lock(); latestFrame = image; lock.unlock()
    }

    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation(),
              let original = CIImage(data: data, options: [.applyOrientationProperty: true]),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else {
            show("ما زبطت اللقطة")
            return
        }
        let result = develop(original, latest.1)
        guard let jpeg = photoContext.jpegRepresentation(of: result, colorSpace: space, options: [:]) else {
            show("ما زبط التحميض")
            return
        }
        PHPhotoLibrary.requestAuthorization(for: .addOnly) { status in
            guard status == .authorized || status == .limited else {
                self.show("فعّل صلاحية الصور من الإعدادات")
                return
            }
            PHPhotoLibrary.shared().performChanges({
                PHAssetCreationRequest.forAsset().addResource(with: .photo, data: jpeg, options: nil)
            }, completionHandler: { done, _ in
                self.show(done ? "انحفظت بالصور ✓" : "ما انحفظت")
            })
        }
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
        let image = develop(small, look)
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
    @Environment(\.scenePhase) private var phase

    var body: some View {
        VStack(spacing: 8) {
            topBar
            preview
            lensPicker
            filmStrip
            controlTabs
            slider.frame(height: 34).padding(.horizontal)
            bottomBar
        }
        .background(Color(red: 0.09, green: 0.075, blue: 0.06).ignoresSafeArea())
        .onAppear { camera.start() }
        .sheet(isPresented: $showLab) { LabWebView().ignoresSafeArea(edges: .bottom) }
        .onChange(of: phase) { value in
            UIApplication.shared.isIdleTimerDisabled = value == .active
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
        .aspectRatio(3.0 / 4.0, contentMode: .fit)
        .cornerRadius(10)
    }

    private var lensPicker: some View {
        HStack(spacing: 14) {
            lensButton(0, "0.5×")
            lensButton(1, "1×")
            lensButton(2, "3×")
        }
    }

    private func lensButton(_ value: Int, _ title: String) -> some View {
        Button(title) { camera.select(lens: value) }
            .font(.footnote.bold())
            .foregroundColor(camera.lens == value ? .black : .white)
            .frame(width: 44, height: 30)
            .background(camera.lens == value ? gold : Color.white.opacity(0.1))
            .clipShape(Capsule())
    }

    private var filmStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                ForEach(films.indices, id: \.self) { i in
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
            Button("المعمل") { showLab = true }
                .foregroundColor(gold)
                .frame(maxWidth: .infinity)
            Button { camera.capture() } label: {
                Circle().fill(Color.white).frame(width: 66, height: 66)
                    .overlay(Circle().stroke(gold, lineWidth: 4).padding(-6))
            }
            Color.clear.frame(maxWidth: .infinity, maxHeight: 1)
        }
        .padding(.bottom, 6)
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
