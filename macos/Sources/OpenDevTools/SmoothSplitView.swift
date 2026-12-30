import AppKit
import QuartzCore
import SwiftUI

final class SmoothSplitContainerView: NSView {
    let sidebarHost: NSView
    let detailHost: NSView
    let divider = NSBox()
    let sidebarWidth: CGFloat

    private(set) var isSidebarVisible: Bool
    private var isAnimating: Bool = false
    private var animationGeneration: Int = 0
    private var lastAnimatedBounds: NSRect = .zero

    init(sidebar: NSView, detail: NSView, sidebarWidth: CGFloat, isVisible: Bool) {
        self.sidebarHost = sidebar
        self.detailHost = detail
        self.sidebarWidth = sidebarWidth
        self.isSidebarVisible = isVisible
        super.init(frame: .zero)

        wantsLayer = true
        clipsToBounds = true
        sidebarHost.wantsLayer = true
        detailHost.wantsLayer = true

        divider.boxType = .separator
        divider.wantsLayer = true

        addSubview(detailHost)
        addSubview(sidebarHost)
        addSubview(divider)

        sidebarHost.isHidden = !isVisible
        divider.isHidden = !isVisible
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func hitTest(_ point: NSPoint) -> NSView? {
        if !isSidebarVisible {
            let local = convert(point, from: superview)
            guard bounds.contains(local) else { return nil }
            return detailHost.hitTest(local)
        }
        return super.hitTest(point)
    }

    override func layout() {
        super.layout()
        guard !isAnimating else { return }
        applyInstantFrames()
    }

    private func applyInstantFrames() {
        let b = bounds
        let sw: CGFloat = isSidebarVisible ? sidebarWidth : 0
        let sideRect = NSRect(
            x: isSidebarVisible ? 0 : -sidebarWidth,
            y: 0,
            width: sidebarWidth,
            height: b.height
        )
        let divRect = NSRect(x: isSidebarVisible ? sw : -1, y: 0, width: 1, height: b.height)
        let detRect = NSRect(x: sw, y: 0, width: max(0, b.width - sw), height: b.height)

        if sidebarHost.frame != sideRect { sidebarHost.frame = sideRect }
        if divider.frame != divRect { divider.frame = divRect }
        if detailHost.frame != detRect { detailHost.frame = detRect }
    }

    func setSidebarVisible(_ visible: Bool, animated: Bool) {
        if animated && visible == isSidebarVisible { return }

        // Capture exact live visual positions BEFORE removing any in-flight animation (zero jump on rapid toggle!)
        let currentSidebarX: CGFloat
        let currentDetailLeft: CGFloat
        if isAnimating && !sidebarHost.isHidden {
            let stx = sidebarHost.layer?.presentation()?.transform.m41 ?? 0
            currentSidebarX = min(0, max(-sidebarWidth, sidebarHost.frame.origin.x + stx))
            let dtx = detailHost.layer?.presentation()?.transform.m41 ?? 0
            currentDetailLeft = min(sidebarWidth, max(0, detailHost.frame.origin.x + dtx))
        } else {
            currentSidebarX = isSidebarVisible ? 0 : -sidebarWidth
            currentDetailLeft = isSidebarVisible ? sidebarWidth : 0
        }

        isSidebarVisible = visible
        animationGeneration += 1
        let gen = animationGeneration

        sidebarHost.layer?.removeAnimation(forKey: "slide")
        divider.layer?.removeAnimation(forKey: "slide")
        detailHost.layer?.removeAnimation(forKey: "slide")

        if !animated || bounds.width <= 0 {
            isAnimating = false
            sidebarHost.isHidden = !visible
            divider.isHidden = !visible
            applyInstantFrames()
            return
        }

        // Prevent offscreen sidebar from retaining keyboard focus when collapsing
        if !visible, let win = window, let fr = win.firstResponder as? NSView, fr.isDescendant(of: sidebarHost) {
            win.makeFirstResponder(detailHost)
        }

        let b = bounds
        lastAnimatedBounds = b
        let targetSidebarX: CGFloat = visible ? 0 : -sidebarWidth
        let dist = abs(targetSidebarX - currentSidebarX)
        let dur: CFTimeInterval = max(0.06, 0.18 * Double(dist / max(1, sidebarWidth)))
        let timing = CAMediaTimingFunction(controlPoints: 0.22, 1.0, 0.36, 1.0)
        isAnimating = true

        if !visible {
            let fullDet = NSRect(x: 0, y: 0, width: b.width, height: b.height)
            let offSide = NSRect(x: -sidebarWidth, y: 0, width: sidebarWidth, height: b.height)
            let offDiv = NSRect(x: -1, y: 0, width: 1, height: b.height)

            CATransaction.begin()
            CATransaction.setDisableActions(true)
            sidebarHost.isHidden = false
            divider.isHidden = false
            if detailHost.frame != fullDet { detailHost.frame = fullDet }
            if sidebarHost.frame != offSide { sidebarHost.frame = offSide }
            if divider.frame != offDiv { divider.frame = offDiv }
            CATransaction.commit()

            CATransaction.begin()
            CATransaction.setCompletionBlock { [weak self] in
                guard let self, self.animationGeneration == gen else { return }
                self.isAnimating = false
                self.sidebarHost.isHidden = true
                self.divider.isHidden = true
                if self.bounds != self.lastAnimatedBounds {
                    self.applyInstantFrames()
                }
            }
            let sideFrom = currentSidebarX - targetSidebarX // currentSidebarX + sidebarWidth
            for view in [sidebarHost, divider] as [NSView] {
                let anim = CABasicAnimation(keyPath: "transform.translation.x")
                anim.fromValue = sideFrom
                anim.toValue = 0
                anim.duration = dur
                anim.timingFunction = timing
                view.layer?.add(anim, forKey: "slide")
            }
            let detAnim = CABasicAnimation(keyPath: "transform.translation.x")
            detAnim.fromValue = currentDetailLeft
            detAnim.toValue = 0
            detAnim.duration = dur
            detAnim.timingFunction = timing
            detailHost.layer?.add(detAnim, forKey: "slide")
            CATransaction.commit()
        } else {
            let fullDet = NSRect(x: 0, y: 0, width: b.width, height: b.height)
            let onSide = NSRect(x: 0, y: 0, width: sidebarWidth, height: b.height)
            let onDiv = NSRect(x: sidebarWidth, y: 0, width: 1, height: b.height)

            CATransaction.begin()
            CATransaction.setDisableActions(true)
            sidebarHost.isHidden = false
            divider.isHidden = false
            if detailHost.frame != fullDet { detailHost.frame = fullDet }
            if sidebarHost.frame != onSide { sidebarHost.frame = onSide }
            if divider.frame != onDiv { divider.frame = onDiv }
            CATransaction.commit()

            CATransaction.begin()
            CATransaction.setCompletionBlock { [weak self] in
                guard let self, self.animationGeneration == gen else { return }
                CATransaction.begin()
                CATransaction.setDisableActions(true)
                self.detailHost.layer?.removeAnimation(forKey: "slide")
                self.applyInstantFrames()
                CATransaction.commit()
                self.isAnimating = false
            }
            for view in [sidebarHost, divider] as [NSView] {
                let anim = CABasicAnimation(keyPath: "transform.translation.x")
                anim.fromValue = currentSidebarX
                anim.toValue = 0
                anim.duration = dur
                anim.timingFunction = timing
                view.layer?.add(anim, forKey: "slide")
            }
            let detailAnim = CABasicAnimation(keyPath: "transform.translation.x")
            detailAnim.fromValue = currentDetailLeft
            detailAnim.toValue = sidebarWidth
            detailAnim.duration = dur
            detailAnim.timingFunction = timing
            detailAnim.fillMode = .forwards
            detailAnim.isRemovedOnCompletion = false
            detailHost.layer?.add(detailAnim, forKey: "slide")
            CATransaction.commit()
        }
    }
}

struct SmoothSplitView<Sidebar: View, Detail: View>: NSViewRepresentable {
    let sidebarState: SidebarState
    let sidebarWidth: CGFloat
    let makeSidebar: () -> Sidebar
    let makeDetail: () -> Detail

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: SmoothSplitContainerView, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 920, height: proposal.height ?? 580)
    }

    func makeNSView(context: Context) -> SmoothSplitContainerView {
        let sideHost = NSHostingView(rootView: makeSidebar())
        sideHost.sizingOptions = []
        let detHost = NSHostingView(rootView: makeDetail())
        detHost.sizingOptions = []
        let container = SmoothSplitContainerView(
            sidebar: sideHost,
            detail: detHost,
            sidebarWidth: sidebarWidth,
            isVisible: sidebarState.isVisible
        )
        sidebarState.splitView = container
        return container
    }

    func updateNSView(_ nsView: SmoothSplitContainerView, context: Context) {
        if sidebarState.splitView == nil {
            sidebarState.splitView = nsView
        }
    }
}
