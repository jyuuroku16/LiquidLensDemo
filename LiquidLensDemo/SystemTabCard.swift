import UIKit

/// Hosts a real UITabBarController so the demo can show Apple's own floating
/// tab bar (which contains `_UILiquidLensView` per item) as ground truth.
final class SystemTabCard: UIView {
    let tabController = UITabBarController()
    let contentHost = UIView()

    init(title: String) {
        super.init(frame: .zero)
        overrideUserInterfaceStyle = .light
        backgroundColor = UIColor(white: 0.97, alpha: 1)
        layer.cornerRadius = 26
        layer.cornerCurve = .continuous
        layer.borderWidth = 1 / UIScreen.main.scale
        layer.borderColor = UIColor.separator.withAlphaComponent(0.3).cgColor
        clipsToBounds = true

        let label = UILabel()
        label.text = title
        label.font = .systemFont(ofSize: 12, weight: .semibold)
        label.textColor = .secondaryLabel
        label.translatesAutoresizingMaskIntoConstraints = false
        addSubview(label)

        contentHost.translatesAutoresizingMaskIntoConstraints = false
        contentHost.layer.cornerRadius = 18
        contentHost.layer.cornerCurve = .continuous
        contentHost.clipsToBounds = true
        addSubview(contentHost)

        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: 12),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 16),
            contentHost.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 8),
            contentHost.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 8),
            contentHost.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -8),
            contentHost.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),
        ])

        let first = MockFeedViewController(tint: UIColor(red: 0.98, green: 0.72, blue: 0.35, alpha: 1), index: 0)
        first.tabBarItem = UITabBarItem(title: nil, image: UIImage(systemName: "house"), selectedImage: nil)
        let second = MockFeedViewController(tint: UIColor(red: 0.55, green: 0.78, blue: 0.98, alpha: 1), index: 1)
        second.tabBarItem = UITabBarItem(title: nil, image: UIImage(systemName: "magnifyingglass"), selectedImage: nil)
        let third = MockFeedViewController(tint: UIColor(red: 0.74, green: 0.68, blue: 0.98, alpha: 1), index: 2)
        third.tabBarItem = UITabBarItem(title: nil, image: UIImage(systemName: "square.grid.2x2"), selectedImage: nil)
        let fourth = MockFeedViewController(tint: UIColor(red: 0.62, green: 0.90, blue: 0.72, alpha: 1), index: 3)
        fourth.tabBarItem = UITabBarItem(title: nil, image: UIImage(systemName: "ellipsis.bubble"), selectedImage: nil)

        tabController.viewControllers = [first, second, third, fourth]
        tabController.selectedIndex = 1
        tabController.view.translatesAutoresizingMaskIntoConstraints = false
        contentHost.addSubview(tabController.view)
        NSLayoutConstraint.activate([
            tabController.view.topAnchor.constraint(equalTo: contentHost.topAnchor),
            tabController.view.leadingAnchor.constraint(equalTo: contentHost.leadingAnchor),
            tabController.view.trailingAnchor.constraint(equalTo: contentHost.trailingAnchor),
            tabController.view.bottomAnchor.constraint(equalTo: contentHost.bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError() }
}

final class MockFeedViewController: UIViewController {
    private let tint: UIColor
    private let index: Int

    init(tint: UIColor, index: Int) {
        self.tint = tint
        self.index = index
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = UIColor(white: 0.99, alpha: 1)

        let glowView = GradientHostView()
        glowView.colors = [tint.withAlphaComponent(0.35), tint.withAlphaComponent(0)]
        glowView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(glowView)

        let title = UILabel()
        title.text = ["Home", "Search", "Library", "More"][index]
        title.font = .systemFont(ofSize: 17, weight: .semibold)
        title.textColor = .label

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 8
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        for row in 0..<3 {
            let bar = UIView()
            bar.backgroundColor = UIColor.black.withAlphaComponent(0.05 + 0.02 * CGFloat(row))
            bar.layer.cornerRadius = 8
            bar.layer.cornerCurve = .continuous
            bar.translatesAutoresizingMaskIntoConstraints = false
            bar.heightAnchor.constraint(equalToConstant: 16).isActive = true
            bar.widthAnchor.constraint(equalToConstant: CGFloat(180 - row * 30)).isActive = true
            stack.addArrangedSubview(bar)
        }

        let heading = UIStackView(arrangedSubviews: [title, stack])
        heading.axis = .vertical
        heading.alignment = .leading
        heading.spacing = 14
        heading.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(heading)

        NSLayoutConstraint.activate([
            glowView.topAnchor.constraint(equalTo: view.topAnchor),
            glowView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            glowView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            glowView.heightAnchor.constraint(equalTo: view.heightAnchor, multiplier: 0.55),
            heading.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 22),
            heading.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 20),
            heading.trailingAnchor.constraint(lessThanOrEqualTo: view.trailingAnchor, constant: -20),
        ])
    }
}

final class GradientHostView: UIView {
    private let gradientLayer = CAGradientLayer()
    var colors: [UIColor] = [] {
        didSet {
            gradientLayer.colors = colors.map(\.cgColor)
            gradientLayer.startPoint = CGPoint(x: 0.5, y: 0)
            gradientLayer.endPoint = CGPoint(x: 0.5, y: 1)
        }
    }

    override init(frame: CGRect) {
        super.init(frame: frame)
        layer.addSublayer(gradientLayer)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func layoutSubviews() {
        super.layoutSubviews()
        gradientLayer.frame = bounds
    }
}
