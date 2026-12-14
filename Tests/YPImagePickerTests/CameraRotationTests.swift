import AVFoundation
import UIKit
import XCTest
@testable import YPImagePicker

@MainActor
final class CameraRotationTests: XCTestCase {
    func testPreviewTracksTheCameraPageWhenASheetResizes() {
        let camera = YPCameraVC()
        camera.loadViewIfNeeded()
        let capture = camera.photoCapture
        capture.previewView = camera.v.previewViewContainer
        capture.videoLayer = AVCaptureVideoPreviewLayer()
        capture.previewView.layer.addSublayer(capture.videoLayer)
        for size in [
            CGSize(width: 375, height: 600),
            CGSize(width: 400, height: 800),
            CGSize(width: 400, height: 550),
            CGSize(width: 375, height: 600)
        ] {
            camera.view.frame = CGRect(origin: .zero, size: size)
            camera.view.setNeedsLayout()
            camera.view.layoutIfNeeded()
            camera.viewDidLayoutSubviews()
            XCTAssertEqual(capture.videoLayer.frame, capture.previewView.bounds)
            XCTAssertGreaterThan(capture.videoLayer.bounds.width, 0)
        }
    }

    func testCaptureReadsTheCurrentCameraAngleForEveryShot() {
        guard #available(iOS 17.0, *) else { return }
        let connection = RotationConnection()
        var angle: CGFloat = 0
        let rotation = YPPhotoRotationCoordinator(
            captureAngle: { angle },
            captureConnection: { connection }
        )
        // Cameras may have different native sensor orientations. Do not assume 90 degrees.
        for expected: CGFloat in [0, 90, 180, 270, 0] {
            angle = expected
            rotation.prepareCapture()
            XCTAssertEqual(connection.videoRotationAngle, expected)
        }
    }

    func testPreviewAndCaptureUseTheirSeparateAngles() {
        guard #available(iOS 17.0, *) else { return }
        let preview = RotationConnection()
        let capture = RotationConnection()
        let rotation = YPPhotoRotationCoordinator(
            captureAngle: { 270 },
            captureConnection: { capture }
        )
        YPPhotoRotationCoordinator.apply(90, to: preview)
        rotation.prepareCapture()
        XCTAssertEqual(preview.videoRotationAngle, 90)
        XCTAssertEqual(capture.videoRotationAngle, 270)
    }

    func testUnsupportedRotationDoesNotChangeTheConnection() {
        guard #available(iOS 17.0, *) else { return }
        let connection = RotationConnection()
        connection.supportsRotation = false
        connection.videoRotationAngle = 180
        YPPhotoRotationCoordinator.apply(90, to: connection)
        XCTAssertEqual(connection.videoRotationAngle, 180)
    }

    func testSquareCropKeepsTheCenterForBothNativeSensorOrientations() throws {
        let camera = YPCameraVC()
        for size in [CGSize(width: 8, height: 4), CGSize(width: 4, height: 8)] {
            let pixels = try XCTUnwrap(
                makeImage(size: size) { context in
                    UIColor.red.setFill()
                    context.fill(CGRect(origin: .zero, size: size))
                    UIColor.green.setFill()
                    let center = CGRect(
                        x: (size.width - 4) / 2,
                        y: (size.height - 4) / 2,
                        width: 4,
                        height: 4
                    )
                    context.fill(center)
                }.cgImage
            )
            for orientation: UIImage.Orientation in [.up, .right, .down, .left] {
                let image = UIImage(cgImage: pixels, scale: 1, orientation: orientation)
                let cropped = camera.cropImageToSquare(image)
                XCTAssertEqual(cropped.size, CGSize(width: 4, height: 4))
                XCTAssertEqual(cropped.imageOrientation, orientation)
                let bytes = rgba(cropped)
                XCTAssertEqual(bytes.count, 4 * 4 * 4)
                for index in stride(from: 0, to: bytes.count, by: 4) {
                    XCTAssertEqual(Array(bytes[index..<index + 4]), [0, 255, 0, 255])
                }
            }
        }
    }

    func testFrontCameraMirrorsTheOrientedPhotoWithoutAnExtraQuarterTurn() throws {
        let pixels = try XCTUnwrap(
            makeImage(size: CGSize(width: 8, height: 4)) { context in
                for (index, color) in [UIColor.red, .green, .blue, .yellow].enumerated() {
                    color.setFill()
                    context.fill(
                        CGRect(x: (index % 2) * 4, y: (index / 2) * 2, width: 4, height: 2)
                    )
                }
            }.cgImage
        )
        let camera = YPCameraVC()
        for orientation: UIImage.Orientation in [.up, .right, .down, .left] {
            let image = UIImage(cgImage: pixels, scale: 1, orientation: orientation)
            let mirrored = try XCTUnwrap(camera.flipImage(image: image))
            XCTAssertEqual(mirrored.imageOrientation, .up)
            XCTAssertEqual(mirrored.size, image.size)
            let original = rgba(image)
            let result = rgba(mirrored)
            let width = Int(image.size.width)
            let height = Int(image.size.height)
            for y in 0..<height {
                for x in 0..<width {
                    let source = (y * width + x) * 4
                    let target = (y * width + width - 1 - x) * 4
                    XCTAssertEqual(
                        Array(original[source..<source + 4]),
                        Array(result[target..<target + 4])
                    )
                }
            }
        }
    }

    private func makeImage(size: CGSize, draw: (UIGraphicsImageRendererContext) -> Void) -> UIImage
    {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image(actions: draw)
    }

    private func rgba(_ image: UIImage) -> [UInt8] {
        let upright = makeImage(size: image.size) { _ in
            image.draw(in: CGRect(origin: .zero, size: image.size))
        }
        let width = Int(image.size.width)
        let height = Int(image.size.height)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        bytes.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            context.draw(upright.cgImage!, in: CGRect(x: 0, y: 0, width: width, height: height))
        }
        return bytes
    }
}

@available(iOS 17.0, *)
private final class RotationConnection: YPVideoRotationConnection {
    var videoRotationAngle: CGFloat = 0
    var supportsRotation = true

    func isVideoRotationAngleSupported(_ angle: CGFloat) -> Bool { supportsRotation }
}
