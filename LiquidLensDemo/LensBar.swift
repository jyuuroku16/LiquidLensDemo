import UIKit

/// A trackless selection bar that hosts `_UILiquidLensView` directly, the way
/// UITabBar's floating platter does: the lens itself is the platter.
final class LensBar: UIView {
    @MainActor
    private final class Slot {
        let imageView = UIImageView()
    }

    private let symbols: [String]
    private let isDark: Bool

    private let lensHost = UIView()
    private var lens: UIView?

    /// Fully tinted copy that the lens lifts and refracts through its glass.
    private let tintedContent = UIView()
    /// Idle copy below the lens, with the platter's shape punched out of it.
    private let idleContent = UIView()
    private let idleHole = CAShapeLayer()
    private var idleSlots: [Slot] = []
    private var tintedSlots: [Slot] = []

    private var selectedIndex = 1
    private var isScrubbing = false
    private var animationGeneration = 0
    private var autoTimer: Timer?
    private var holeLink: CADisplayLink?

    private let platterHeight: CGFloat = 48

    /// Demo aid for screen recording only; off unless launched with `-LensAutoPlay YES`.
    private static var autoPlayEnabled: Bool {
        UserDefaults.standard.bool(forKey: "LensAutoPlay")
    }

    init(symbols: [String], isDark: Bool) {
        self.symbols = symbols
        self.isDark = isDark
        super.init(frame: .zero)
        backgroundColor = .clear

        tintedContent.isUserInteractionEnabled = false
        tintedContent.clipsToBounds = true
        tintedContent.layer.zPosition = 0
        addSubview(tintedContent)

        idleContent.isUserInteractionEnabled = false
        idleContent.backgroundColor = .clear
        idleContent.layer.zPosition = 20
        idleHole.fillColor = UIColor.white.cgColor
        idleHole.fillRule = .evenOdd
        idleContent.layer.mask = idleHole
        addSubview(idleContent)

        lensHost.isUserInteractionEnabled = false
        lensHost.layer.zPosition = 30
        addSubview(lensHost)

        if let lens = makeLens() {
            lens.isUserInteractionEnabled = false
            lens.layer.zPosition = 10
            lensHost.addSubview(lens)
            self.lens = lens
        }

        for symbol in symbols {
            idleSlots.append(makeIdleSlot(symbol: symbol))
            tintedSlots.append(makeTintedSlot(symbol: symbol))
        }
        // The lens portals the tinted copy through its glass. The idle copy below
        // it has the platter punched out, so only the lens area shows the tint.
        lens?.perform(NSSelectorFromString("setLiftedContentView:"), with: tintedContent)

        addGestureRecognizer(UITapGestureRecognizer(target: self, action: #selector(handleTap(_:))))
        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        addGestureRecognizer(pan)
    }

    required init?(coder: NSCoder) { fatalError() }

    private func makeIdleSlot(symbol: String) -> Slot {
        let slot = Slot()
        guard let base = UIImage(systemName: symbol) else { return slot }
        slot.imageView.image = base.withTintColor(Self.idleTint, renderingMode: .alwaysOriginal)
        slot.imageView.contentMode = .scaleAspectFit
        slot.imageView.isUserInteractionEnabled = false
        idleContent.addSubview(slot.imageView)
        return slot
    }

    private func makeTintedSlot(symbol: String) -> Slot {
        let slot = Slot()
        guard let base = UIImage(systemName: symbol) else { return slot }
        slot.imageView.image = RainbowGlyph.image(for: base)
        slot.imageView.contentMode = .scaleAspectFit
        slot.imageView.isUserInteractionEnabled = false
        tintedContent.addSubview(slot.imageView)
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
        tintedContent.frame = bounds
        idleContent.frame = bounds

        for (index, slot) in idleSlots.enumerated() {
            let center = CGPoint(x: (CGFloat(index) + 0.5) * slotWidth, y: bounds.midY)
            slot.imageView.bounds = CGRect(x: 0, y: 0, width: 28, height: 28)
            slot.imageView.center = center
            tintedSlots[index].imageView.bounds = CGRect(x: 0, y: 0, width: 28, height: 28)
            tintedSlots[index].imageView.center = center
        }

        guard let lens else {
            idleContent.layer.mask = nil
            return
        }
        guard !isScrubbing, lens.layer.animation(forKey: "position") == nil else { return }
        lens.frame = platterFrame(for: selectedIndex)
        updateGlassPlacement()
        updateIdleHole()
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
            updateGlassPlacement()
            updateIdleHole()
            stopHoleTracking()
            return
        }

        startHoleTracking()
        setLifted(true, animated: true)

        // UITabBar covers any distance in roughly a third of a second and hops
        // slot by slot: each step stretches across the gap and then lands. The
        // plate never grows past one extra slot, so a long jump stays liquid
        // instead of turning into a bar-wide pill.
        let keyframes = travelKeyframes(from: lens.frame, to: target)
        UIView.animateKeyframes(
            withDuration: 0.3,
            delay: 0,
            options: [.calculationModeLinear, .beginFromCurrentState, .allowUserInteraction]
        ) {
            for keyframe in keyframes {
                UIView.addKeyframe(
                    withRelativeStartTime: keyframe.start,
                    relativeDuration: keyframe.duration
                ) {
                    lens.frame = keyframe.frame
                }
            }
        } completion: { [weak self] _ in
            guard let self, self.animationGeneration == generation else { return }
            self.setLifted(false, animated: false)
            self.stopHoleTracking()
        }
    }

    private struct TravelKeyframe {
        let start: CGFloat
        let duration: CGFloat
        let frame: CGRect
    }

    /// Samples the travel as a stretched platter that pulses once per slot
    /// crossed. Width is capped at one extra slot, so a long jump hops the way
    /// UITabBar's platter does instead of stretching across the whole bar.
    private func travelKeyframes(from start: CGRect, to end: CGRect) -> [TravelKeyframe] {
        let delta = end.midX - start.midX
        let distance = abs(delta)
        guard distance > 1 else {
            return [TravelKeyframe(start: 0, duration: 1, frame: end)]
        }

        let stepCount = max(Int((distance / max(slotWidth, 1)).rounded()), 1)
        let extraWidth = min(min(slotWidth, distance), max(bounds.width - start.width, 0))
        let samples = stepCount * 5
        let sampleSpan = 1 / CGFloat(samples)
        var keyframes: [TravelKeyframe] = []

        for sample in 1...samples {
            let progress = CGFloat(sample) / CGFloat(samples)
            let eased = 1 - pow(1 - progress, 2.2)

            // The platter pulses once per slot crossed: it swells mid-step and
            // lands at its resting width, so long jumps read as hops.
            let stepPhase = progress * CGFloat(stepCount)
            let pulse = sin(.pi * (stepPhase - floor(stepPhase)))
            let width = start.width + extraWidth * pulse
            let centerX = start.midX + delta * eased

            keyframes.append(TravelKeyframe(
                start: CGFloat(sample - 1) * sampleSpan,
                duration: sampleSpan,
                frame: CGRect(
                    x: centerX - width / 2,
                    y: start.minY,
                    width: width,
                    height: start.height
                )
            ))
        }
        return keyframes
    }

    private func updateGlassPlacement() {
        lens?.perform(NSSelectorFromString("updateGlassPlacementIfNeededWithAnimated:"), with: false)
    }

    private func updateIdleHole() {
        guard let lens else { return }
        let platter = (lens.layer.presentation()?.frame ?? lens.frame).insetBy(dx: -1, dy: -1)
        let path = UIBezierPath(rect: idleContent.bounds)
        path.append(UIBezierPath(roundedRect: platter, cornerRadius: platter.height / 2))
        idleHole.frame = idleContent.bounds
        idleHole.path = path.cgPath
    }

    private func startHoleTracking() {
        guard holeLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(stepHole))
        link.add(to: .main, forMode: .common)
        holeLink = link
    }

