import UIKit
import XCTest
@testable import YPImagePicker

@MainActor
final class AdaptiveLibraryLayoutTests: XCTestCase {
    func testPagesAndTabsFollowTheContainerThroughResizing() {
        let pager = YPBottomPager()
        pager.loadViewIfNeeded()
        pager.controllers = [UIViewController(), UIViewController()]
        for width: CGFloat in [375, 450, 400, 589, 375] {
            pager.view.frame = CGRect(x: 0, y: 0, width: width, height: 600)
            pager.view.setNeedsLayout()
            pager.view.layoutIfNeeded()
            pager.viewDidLayoutSubviews()
            for (index, controller) in pager.controllers.enumerated() {
                XCTAssertEqual(controller.view.frame.minX, CGFloat(index) * width, accuracy: 0.01)
                XCTAssertEqual(controller.view.bounds.width, width, accuracy: 0.01)
                XCTAssertEqual(
                    controller.view.bounds.height,
                    pager.v.scrollView.bounds.height,
                    accuracy: 0.01
                )
                // UIKit distributes fractional widths across physical pixels.
                XCTAssertEqual(
                    pager.v.header.menuItems[index].bounds.width,
                    width / 2,
                    accuracy: 1 / pager.traitCollection.displayScale
                )
            }
            XCTAssertEqual(pager.v.scrollView.contentSize.width, width * 2, accuracy: 0.01)
            XCTAssertEqual(pager.v.scrollView.contentSize.height, 0, accuracy: 0.01)
            pager.showPage(1, animated: false)
            XCTAssertEqual(pager.v.scrollView.contentOffset.x, width, accuracy: 0.01)
        }
    }

    func testResizingKeepsTheSelectedPage() {
        let pager = YPBottomPager()
        pager.loadViewIfNeeded()
        pager.controllers = [UIViewController(), UIViewController()]
        pager.view.frame = CGRect(x: 0, y: 0, width: 375, height: 600)
        pager.view.layoutIfNeeded()
        pager.startOnPage(1)
        for width: CGFloat in [450, 400, 375] {
            pager.view.frame.size.width = width
            pager.view.setNeedsLayout()
            pager.view.layoutIfNeeded()
            pager.viewDidLayoutSubviews()
            XCTAssertEqual(pager.currentPage, 1)
            XCTAssertEqual(pager.v.scrollView.contentOffset.x, width, accuracy: 0.01)
        }
    }

    func testRightToLeftLayoutKeepsPhysicalPageOffsets() {
        let pager = YPBottomPager()
        pager.loadViewIfNeeded()
        pager.view.semanticContentAttribute = .forceRightToLeft
        pager.controllers = [UIViewController(), UIViewController()]
        for width: CGFloat in [375, 450, 400] {
            pager.view.frame = CGRect(x: 0, y: 0, width: width, height: 600)
            pager.view.setNeedsLayout()
            pager.view.layoutIfNeeded()
            pager.viewDidLayoutSubviews()
            XCTAssertEqual(pager.controllers[0].view.frame.minX, 0, accuracy: 0.01)
            XCTAssertEqual(pager.controllers[1].view.frame.minX, width, accuracy: 0.01)
            pager.showPage(1, animated: false)
            XCTAssertEqual(pager.v.scrollView.contentOffset.x, width, accuracy: 0.01)
        }
    }

    func testPreviewPreservesZoomAndCropWhenTheContainerResizes() throws {
        let cases: [(CGSize, CGFloat?)] = [
            (CGSize(width: 900, height: 1200), nil),
            (CGSize(width: 1200, height: 900), nil),
            (CGSize(width: 900, height: 1200), 100),
            (CGSize(width: 1200, height: 900), 100)
        ]
        for (imageSize, minimumWidth) in cases {
            let libraryView = try XCTUnwrap(YPLibraryView.xibView())
            let preview = try XCTUnwrap(libraryView.assetZoomableView)
            preview.removeFromSuperview()
            preview.translatesAutoresizingMaskIntoConstraints = true
            preview.myDelegate = nil
            preview.minWidth = minimumWidth
            preview.frame = CGRect(x: 0, y: 0, width: 375, height: 375)
            let format = UIGraphicsImageRendererFormat()
            format.scale = 1
            preview.photoImageView.image = UIGraphicsImageRenderer(size: imageSize, format: format)
                .image { context in
                    UIColor.blue.setFill()
                    context.fill(CGRect(origin: .zero, size: imageSize))
                }
            preview.addSubview(preview.photoImageView)
            preview.setNeedsLayout()
            preview.layoutIfNeeded()
            XCTAssertLessThanOrEqual(
                max(preview.photoImageView.frame.width, preview.photoImageView.frame.height),
                375.01
            )
            preview.setZoomScale(3, animated: false)
            preview.contentOffset = CGPoint(x: 100, y: 150)
            preview.layoutIfNeeded()
            let cropCenter = normalizedCenter(of: preview)
            for width: CGFloat in [450, 400, 589, 375] {
                preview.frame.size = CGSize(width: width, height: width)
                preview.setNeedsLayout()
                preview.layoutIfNeeded()
                XCTAssertEqual(preview.zoomScale, 3, accuracy: 0.01)
                XCTAssertEqual(
                    max(preview.photoImageView.frame.width, preview.photoImageView.frame.height),
                    width * 3,
                    accuracy: 0.01
                )
                XCTAssertEqual(normalizedCenter(of: preview).x, cropCenter.x, accuracy: 0.001)
                XCTAssertEqual(normalizedCenter(of: preview).y, cropCenter.y, accuracy: 0.001)
            }
        }
    }

    private func normalizedCenter(of preview: YPAssetZoomableView) -> CGPoint {
        let image = preview.photoImageView.frame
        return CGPoint(
            x: (preview.contentOffset.x + preview.bounds.width / 2 - image.minX) / image.width,
            y: (preview.contentOffset.y + preview.bounds.height / 2 - image.minY) / image.height
        )
    }
}
