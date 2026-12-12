import UIKit

/// A trackless selection bar that hosts `_UILiquidLensView` directly, the way
/// UITabBar's floating platter does: the lens itself is the platter.
final class LensBar: UIView {
    @MainActor
    private final class Slot {
        let gray = UIImageView()
        let rainbow = UIImageView()
    }

    private let symbols: [String]
    private let fillColor: UIColor?
    private let showsHairline: Bool

    private let lensHost = UIView()
    private var lens: UIView?
    private var platterFill: UIView?
    private var platterOutline: UIView?

    private var slots: [Slot] = []
    private let liftedContent = UIView()
    private var liftedSlots: [Slot] = []

    private var selectedIndex = 1
    private var isScrubbing = false
    private var animationGeneration = 0
    private var autoTimer: Timer?
    private var tintLink: CADisplayLink?

    private let platterHeight: CGFloat = 48

    /// Demo aid for screen recording only; off unless launched with `-LensAutoPlay YES`.
    private static var autoPlayEnabled: Bool {
        UserDefaults.standard.bool(forKey: "LensAutoPlay")
    }

    init(symbols: [String], fillColor: UIColor?, showsHairline: Bool) {
        self.symbols = symbols
        self.fillColor = fillColor
        self.showsHairline = showsHairline
        super.init(frame: .zero)
        backgroundColor = .clear

        lensHost.isUserInteractionEnabled = false
        addSubview(lensHost)

        if let lens = makeLens() {
            lens.isUserInteractionEnabled = false
            lens.layer.zPosition = 10
            lensHost.addSubview(lens)
            self.lens = lens
        }

        if showsHairline {
            let outline = UIView()
            outline.isUserInteractionEnabled = false
            outline.layer.zPosition = 14
            outline.backgroundColor = .clear
            outline.layer.borderWidth = 1
            outline.layer.borderColor = UIColor.black.withAlphaComponent(0.07).cgColor
            addSubview(outline)
            platterOutline = outline
        }

        if let fillColor {
            let fill = UIView()
            fill.isUserInteractionEnabled = false
            fill.layer.zPosition = 15
            fill.backgroundColor = fillColor
            fill.layer.shadowColor = UIColor.black.cgColor
            fill.layer.shadowOpacity = showsHairline ? 0.10 : 0
            fill.layer.shadowRadius = 9
            fill.layer.shadowOffset = CGSize(width: 0, height: 3)
            addSubview(fill)
            platterFill = fill
        }

        // The lens needs a copy of the bar content to punch out of its glass;
        // without it the platter masks whatever icon it overlaps.
        liftedContent.isUserInteractionEnabled = false
        liftedContent.backgroundColor = .clear
        addSubview(liftedContent)

        for symbol in symbols {
            slots.append(makeSlot(symbol: symbol, in: self, zPosition: 20))
            liftedSlots.append(makeSlot(symbol: symbol, in: liftedContent, zPosition: 0))
        }
        lens?.perform(NSSelectorFromString("setLiftedContentView:"), with: liftedContent)

        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap(_:))))
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        addGestureRecognizer(pan)
    }

    required init?(coder: NSCoder) { fatalError() }

    private func makeSlot(symbol: String, in container: UIView, zPosition: CGFloat) -> Slot {
        let slot = Slot()
        guard let base = UIImage(systemName: symbol) else { return slot }
        slot.gray.image = base.withTintColor(Self.idleTint, renderingMode: .alwaysOriginal)
        slot.rainbow.image = RainbowGlyph.image(for: base)
        slot.rainbow.alpha = 0
        for imageView in [slot.gray, slot.rainbow] {
            imageView.contentMode = .scaleAspectFit
            imageView.isUserInteractionEnabled = false
            imageView.layer.zPosition = zPosition
            container.addSubview(imageView)
        }
        return slot
    }

    // MARK: - Geometry

    private var slotWidth: CGFloat {
        bounds.width / CGFloat(max(symbols.count, 1))
    }

    private func platterFrame(for index: Int) -> CGRect {
        let width = max(slotWidth - 6, platterHeight + 12)
        let centerX = (CGFloat(index) + 0.5) * slotWidth
        return CGRect(
            x: centerX - width / 2,
            y: (bounds.height - platterHeight) / 2,
            width: width,
            height: platterHeight
        )
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        lensHost.frame = bounds
        liftedContent.frame = bounds

        for (index, slot) in slots.enumerated() {
            let center = CGPoint(x: (CGFloat(index) + 0.5) * slotWidth, y: bounds.midY)
            for imageView in [slot.gray, slot.rainbow, liftedSlots[index].gray, liftedSlots[index].rainbow] {
                imageView.bounds = CGRect(x: 0, y: 0, width: 28, height: 28)
                imageView.center = center
            }
        }

        guard let lens, !isScrubbing, lens.layer.animation(forKey: "position") == nil else { return }
        lens.frame = platterFrame(for: selectedIndex)
        updateTint()
    }

    // MARK: - Selection

    private func select(_ index: Int, animated: Bool) {
        guard let lens else { return }
        selectedIndex = index
        guard !isScrubbing else { return }

        animationGeneration += 1
        let generation = animationGeneration
        let target = platterFrame(for: index)

        guard animated, lens.frame != target else {
            lens.frame = target
            lens.perform(NSSelectorFromString("updateGlassPlacementIfNeededWithAnimated:"), with: false)
            updateTint()
            return
        }

        setLifted(true, animated: true)
        let bridge = bridgedFrame(from: lens.frame, to: target)
        startTintTracking(duration: 0.62)
        UIView.animate(
            withDuration: 0.15,
            delay: 0,
            options: [.curveEaseOut, .beginFromCurrentState, .allowUserInteraction],
            animations: { lens.frame = bridge },
            completion: { [weak self] _ in
                guard let self, self.animationGeneration == generation else { return }
                UIView.animate(
                    withDuration: 0.3,
                    delay: 0,
                    usingSpringWithDamping: 0.72,
                    initialSpringVelocity: 0.35,
                    options: [.beginFromCurrentState, .allowUserInteraction],
                    animations: { lens.frame = target },
                    completion: { [weak self] _ in
                        guard let self, self.animationGeneration == generation else { return }
                        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                            guard self.animationGeneration == generation, !self.isScrubbing else { return }
                            self.setLifted(false, animated: true)
                            self.startTintTracking(duration: 0.35)
                        }
                    }
                )
            }
        )
    }

    /// The platter stretches to bridge both slot centres while it travels.
    private func bridgedFrame(from start: CGRect, to end: CGRect) -> CGRect {
        let minX = min(start.minX, end.minX)
        let maxX = max(start.maxX, end.maxX)
        let squash: CGFloat = 5
        return CGRect(
            x: minX,
            y: start.midY - (platterHeight - squash) / 2,
            width: max(maxX - minX, start.width),
            height: platterHeight - squash
        )
    }

    // MARK: - Tint follows the platter

    private func startTintTracking(duration: TimeInterval) {
        tintLink?.invalidate()
        let link = CADisplayLink(target: self, selector: #selector(stepTint))
        link.add(to: .main, forMode: .common)
        tintLink = link
        DispatchQueue.main.asyncAfter(deadline: .now() + duration) { [weak self] in
            guard let self else { return }
            self.tintLink?.invalidate()
            self.tintLink = nil
            self.updateTint()
        }
    }

    @objc private func stepTint() {
        updateTint()
    }

    private func updateTint() {
        guard let lens else { return }
        let platter = lens.layer.presentation()?.frame ?? lens.frame
        updatePlatterChrome(platter)
        for (index, slot) in slots.enumerated() {
            let alpha = intersectionRatio(platter, slot.gray.frame)
            slot.rainbow.alpha = alpha
            liftedSlots[index].rainbow.alpha = alpha
        }
    }

    private func updatePlatterChrome(_ platter: CGRect) {
        if let fill = platterFill {
            fill.frame = platter.insetBy(dx: 3, dy: 3)
            let radius = fill.frame.height / 2
            fill.layer.cornerRadius = radius
            fill.layer.shadowPath = UIBezierPath(roundedRect: fill.bounds, cornerRadius: radius).cgPath
        }
        if let outline = platterOutline {
            outline.frame = platter.insetBy(dx: 0.5, dy: 0.5)
            outline.layer.cornerRadius = outline.frame.height / 2
        }
    }

    private func intersectionRatio(_ lhs: CGRect, _ rhs: CGRect) -> CGFloat {
        let hit = lhs.intersection(rhs)
        guard !hit.isNull, rhs.width > 0 else { return 0 }
        let horizontal = min(hit.width / rhs.width, 1)
        let vertical = min(hit.height / rhs.height, 1)
        return max(0, min(1, horizontal * vertical))
    }

    // MARK: - Demo auto advance

    private func scheduleAutoAdvance(after delay: TimeInterval) {
        guard Self.autoPlayEnabled else { return }
        autoTimer?.invalidate()
        autoTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self, self.window != nil, !self.isScrubbing else { return }
                self.select((self.selectedIndex + 1) % self.symbols.count, animated: true)
                self.scheduleAutoAdvance(after: 2.2)
            }
        }
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window == nil {
            autoTimer?.invalidate()
            autoTimer = nil
            tintLink?.invalidate()
            tintLink = nil
        } else {
            scheduleAutoAdvance(after: 1.0)
        }
    }

    // MARK: - Gestures

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        select(index(at: gesture.location(in: self)), animated: true)
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        guard let lens else { return }
        let location = gesture.location(in: self)

        switch gesture.state {
        case .began:
            isScrubbing = true
            animationGeneration += 1
            autoTimer?.invalidate()
            setLifted(true, animated: true)
            startTintTracking(duration: 600)
        case .changed:
            let width = platterFrame(for: 0).width
            let x = min(max(location.x - width / 2, 0), bounds.width - width)
            lens.frame = CGRect(x: x, y: (bounds.height - platterHeight) / 2, width: width, height: platterHeight)
            lens.perform(NSSelectorFromString("updateGlassPlacementIfNeededWithAnimated:"), with: false)
            updateTint()
        case .ended, .cancelled:
            isScrubbing = false
            select(index(at: location), animated: true)
            scheduleAutoAdvance(after: 2.6)
        default:
            break
        }
    }

    private func index(at point: CGPoint) -> Int {
        min(max(Int(point.x / max(slotWidth, 1)), 0), symbols.count - 1)
    }

    // MARK: - Private lens API

    private static var idleTint: UIColor {
        UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(white: 0.66, alpha: 1)
                : UIColor(white: 0.42, alpha: 1)
        }
    }

    private func makeLens() -> UIView? {
        guard #available(iOS 26.0, *) else { return nil }
        guard let cls = NSClassFromString("_UILiquidLensView") as AnyObject as? NSObjectProtocol,
              let alloc = cls.perform(NSSelectorFromString("alloc"))?.takeUnretainedValue() as? NSObject,
              let lens = alloc.perform(
                NSSelectorFromString("initWithRestingBackground:"),
                with: UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
              )?.takeUnretainedValue() as? UIView
        else { return nil }

        setInt(1, "setStyle:", on: lens)
        setInt(1, "setLiftedContentMode:", on: lens)
        setBool(true, "setWarpsContentBelow:", on: lens)
        return lens
    }

    private func setLifted(_ lifted: Bool, animated: Bool) {
        guard let lens else { return }
        let selector = NSSelectorFromString("setLifted:animated:alongsideAnimations:completion:")
        guard let method = lens.method(for: selector) else { return }
        typealias Function = @convention(c) (AnyObject, Selector, Bool, Bool, (@convention(block) () -> Void)?, (@convention(block) () -> Void)?) -> Void
        unsafeBitCast(method, to: Function.self)(lens, selector, lifted, animated, nil, nil)
    }

    private func setInt(_ value: Int32, _ name: String, on object: NSObject) {
        let selector = NSSelectorFromString(name)
        guard let method = object.method(for: selector) else { return }
        typealias Function = @convention(c) (AnyObject, Selector, Int32) -> Void
        unsafeBitCast(method, to: Function.self)(object, selector, value)
    }

    private func setBool(_ value: Bool, _ name: String, on object: NSObject) {
        let selector = NSSelectorFromString(name)
        guard let method = object.method(for: selector) else { return }
        typealias Function = @convention(c) (AnyObject, Selector, Bool) -> Void
        unsafeBitCast(method, to: Function.self)(object, selector, value)
    }
}