    private func stopHoleTracking() {
        holeLink?.invalidate()
        holeLink = nil
        updateIdleHole()
    }

    @objc private func stepHole() {
        updateIdleHole()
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
            holeLink?.invalidate()
            holeLink = nil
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
            startHoleTracking()
            setLifted(true, animated: true)
        case .changed:
            let width = platterFrame(for: 0).width
            let x = min(max(location.x - width / 2, 0), bounds.width - width)
            lens.frame = CGRect(x: x, y: (bounds.height - platterHeight) / 2, width: width, height: platterHeight)
            updateGlassPlacement()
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
                with: makeRestingBackground()
              )?.takeUnretainedValue() as? UIView
        else { return nil }

        // Values and configuration match UITabBar's floating platter.
        setInt(1, "setStyle:", on: lens)
        setInt(1, "setLiftedContentMode:", on: lens)
        setBool(true, "setWarpsContentBelow:", on: lens)
        return lens
    }

    private func makeRestingBackground() -> UIView {
        if isDark {
            // UITabBar's dark fill nearly disappears on this card, so lift it slightly.
            let view = UIView(frame: .zero)
            view.backgroundColor = UIColor(white: 1, alpha: 0.14)
            return view
        }
        // Same backdrop view UITabBar uses for the platter's resting fill.
        if let cls = NSClassFromString("_UITabSelectionView") as? UIView.Type {
            return cls.init(frame: .zero)
        }
        let fallback = UIView(frame: CGRect(x: 0, y: 0, width: 10, height: 10))
        fallback.backgroundColor = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor(white: 0, alpha: 0.28)
                : UIColor(white: 0, alpha: 0.08)
        }
        return fallback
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
