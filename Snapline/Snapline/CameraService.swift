import AVFoundation
import UIKit

final class CameraService: NSObject, ObservableObject {
    let session = AVCaptureSession()
    private let output = AVCapturePhotoOutput()
    @Published var capturedImage: UIImage?
    private var isConfigured = false
    private var currentInput: AVCaptureDeviceInput?
    private var currentPosition: AVCaptureDevice.Position = .back

    override init() {
        super.init()
        configureSession(position: currentPosition)
    }

    private func makeInput(position: AVCaptureDevice.Position) -> AVCaptureDeviceInput? {
        guard let camera = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: position) else {
            return nil
        }
        return try? AVCaptureDeviceInput(device: camera)
    }

    private func configureSession(position: AVCaptureDevice.Position) {
        session.beginConfiguration()
        session.sessionPreset = .photo

        guard let input = makeInput(position: position) else {
            session.commitConfiguration()
            isConfigured = false
            return
        }

        if let currentInput {
            session.removeInput(currentInput)
        }

        if session.canAddInput(input) {
            session.addInput(input)
            currentInput = input
        }
        if session.canAddOutput(output), !session.outputs.contains(output) {
            session.addOutput(output)
        }

        session.commitConfiguration()
        isConfigured = true
    }

    func start() {
        guard !session.isRunning else { return }
        DispatchQueue.global(qos: .userInitiated).async {
            self.session.startRunning()
        }
    }

    func stop() {
        if session.isRunning { session.stopRunning() }
    }

    func switchCamera() {
        currentPosition = currentPosition == .back ? .front : .back
        configureSession(position: currentPosition)
    }

    func capturePhoto() {
        #if targetEnvironment(simulator)
        capturedImage = Self.simulatorPlaceholder()
        #else
        guard isConfigured, session.isRunning else { return }
        let settings = AVCapturePhotoSettings()
        output.capturePhoto(with: settings, delegate: self)
        #endif
    }

    private static func simulatorPlaceholder() -> UIImage {
        let scale = UIScreen.main.scale
        let bounds = UIScreen.main.bounds
        let size = CGSize(width: bounds.width * scale, height: bounds.height * scale)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { ctx in
            UIColor.black.setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            let text = "Simulator Photo"
            let attrs: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 55, weight: .bold),
                .foregroundColor: UIColor.white
            ]
            let textSize = text.size(withAttributes: attrs)
            let point = CGPoint(x: (size.width - textSize.width) / 2,
                                y: (size.height - textSize.height) / 2)
            text.draw(at: point, withAttributes: attrs)
        }
    }
}

extension CameraService: AVCapturePhotoCaptureDelegate {
    func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto, error: Error?) {
        guard error == nil, let data = photo.fileDataRepresentation(), let image = UIImage(data: data) else { return }
        DispatchQueue.main.async {
            self.capturedImage = image
        }
    }
}
