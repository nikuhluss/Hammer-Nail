//
//  AppShellViews.swift
//  Hammer + Nail
//
//  The parts of the screen that never go away: header, news ticker, tab bar,
//  plus the Build screen's quick buttons and sawdust layer.
//

import UIKit

// MARK: - News ticker

/// Scrolls one headline at a time. Tap for the next one.
final class NewsTickerView: UIControl {
    /// Returns the headline for a running index.
    var headline: ((Int) -> String)?

    private let label = DesignChrome.makeLabel(font: DesignTypography.rounded(.footnote, weight: .semibold, maximumPointSize: 16), color: DesignPalette.walnutSoft)
    private var index = Int.random(in: 0..<1_000)
    /// Stops the previous headline's completion from skipping the next one.
    private var generation = 0
    private var isRunning = false

    override init(frame: CGRect) {
        super.init(frame: frame)
        clipsToBounds = true
        label.numberOfLines = 1
        label.isAccessibilityElement = false
        addSubview(label)
        isAccessibilityElement = true
        accessibilityTraits = [.button, .updatesFrequently]
        accessibilityIdentifier = "newsTicker"
        accessibilityHint = "Shows the next headline"
        addAction(UIAction { [weak self] _ in self?.showNext() }, for: .touchUpInside)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard bounds.width > 0, !isRunning else { return }
        isRunning = true
        showNext()
    }

    func showNext() {
        guard let headline, bounds.width > 0 else { return }
        index += 1
        generation += 1
        let current = generation
        let text = headline(index)
        label.layer.removeAllAnimations()
        label.text = text
        accessibilityLabel = "News. \(text)"
        let size = label.sizeThatFits(CGSize(width: CGFloat.greatestFiniteMagnitude, height: bounds.height))
        let y = (bounds.height - size.height) / 2

        if DesignMotion.reduceMotion {
            label.frame = CGRect(x: 0, y: y, width: bounds.width, height: size.height)
            label.textAlignment = .center
            label.adjustsFontSizeToFitWidth = true
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self] in
                guard let self, self.generation == current else { return }
                self.showNext()
            }
            return
        }

        label.frame = CGRect(x: bounds.width, y: y, width: size.width, height: size.height)
        let speed: CGFloat = 48
        UIView.animate(
            withDuration: TimeInterval((bounds.width + size.width) / speed),
            delay: 0,
            options: [.curveLinear, .allowUserInteraction]
        ) {
            self.label.frame.origin.x = -size.width
        } completion: { [weak self] finished in
            guard let self, self.generation == current else { return }
            // Interrupted (app in background): wait a beat instead of spinning.
            DispatchQueue.main.asyncAfter(deadline: .now() + (finished ? 0 : 1)) { [weak self] in
                guard let self, self.generation == current else { return }
                self.showNext()
            }
        }
    }
}

// MARK: - Header

/// News, wallet, and speed. Visible on every tab.
final class ShellHeaderView: UIView {
    let ticker = NewsTickerView()
    let bucksLabel = ShellHeaderView.hudLabel(DesignTypography.rounded(.title1, weight: .heavy, maximumPointSize: 36), DesignPalette.walnut)
    let rateLabel = ShellHeaderView.hudLabel(DesignTypography.hudMeta(), DesignPalette.walnutSoft)

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = DesignPalette.card
        DesignShadow.softCard(on: layer)

        let line = UIView()
        line.backgroundColor = DesignPalette.borderStrong

        let tickerBand = UIView()
        tickerBand.backgroundColor = DesignPalette.parchment
        DesignChrome.applyContinuousCorners(tickerBand, radius: DesignRadius.chip)
        tickerBand.clipsToBounds = true
        ticker.translatesAutoresizingMaskIntoConstraints = false
        tickerBand.addSubview(ticker)

        let wallet = UIStackView(arrangedSubviews: [DesignArt.imageView(.coin, size: 32), bucksLabel])
        wallet.alignment = .center
        wallet.spacing = 6