@MainActor
enum RainbowGlyph {
    static let size = CGSize(width: 30, height: 30)

    static func image(for image: UIImage) -> UIImage? {
        guard image.size.width > 0, image.size.height > 0 else { return nil }
        let rect = CGRect(origin: .zero, size: size)
        let format = UIGraphicsImageRendererFormat()
        format.scale = UIScreen.main.scale
        format.opaque = false
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            let cgContext = context.cgContext
            let white = image.withTintColor(.white, renderingMode: .alwaysOriginal)
            let scale = min(size.width / image.size.width, size.height / image.size.height)
            let drawSize = CGSize(width: image.size.width * scale, height: image.size.height * scale)
            white.draw(in: CGRect(
                x: (size.width - drawSize.width) / 2,
                y: (size.height - drawSize.height) / 2,
                width: drawSize.width,
                height: drawSize.height
            ))
            cgContext.setBlendMode(.sourceIn)
            guard let gradient = CGGradient(
                colorsSpace: CGColorSpaceCreateDeviceRGB(),
                colors: colors.map(\.cgColor) as CFArray,
                locations: nil
            ) else { return }
            cgContext.drawLinearGradient(
                gradient,
                start: CGPoint(x: rect.minX, y: rect.midY),
                end: CGPoint(x: rect.maxX, y: rect.midY),
                options: []
            )
        }
    }

    private static let colors: [UIColor] = [
        UIColor(red: 0.99, green: 0.22, blue: 0.31, alpha: 1),
        UIColor(red: 1.00, green: 0.53, blue: 0.12, alpha: 1),
        UIColor(red: 1.00, green: 0.85, blue: 0.18, alpha: 1),
        UIColor(red: 0.20, green: 0.80, blue: 0.42, alpha: 1),
        UIColor(red: 0.10, green: 0.70, blue: 0.95, alpha: 1),
        UIColor(red: 0.33, green: 0.42, blue: 0.96, alpha: 1),
        UIColor(red: 0.72, green: 0.28, blue: 0.90, alpha: 1),
    ]
}
