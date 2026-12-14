import AVFoundation

protocol YPPhotoRotationHandling: AnyObject {
    func prepareCapture()
}

@available(iOS 17.0, *)
protocol YPVideoRotationConnection: AnyObject {
    var videoRotationAngle: CGFloat { get set }
    func isVideoRotationAngleSupported(_ angle: CGFloat) -> Bool
}

@available(iOS 17.0, *)
extension AVCaptureConnection: YPVideoRotationConnection {}

@available(iOS 17.0, *)
final class YPPhotoRotationCoordinator: YPPhotoRotationHandling {
    private let captureAngle: () -> CGFloat
    private let captureConnection: () -> YPVideoRotationConnection?
    private var previewObservation: NSKeyValueObservation?

    init(
        captureAngle: @escaping () -> CGFloat,
        captureConnection: @escaping () -> YPVideoRotationConnection?
    ) {
        self.captureAngle = captureAngle
        self.captureConnection = captureConnection
    }

    convenience init(
        device: AVCaptureDevice,
        previewLayer: AVCaptureVideoPreviewLayer,
        output: AVCaptureOutput
    ) {
        let coordinator = AVCaptureDevice.RotationCoordinator(
            device: device,
            previewLayer: previewLayer
        )
        self.init(
            captureAngle: { coordinator.videoRotationAngleForHorizonLevelCapture },
            captureConnection: { [weak output] in output?.connection(with: .video) }
        )
        previewObservation = coordinator.observe(
            \.videoRotationAngleForHorizonLevelPreview,
            options: [.initial, .new]
        ) { [weak previewLayer] coordinator, _ in
            guard let connection = previewLayer?.connection else { return }
            Self.apply(coordinator.videoRotationAngleForHorizonLevelPreview, to: connection)
        }
    }

    func prepareCapture() {
        guard let connection = captureConnection() else { return }
        Self.apply(captureAngle(), to: connection)
    }

    static func apply(_ angle: CGFloat, to connection: YPVideoRotationConnection) {
        guard connection.isVideoRotationAngleSupported(angle) else { return }
        connection.videoRotationAngle = angle
    }
}