        for child in [tickerBand, wallet, rateLabel, line] {
            child.translatesAutoresizingMaskIntoConstraints = false
            addSubview(child)
        }
        NSLayoutConstraint.activate([
            tickerBand.topAnchor.constraint(equalTo: safeAreaLayoutGuide.topAnchor, constant: 4),
            tickerBand.leadingAnchor.constraint(equalTo: safeAreaLayoutGuide.leadingAnchor, constant: 12),
            tickerBand.trailingAnchor.constraint(equalTo: safeAreaLayoutGuide.trailingAnchor, constant: -12),
            tickerBand.heightAnchor.constraint(equalToConstant: 26),
            ticker.topAnchor.constraint(equalTo: tickerBand.topAnchor),
            ticker.bottomAnchor.constraint(equalTo: tickerBand.bottomAnchor),
            ticker.leadingAnchor.constraint(equalTo: tickerBand.leadingAnchor, constant: 6),
            ticker.trailingAnchor.constraint(equalTo: tickerBand.trailingAnchor, constant: -6),

            wallet.topAnchor.constraint(equalTo: tickerBand.bottomAnchor, constant: 4),
            wallet.centerXAnchor.constraint(equalTo: centerXAnchor),
            wallet.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
            rateLabel.topAnchor.constraint(equalTo: wallet.bottomAnchor),
            rateLabel.centerXAnchor.constraint(equalTo: centerXAnchor),
            rateLabel.leadingAnchor.constraint(greaterThanOrEqualTo: leadingAnchor, constant: 16),
            rateLabel.bottomAnchor.constraint(equalTo: bottomAnchor, constant: -8),

            line.leadingAnchor.constraint(equalTo: leadingAnchor),
            line.trailingAnchor.constraint(equalTo: trailingAnchor),
            line.bottomAnchor.constraint(equalTo: bottomAnchor),
            line.heightAnchor.constraint(equalToConstant: DesignStroke.hairline)
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    static func hudLabel(_ font: UIFont, _ color: UIColor) -> UILabel {
        let label = DesignChrome.makeLabel(font: font.withMonospacedDigits, color: color, alignment: .center)
        label.numberOfLines = 1
        label.adjustsFontSizeToFitWidth = true
        label.minimumScaleFactor = 0.6
        return label
    }
}

// MARK: - Tab bar

final class ShellTabBar: UIView {
    var onSelect: ((AppTab) -> Void)?
    private var buttons: [AppTab: UIButton] = [:]
    private var badges: [AppTab: UILabel] = [:]

    private(set) var selected: AppTab = .build

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = DesignPalette.card
        DesignShadow.softCard(on: layer)

        let line = UIView()
        line.backgroundColor = DesignPalette.borderStrong
        line.translatesAutoresizingMaskIntoConstraints = false
        addSubview(line)

        let row = UIStackView()
        row.distribution = .fillEqually
        row.translatesAutoresizingMaskIntoConstraints = false
        addSubview(row)
        for tab in AppTab.allCases { row.addArrangedSubview(makeButton(tab)) }

        NSLayoutConstraint.activate([
            line.topAnchor.constraint(equalTo: topAnchor),
            line.leadingAnchor.constraint(equalTo: leadingAnchor),
            line.trailingAnchor.constraint(equalTo: trailingAnchor),
            line.heightAnchor.constraint(equalToConstant: DesignStroke.hairline),
            row.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            row.centerXAnchor.constraint(equalTo: centerXAnchor),
            row.leadingAnchor.constraint(greaterThanOrEqualTo: safeAreaLayoutGuide.leadingAnchor, constant: 4),
            row.widthAnchor.constraint(lessThanOrEqualToConstant: 560),
            row.bottomAnchor.constraint(equalTo: safeAreaLayoutGuide.bottomAnchor, constant: -2),
            row.heightAnchor.constraint(equalToConstant: 56)
        ])
        let fill = row.widthAnchor.constraint(equalTo: widthAnchor, constant: -8)
        fill.priority = .init(999)
        fill.isActive = true
        select(.build)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    static func icon(for tab: AppTab) -> DesignDoodle {
        switch tab {
        case .build: return .hammer
        case .store: return .house
        case .special: return .sparkle
        case .stats: return .star
        case .more: return .menu
        }
    }

    private func makeButton(_ tab: AppTab) -> UIButton {
        let button = UIButton(type: .system)
        var config = UIButton.Configuration.plain()
        config.title = tab.title
        config.image = DesignArt.icon(Self.icon(for: tab), size: 28)
        config.imagePlacement = .top
        config.imagePadding = 1
        config.contentInsets = .zero
        config.titleLineBreakMode = .byTruncatingTail
        config.baseForegroundColor = DesignPalette.walnut
        config.background.cornerRadius = DesignRadius.pill
        config.titleTextAttributesTransformer = UIConfigurationTextAttributesTransformer { incoming in
            var outgoing = incoming
            outgoing.font = DesignTypography.roundedFixed(size: 11, weight: .bold)
            return outgoing
        }
        button.configuration = config
        button.accessibilityIdentifier = "tab.\(tab.title.lowercased())"
        button.accessibilityLabel = tab.title
        button.showsLargeContentViewer = true
        button.largeContentTitle = tab.title
        button.addInteraction(UILargeContentViewerInteraction())
        button.addAction(UIAction { [weak self] _ in self?.onSelect?(tab) }, for: .touchUpInside)
        DesignMotion.attachPressAnimation(to: button)

        let badge = UILabel()
        badge.font = DesignTypography.roundedFixed(size: 11, weight: .heavy)
        badge.textColor = .white
        badge.textAlignment = .center
        badge.backgroundColor = DesignPalette.warmOrange
        badge.layer.cornerRadius = 9
        badge.clipsToBounds = true
        badge.isHidden = true
        badge.isAccessibilityElement = false
        badge.translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(badge)
        NSLayoutConstraint.activate([
            badge.topAnchor.constraint(equalTo: button.topAnchor, constant: 1),
            badge.leadingAnchor.constraint(equalTo: button.centerXAnchor, constant: 8),
            badge.widthAnchor.constraint(greaterThanOrEqualToConstant: 18),
            badge.heightAnchor.constraint(equalToConstant: 18)
        ])
        buttons[tab] = button
        badges[tab] = badge
        return button
    }

    func select(_ tab: AppTab) {
        selected = tab
        for (key, button) in buttons {
            let isOn = key == tab
            button.configuration?.background.backgroundColor = isOn ? DesignPalette.honeyWash : .clear
            button.accessibilityTraits = isOn ? [.button, .selected] : .button
        }
    }

    /// Nil hides the badge.
    func setBadge(_ text: String?, for tab: AppTab) {
        guard let badge = badges[tab], badge.text != text || badge.isHidden != (text == nil) else { return }
        badge.text = text
        badge.isHidden = text == nil
        buttons[tab]?.accessibilityValue = text == nil ? nil : "Something is ready"
    }
}

// MARK: - Sawdust layer

/// The pile at the bottom of the Build screen. It rises with every Craftsmanship Mark.
final class SawdustLayerView: UIView {
    private let back = CAShapeLayer()
    private let front = CAShapeLayer()
    private var level: Double = 0
    private var drawnSize: CGSize = .zero

    /// The pile never climbs past this share of the view, so the nail stays clear.
    private static let maximumShare: CGFloat = 0.85

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        clipsToBounds = true
        isAccessibilityElement = false
        layer.addSublayer(back)
        layer.addSublayer(front)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    static func color(_ choice: SawdustColor) -> UIColor {
        switch choice {
        case .pine: return DesignPalette.hex(0xE9C48A)
        case .cherry: return DesignPalette.hex(0xD98A6A)
        case .mint: return DesignPalette.hex(0xA9DCC0)
        case .bubblegum: return DesignPalette.hex(0xF4A9C4)
        }
    }

    func update(level: Double, color: SawdustColor) {
        let fill = Self.color(color)
        front.fillColor = fill.cgColor
        back.fillColor = fill.withAlphaComponent(0.55).cgColor
        guard level != self.level || drawnSize != bounds.size else { return }
        self.level = level
        redraw()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        if drawnSize != bounds.size { redraw() }
    }

    private func redraw() {
        drawnSize = bounds.size
        guard bounds.width > 0, level > 0 else {
            front.path = nil
            back.path = nil
            return
        }
        let height = bounds.height * Self.maximumShare * CGFloat(level) + 10
        front.path = wave(height: height, phase: 0)
        back.path = wave(height: height + 9, phase: .pi * 0.8)
        front.removeAnimation(forKey: "drift")
        back.removeAnimation(forKey: "drift")
        guard !DesignMotion.reduceMotion else { return }
        addDrift(to: front, distance: 14, duration: 4.2)
        addDrift(to: back, distance: -18, duration: 5.6)
    }

    /// Drawn wider than the view so the sideways drift never shows an edge.
    private func wave(height: CGFloat, phase: CGFloat) -> CGPath {
        let margin: CGFloat = 40
        let top = bounds.height - height
        let path = UIBezierPath()
        path.move(to: CGPoint(x: -margin, y: bounds.height))
        var x = -margin
        while x <= bounds.width + margin {
            path.addLine(to: CGPoint(x: x, y: top + sin(x / 34 + phase) * 5))
            x += 6
        }
        path.addLine(to: CGPoint(x: bounds.width + margin, y: bounds.height))
        path.close()
        return path.cgPath
    }

    private func addDrift(to layer: CALayer, distance: CGFloat, duration: TimeInterval) {
        let drift = CABasicAnimation(keyPath: "transform.translation.x")
        drift.fromValue = -distance
        drift.toValue = distance
        drift.duration = duration
        drift.autoreverses = true
        drift.repeatCount = .infinity
        drift.isRemovedOnCompletion = false
        drift.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(drift, forKey: "drift")
    }
}

// MARK: - Quick buttons

/// What one round shortcut shows right now.
struct QuickButtonState: Equatable {
    let badge: String?
    let isOn: Bool
    let isEnabled: Bool
    let spoken: String
}

extension QuickButton {
    var doodle: DesignDoodle {
        switch self {
        case .powerSwings: return .hammer
        case .dog: return .heart
        case .nightShift: return .clock
        case .season: return .palette
        }
    }

    func currentState(model: GameModel) -> QuickButtonState {
        let state = model.state
        switch self {
        case .powerSwings:
            let charges = Int(state.powerCharges)
            return QuickButtonState(
                badge: "\(charges)",
                isOn: state.powerSwingsOn,
                isEnabled: state.powerSwingsOn || charges > 0,
                spoken: "\(state.powerSwingsOn ? "On" : "Off"), \(charges) charges"
            )
        case .dog:
            return QuickButtonState(
                badge: model.canFetch() ? "!" : nil,
                isOn: state.dogTrick != nil,
                isEnabled: true,
                spoken: state.dogTrick?.title ?? "No trick yet"
            )
        case .nightShift:
            return QuickButtonState(badge: nil, isOn: state.nightShiftOn, isEnabled: true, spoken: state.nightShiftOn ? "On" : "Off")
        case .season:
            return QuickButtonState(badge: nil, isOn: state.activeSeason != nil, isEnabled: true, spoken: state.activeSeason?.title ?? "None")
        }
    }

    /// Pinned by the player and unlocked in the tree.
    static func visible(in state: GameState) -> [QuickButton] {
        PlayerFeedbackPreferences.quickButtons.filter { SkillTreeCatalog.isOwned($0.requiredNode, in: state) }
    }
}

/// Column of round buttons in the bottom right corner of the Build screen.
final class QuickDockView: UIStackView {
    var onTap: ((QuickButton) -> Void)?
    private var shown: [QuickButton] = []
    private var buttons: [QuickButton: UIButton] = [:]
    private var badges: [QuickButton: UILabel] = [:]
    private var states: [QuickButton: QuickButtonState] = [:]
    static let side: CGFloat = 50

    override init(frame: CGRect) {
        super.init(frame: frame)
        axis = .vertical
        spacing = 10
    }

    required init(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

    func update(model: GameModel) {
        let visible = QuickButton.visible(in: model.state)
        if visible != shown { rebuild(visible) }
        for item in visible {
            let state = item.currentState(model: model)
            guard states[item] != state, let button = buttons[item], let badge = badges[item] else { continue }
            states[item] = state
            button.backgroundColor = state.isOn ? DesignPalette.honey : DesignPalette.card
            button.layer.borderColor = (state.isOn ? DesignPalette.honeyShade : DesignPalette.borderStrong).cgColor
            button.alpha = state.isEnabled ? 1 : 0.6
            button.accessibilityValue = state.spoken
            badge.text = state.badge.map { " \($0) " }
            badge.isHidden = state.badge == nil
        }
    }

    private func rebuild(_ items: [QuickButton]) {
        arrangedSubviews.forEach { $0.removeFromSuperview() }
        buttons.removeAll()
        badges.removeAll()
        states.removeAll()
        shown = items
        for item in items {
            let button = UIButton(type: .custom)
            button.setImage(DesignArt.icon(item.doodle, size: 30), for: .normal)
            button.layer.cornerRadius = Self.side / 2
            button.layer.borderWidth = DesignStroke.bold
            DesignShadow.softPill(on: button.layer)
            DesignMotion.attachPressAnimation(to: button)
            button.accessibilityLabel = item.title
            button.accessibilityIdentifier = "quick.\(item.rawValue)"
            button.addAction(UIAction { [weak self] _ in self?.onTap?(item) }, for: .touchUpInside)
            NSLayoutConstraint.activate([
                button.widthAnchor.constraint(equalToConstant: Self.side),
                button.heightAnchor.constraint(equalToConstant: Self.side)
            ])

            let badge = UILabel()
            badge.font = DesignTypography.roundedFixed(size: 11, weight: .heavy).withMonospacedDigits
            badge.textColor = .white
            badge.textAlignment = .center
            badge.backgroundColor = DesignPalette.walnut
            badge.layer.cornerRadius = 8
            badge.clipsToBounds = true
            badge.isAccessibilityElement = false
            badge.translatesAutoresizingMaskIntoConstraints = false
            button.addSubview(badge)
            NSLayoutConstraint.activate([
                badge.centerXAnchor.constraint(equalTo: button.centerXAnchor),
                badge.bottomAnchor.constraint(equalTo: button.bottomAnchor, constant: 5),
                badge.heightAnchor.constraint(equalToConstant: 16),
                badge.widthAnchor.constraint(greaterThanOrEqualToConstant: 16)
            ])
            buttons[item] = button
            badges[item] = badge
            addArrangedSubview(button)
        }
    }
}

// MARK: - Wall colour

extension WallColor {
    var colors: (top: UIColor, bottom: UIColor) {
        switch self {
        case .workshop: return (DesignPalette.cream, DesignPalette.hex(0xF6E2C0))
        case .sky: return (DesignPalette.hex(0xCFE8FA), DesignPalette.hex(0xF3F8EC))
        case .meadow: return (DesignPalette.hex(0xE4F3D4), DesignPalette.hex(0xBFE0A4))
        case .sunset: return (DesignPalette.hex(0xFFD9A0), DesignPalette.hex(0xF6A6A0))
        case .midnight: return (DesignPalette.hex(0x2B3A67), DesignPalette.hex(0x6B5B95))
        }
    }
}
