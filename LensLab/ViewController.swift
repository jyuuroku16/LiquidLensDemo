import UIKit

final class ViewController: UIViewController {
    private let symbols = ["aspectratio", "rainbow", "pencil", "wand.and.stars"]

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemGroupedBackground

        let scroll = UIScrollView()
        scroll.alwaysBounceVertical = true
        scroll.showsVerticalScrollIndicator = false
        scroll.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scroll)

        let title = UILabel()
        title.text = "_UILiquidLensView"
        title.font = .systemFont(ofSize: 26, weight: .bold)
        title.textColor = .label

        let subtitle = UILabel()
        subtitle.text = "Private UIKit liquid-lens platter · no outer track · rainbow tint on the selected glyph"
        subtitle.font = .systemFont(ofSize: 13)
        subtitle.textColor = .secondaryLabel
        subtitle.numberOfLines = 0

        let systemCard = SystemTabCard(title: "System · UITabBarController")
        let lightCard = BarCard(
            title: "Custom · light",
            isDark: false,
            fillColor: .white,
            showsHairline: true,
            symbols: symbols
        )
        let darkCard = BarCard(
            title: "Custom · dark",
            isDark: true,
            fillColor: UIColor(white: 1, alpha: 0.15),
            showsHairline: false,
            symbols: symbols
        )

        let caption = UILabel()
        caption.text = "Tap or drag across the bar. The platter stretches between items while it travels, and a glyph only turns rainbow while the lens actually covers it."
        caption.font = .systemFont(ofSize: 12)
        caption.textColor = .tertiaryLabel
        caption.numberOfLines = 0

        let stack = UIStackView(arrangedSubviews: [title, subtitle, systemCard, lightCard, darkCard, caption])
        stack.axis = .vertical
        stack.spacing = 16
        stack.setCustomSpacing(4, after: title)
        stack.setCustomSpacing(20, after: subtitle)
        stack.translatesAutoresizingMaskIntoConstraints = false
        scroll.addSubview(stack)

        NSLayoutConstraint.activate([
            scroll.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scroll.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scroll.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            scroll.bottomAnchor.constraint(equalTo: view.bottomAnchor),

            stack.topAnchor.constraint(equalTo: scroll.contentLayoutGuide.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: scroll.frameLayoutGuide.leadingAnchor, constant: 22),
            stack.trailingAnchor.constraint(equalTo: scroll.frameLayoutGuide.trailingAnchor, constant: -22),
            stack.bottomAnchor.constraint(equalTo: scroll.contentLayoutGuide.bottomAnchor, constant: -36),

            systemCard.heightAnchor.constraint(equalToConstant: 296),
            lightCard.heightAnchor.constraint(equalToConstant: 218),
            darkCard.heightAnchor.constraint(equalToConstant: 218),
        ])

        addChild(systemCard.tabController)
        systemCard.tabController.didMove(toParent: self)
        systemCard.tabController.view.setNeedsLayout()
    }
}

final class BarCard: UIView {
    init(title: String, isDark: Bool, fillColor: UIColor?, showsHairline: Bool, symbols: [String]) {
        super.init(frame: .zero)
        overrideUserInterfaceStyle = isDark ? .dark : .light
        backgroundColor = isDark ? UIColor(white: 0.045, alpha: 1) : UIColor(white: 0.99, alpha: 1)
        layer.cornerRadius = 26
        layer.cornerCurve = .continuous
        layer.borderWidth = 1 / UIScreen.main.scale
        layer.borderColor = UIColor.separator.withAlphaComponent(0.35).cgColor

        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 12, weight: .semibold)
        label.textColor = .secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false

        let bubbles = UIStackView()
        bubbles.axis = .vertical
        bubbles.spacing = 7
        bubbles.alignment = .fill
        bubbles.translatesAutoresizingMaskIntoConstraints = false

