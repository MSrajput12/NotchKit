import AVFoundation
import SwiftUI
import AppKit

/// Camera and mic run only while the Mirror module is visible.
final class CameraModel: NSObject, ObservableObject, AVCaptureAudioDataOutputSampleBufferDelegate {
    static let shared = CameraModel()
    let session = AVCaptureSession()
    @Published var running = false
    @Published var devices: [AVCaptureDevice] = []
    @Published var selectedID = ""
    @Published var level: Double = 0
    @Published var message: String?
    @Published var micOn = false
    private let queue = DispatchQueue(label: "notchkit.camera")
    private let audioOutput = AVCaptureAudioDataOutput()
    private var wanted = false

    func start() {
        wanted = true
        AVCaptureDevice.requestAccess(for: .video) { ok in
            DispatchQueue.main.async {
                guard self.wanted else { return }
                if !ok { self.message = "Camera access is denied."; return }
                self.devices = AVCaptureDevice.DiscoverySession(deviceTypes: [.builtInWideAngleCamera, .external],
                                                                mediaType: .video, position: .unspecified).devices
                if !self.devices.contains(where: { $0.uniqueID == self.selectedID }) {
                    self.selectedID = self.devices.first?.uniqueID ?? ""
                }
                self.configure()
            }
        }
    }

    func configure() {
        guard wanted, let device = devices.first(where: { $0.uniqueID == selectedID }) else {
            message = devices.isEmpty ? "No camera found." : nil
            return
        }
        let withMic = micOn
        queue.async {
            self.session.beginConfiguration()
            self.session.inputs.forEach(self.session.removeInput)
            self.session.outputs.forEach(self.session.removeOutput)
            if let input = try? AVCaptureDeviceInput(device: device), self.session.canAddInput(input) { self.session.addInput(input) }
            if withMic, let mic = AVCaptureDevice.default(for: .audio),
               let input = try? AVCaptureDeviceInput(device: mic), self.session.canAddInput(input),
               self.session.canAddOutput(self.audioOutput) {
                self.session.addInput(input)
                self.session.addOutput(self.audioOutput)
                self.audioOutput.setSampleBufferDelegate(self, queue: self.queue)
            }
            self.session.commitConfiguration()
            if !self.session.isRunning { self.session.startRunning() }
            let ok = self.session.isRunning
            DispatchQueue.main.async { self.running = ok; self.message = ok ? nil : "Could not start the camera." }
        }
    }

    func enableMic() {
        AVCaptureDevice.requestAccess(for: .audio) { ok in
            DispatchQueue.main.async {
                if ok { self.micOn = true; self.configure() } else { self.message = "Microphone access is denied." }
            }
        }
    }

    func stop() {
        wanted = false
        micOn = false
        level = 0
        running = false
        queue.async {
            if self.session.isRunning { self.session.stopRunning() }
            self.session.inputs.forEach(self.session.removeInput)
            self.session.outputs.forEach(self.session.removeOutput)
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let power = connection.audioChannels.first?.averagePowerLevel else { return }
        let value = Double(max(0, min(1, (power + 50) / 50)))
        DispatchQueue.main.async { self.level = value }
    }
}

struct CameraPreview: NSViewRepresentable {
    let session: AVCaptureSession
    func makeNSView(context: Context) -> NSView {
        let view = NSView()
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill
        view.layer = layer
        view.wantsLayer = true
        return view
    }
    func updateNSView(_ nsView: NSView, context: Context) {}
}

struct CameraView: View {
    @ObservedObject var camera = CameraModel.shared
    @State private var mirrored = true
    @State private var width: Double = 250
    @AppStorage("meetingNotes") private var meetingNotes = ""
    private let meetingApps = [("Zoom", "us.zoom.xos"), ("Teams", "com.microsoft.teams2"),
                               ("WhatsApp", "net.whatsapp.WhatsApp"), ("FaceTime", "com.apple.FaceTime")]

    var body: some View {
        HStack(spacing: 10) {
            ZStack {
                if camera.running {
                    CameraPreview(session: camera.session)
                        .scaleEffect(x: mirrored ? -1 : 1, y: 1)
                    Ellipse().stroke(Color.white.opacity(0.35), style: StrokeStyle(dash: [4])).padding(.horizontal, width * 0.28).padding(.vertical, 18)
                } else {
                    VStack {
                        if let m = camera.message {
                            Text(m).font(.caption)
                            Button("Open Privacy Settings") { openSystemSettings("Privacy_Camera") }
                        }
                        Button("Start camera") { camera.start() }
                    }
                }
            }
            .frame(width: width).frame(maxHeight: .infinity)
            .background(Color.white.opacity(0.06))
            .clipShape(RoundedRectangle(cornerRadius: 14))

            VStack(alignment: .leading, spacing: 6) {
                Picker("Camera", selection: $camera.selectedID) {
                    ForEach(camera.devices, id: \.uniqueID) { Text($0.localizedName).tag($0.uniqueID) }
                }
                .onChange(of: camera.selectedID) { if camera.running { camera.configure() } }
                HStack {
                    Toggle("Mirror", isOn: $mirrored)
                    Slider(value: $width, in: 180...340) { Text("Size") }
                    Button("Stop") { camera.stop() }.disabled(!camera.running)
                }
                if camera.micOn { ProgressView(value: camera.level) { Text("Mic level").font(.caption) } }
                else { Button("Test microphone") { camera.enableMic() }.disabled(!camera.running) }
                TextField("Meeting preparation notes", text: $meetingNotes).textFieldStyle(.roundedBorder)
                HStack {
                    Button("Copy notes") { Clipboard.copy(meetingNotes) }.disabled(meetingNotes.isEmpty)
                    Button("Google Meet") { if let u = URL(string: "https://meet.google.com") { NSWorkspace.shared.open(u) } }
                }
                HStack {
                    ForEach(meetingApps, id: \.1) { app in
                        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.1) {
                            Button(app.0) { camera.stop(); NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration()) }
                        }
                    }
                }
            }
            .controlSize(.small)
        }
        .onAppear { camera.start() }
        .onDisappear { camera.stop() }
    }
}
