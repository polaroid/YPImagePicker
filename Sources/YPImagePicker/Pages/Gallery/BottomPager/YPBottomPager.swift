//
//  YPBottomPager.swift
//  YPImagePicker
//
//  Created by Sacha Durand Saint Omer on 27/10/16.
//  Copyright © 2016 Yummypets. All rights reserved.
//

import UIKit
import Stevia

protocol YPBottomPagerDelegate: AnyObject {
    func pagerScrollViewDidScroll(_ scrollView: UIScrollView)
    func pagerDidSelectController(_ vc: UIViewController)
}
open class YPBottomPager: UIViewController, UIScrollViewDelegate {
    
    weak var delegate: YPBottomPagerDelegate?
    var controllers = [UIViewController]() { didSet { reload() } }
    
    var v = YPBottomPagerView()
    
    var currentPage = 0
    private var pageWidth: CGFloat = 0
    
    var currentController: UIViewController {
        return controllers[currentPage]
    }
    
    override open func loadView() {
        v.scrollView.contentInsetAdjustmentBehavior = .never
        v.scrollView.delegate = self
        view = v
        v.backgroundColor = .clear
    }

    override open func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let width = v.scrollView.bounds.width
        guard width != pageWidth else { return }
        pageWidth = width
        v.scrollView.setContentOffset(
            CGPoint(x: CGFloat(currentPage) * width, y: 0),
            animated: false
        )
    }
    
    public func scrollViewDidScroll(_ scrollView: UIScrollView) {
        delegate?.pagerScrollViewDidScroll(scrollView)
    }
    
    public func scrollViewWillEndDragging(_ scrollView: UIScrollView,
                                          withVelocity velocity: CGPoint,
                                          targetContentOffset: UnsafeMutablePointer<CGPoint>) {
        if !v.header.menuItems.isEmpty {
            let menuIndex = (targetContentOffset.pointee.x + v.frame.size.width) / v.frame.size.width
            let selectedIndex = Int(round(menuIndex)) - 1
            if selectedIndex != currentPage {
                selectPage(selectedIndex)
            }
        }
    }
    
    func reload() {
        let content = v.scrollView.contentLayoutGuide
        let viewport = v.scrollView.frameLayoutGuide
        // Keep this a horizontal pager. A vertical content extent also changes
        // UIKit's navigation-bar scroll-edge treatment on existing phones.
        content.heightAnchor.constraint(equalToConstant: 0).isActive = true
        var previousView: UIView?
        for (index, c) in controllers.enumerated() {
            c.willMove(toParent: self)
            addChild(c)
            v.scrollView.subviews(c.view)
            c.didMove(toParent: self)
            NSLayoutConstraint.activate([
                c.view.leftAnchor.constraint(
                    equalTo: previousView?.rightAnchor ?? content.leftAnchor
                ),
                c.view.topAnchor.constraint(equalTo: viewport.topAnchor),
                c.view.widthAnchor.constraint(equalTo: viewport.widthAnchor),
                c.view.heightAnchor.constraint(equalTo: viewport.heightAnchor)
            ])
            previousView = c.view
            if index == controllers.count - 1 {
                c.view.rightAnchor.constraint(equalTo: content.rightAnchor).isActive = true
            }
        }

        // Build headers
        for (index, c) in controllers.enumerated() {
            let menuItem = YPMenuItem()
            if let image = buttonImage(for: index)?.withRenderingMode(.alwaysTemplate) {
                menuItem.textLabel.text = nil
                menuItem.button.setImage(image, for: .normal)
            } else {
                menuItem.textLabel.text = c.title?.capitalized
            }
            menuItem.button.tag = index
            menuItem.button.addTarget(
                self,
                                      action: #selector(tabTapped(_:)),
                                      for: .touchUpInside)
            v.header.menuItems.append(menuItem)
        }
        
        let currentMenuItem = v.header.menuItems[0]
        currentMenuItem.select()
        v.header.refreshMenuItems()
    }
    
    private func buttonImage(for index: Int) -> UIImage? {
        switch index {
        case 0: return YPConfig.icons.cameraRollImage
        case 1: return YPConfig.icons.cameraImage
        case 2: return YPConfig.icons.videoImage
        default: fatalError("YPBottomPager: no image for index: \(index)")
        }
    }
    
    @objc
    func tabTapped(_ b: UIButton) {
        showPage(b.tag)
    }
    
    func showPage(_ page: Int, animated: Bool = true) {
        let x = CGFloat(page) * v.scrollView.bounds.width
        v.scrollView.setContentOffset(CGPoint(x: x, y: 0), animated: animated)
        selectPage(page)
    }
    
    func selectPage(_ page: Int) {
        guard page != currentPage && page >= 0 && page < controllers.count else {
            return
        }
        currentPage = page
        //select menu item and deselect others
        for (i, mi) in v.header.menuItems.enumerated() {
            if (i == page) {
                mi.select()
            } else {
                mi.deselect()
            }
        }
        delegate?.pagerDidSelectController(controllers[page])
    }
    
    func startOnPage(_ page: Int) {
        currentPage = page
        let x = CGFloat(page) * v.scrollView.bounds.width
        v.scrollView.setContentOffset(CGPoint(x: x, y: 0), animated: false)
        //select menut item and deselect others
        for mi in v.header.menuItems {
            mi.deselect()
        }
        let currentMenuItem = v.header.menuItems[page]
        currentMenuItem.select()
    }
}