        for (index, width) in [196.0, 132.0].enumerated() {
            let holder = UIView()
            holder.translatesAutoresizingMaskIntoConstraints = false
            let bubble = UIView()
            bubble.backgroundColor = UIColor { traits in
                traits.userInterfaceStyle == .dark
                    ? UIColor.white.withAlphaComponent(0.07)
                    : UIColor.black.withAlphaComponent(0.045)
            }
            bubble.layer.cornerRadius = 9
            bubble.layer.cornerCurve = .continuous
            bubble.translatesAutoresizingMaskIntoConstraints = false
            holder.addSubview(bubble)
            NSLayoutConstraint.activate([
                bubble.topAnchor.constraint(equalTo: holder.topAnchor),
                bubble.bottomAnchor.constraint(equalTo: holder.bottomAnchor),
                bubble.heightAnchor.constraint(equalToConstant: 15),
                bubble.widthAnchor.constraint(equalToConstant: width),
                index == 0
                    ? bubble.leadingAnchor.constraint(equalTo: holder.leadingAnchor)
                    : bubble.trailingAnchor.constraint(equalTo: holder.trailingAnchor),
            ])
            bubbles.addArrangedSubview(holder)
        }

        let composer = ComposerMockView()
        composer.translatesAutoresizingMaskIntoConstraints = false

        let bar = LensBar(symbols: symbols, fillColor: fillColor, showsHairline: showsHairline)
        bar.translatesAutoresizingMaskIntoConstraints = false

        addSubview(label)
        addSubview(bubbles)
        addSubview(composer)
        addSubview(bar)

        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: 14),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),

            bubbles.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 14),
            bubbles.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 18),
            bubbles.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -18),

            composer.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            composer.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            composer.bottomAnchor.constraint(equalTo: bar.topAnchor, constant: -4),
            composer.heightAnchor.constraint(equalToConstant: 42),

            bar.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            bar.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            bar.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -6),
            bar.heightAnchor.constraint(equalToConstant: 62),
        ])

    }

    required init?(coder: NSCoder) { fatalError() }
}

final class ComposerMockView: UIView {
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor { traits in
            traits.userInterfaceStyle == .dark
                ? UIColor.white.withAlphaComponent(0.07)
                : UIColor.black.withAlphaComponent(0.035)
        }
        layer.cornerRadius = 21
        layer.cornerCurve = .continuous

        let plus = UIImageView(image: UIImage(systemName: "plus"))
        plus.tintColor = .label
        plus.contentMode = .scaleAspectFit

        let placeholder = UILabel()
        placeholder.text = "有问题，随便问"
        placeholder.font = .systemFont(ofSize: 15)
        placeholder.textColor = .secondaryLabel
        placeholder.textAlignment = .center

        let mic = UIImageView(image: UIImage(systemName: "mic"))
        mic.tintColor = .label
        mic.contentMode = .scaleAspectFit

        for subview in [plus, placeholder, mic] {
            subview.translatesAutoresizingMaskIntoConstraints = false
            addSubview(subview)
        }

        NSLayoutConstraint.activate([
            plus.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            plus.centerYAnchor.constraint(equalTo: centerYAnchor),
            plus.widthAnchor.constraint(equalToConstant: 17),
            plus.heightAnchor.constraint(equalToConstant: 17),

            mic.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -16),
            mic.centerYAnchor.constraint(equalTo: centerYAnchor),
            mic.widthAnchor.constraint(equalToConstant: 16),
            mic.heightAnchor.constraint(equalToConstant: 16),

            placeholder.centerXAnchor.constraint(equalTo: centerXAnchor),
            placeholder.centerYAnchor.constraint(equalTo: centerYAnchor),
            placeholder.leadingAnchor.constraint(greaterThanOrEqualTo: plus.trailingAnchor, constant: 10),
            placeholder.trailingAnchor.constraint(lessThanOrEqualTo: mic.leadingAnchor, constant: -10),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }
}
