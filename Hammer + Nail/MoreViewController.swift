//
//  MoreViewController.swift
//  Hammer + Nail
//
//  The More tab: stats, settings, looks, save tools, and the Test Workshop switch.
//

import UIKit

final class MoreViewController: PageViewController {
    private var wallButtons: [(wall: WallColor, button: UIButton)] = []
    private let channelControl = UISegmentedControl(items: SaveChannel.allCases.map(\.title))

    override func viewDidLoad() {
        super.viewDidLoad()
        let column = installPageColumn(in: view, spacing: DesignSpacing.sm)

        column.addArrangedSubview(makeGrid([
            makeTile("Stats", icon: .star, id: "more.stats") { $0.host.openStats() },
            makeTile("Settings", icon: .gear, id: "more.settings") { $0.host.openSettings() },
            makeTile("About", icon: .info, id: "more.about") { $0.host.openAbout() },
            makeTile(VersionHistory.title, icon: .clock, id: "more.versions") { $0.host.openVersionHistory() },
        ], columns: 2, spacing: DesignSpacing.sm))

        column.addArrangedSubview(makeLookCard())

        let save = PageCard(title: "Save", detail: "The game saves by itself. A save code is a backup you can keep anywhere.")
        let export = DesignChrome.makeButton(.secondary, title: "Export")
        export.accessibilityIdentifier = "more.export"
        export.addAction(UIAction { [weak self, weak export] _ in self?.exportSave(from: export) }, for: .touchUpInside)
        let importButton = DesignChrome.makeButton(.secondary, title: "Import")
        importButton.accessibilityIdentifier = "more.import"
        importButton.addAction(UIAction { [weak self] _ in self?.askForImport() }, for: .touchUpInside)
        save.add(makeGrid([export, importButton], columns: 2))
        let wipe = DesignChrome.makeButton(.secondary, title: "Wipe save")
        wipe.accessibilityIdentifier = "more.wipe"
        wipe.addAction(UIAction { [weak self] _ in self?.confirmWipe() }, for: .touchUpInside)
        save.add(wipe)
        column.addArrangedSubview(save)

        let channel = PageCard(title: "Workshop", detail: "The Test Workshop is a separate save for trying things out. It never touches your live game, iCloud, or Game Center.")
        DesignChrome.styleSegmentedControl(channelControl)
        channelControl.accessibilityIdentifier = "more.channel"
        channelControl.heightAnchor.constraint(greaterThanOrEqualToConstant: JobsiteLayout.minimumTarget).isActive = true
        channelControl.addAction(UIAction { [weak self] _ in
            guard let self, SaveChannel.allCases.indices.contains(self.channelControl.selectedSegmentIndex) else { return }
            self.host.switchChannel(to: SaveChannel.allCases[self.channelControl.selectedSegmentIndex])
            self.refresh()
        }, for: .valueChanged)
        channel.add(channelControl)
        column.addArrangedSubview(channel)

        let friends = PageCard(title: "Show Off")
        let leaderboard = DesignChrome.makeButton(.secondary, title: "Leaderboard", image: DesignArt.icon(.star, size: 24))
        leaderboard.addAction(UIAction { [weak self] _ in self?.host.showLeaderboard() }, for: .touchUpInside)
        let share = DesignChrome.makeButton(.secondary, title: "Build Card", image: DesignArt.icon(.card, size: 24))
        share.addAction(UIAction { [weak self, weak share] _ in
            guard let self, let share else { return }
            self.host.shareProgress(from: share)
        }, for: .touchUpInside)
        friends.add(makeGrid([leaderboard, share], columns: 2))
        column.addArrangedSubview(friends)
        refresh()
    }

    override func refresh() {
        guard isViewLoaded else { return }
        let index = SaveChannel.allCases.firstIndex(of: GamePersistence.channel) ?? 0
        if channelControl.selectedSegmentIndex != index { channelControl.selectedSegmentIndex = index }
    }

    private func makeTile(_ title: String, icon: DesignDoodle, id: String, action: @escaping (MoreViewController) -> Void) -> UIButton {
        let button = UIButton(type: .system)
        var config = DesignChrome.buttonConfiguration(.secondary, title: title, image: DesignArt.icon(icon, size: 44), font: DesignTypography.headline())
        config.imagePlacement = .top
        button.configuration = config
        button.accessibilityIdentifier = id
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 116).isActive = true
        DesignShadow.softPill(on: button.layer)
        DesignMotion.attachPressAnimation(to: button)
        button.addAction(UIAction { [weak self] _ in
            guard let self else { return }
            action(self)
        }, for: .touchUpInside)
        return button
    }

    // MARK: Look

    private func makeLookCard() -> UIView {
        let card = PageCard(title: "Look", detail: "Purely for looks.")
        let hammer = DesignChrome.makeButton(.secondary, title: "Hammer", image: DesignArt.icon(.hammer, size: 24))
        hammer.accessibilityIdentifier = "customize.hammer"
        hammer.addAction(UIAction { [weak self] _ in self?.host.openCustomize() }, for: .touchUpInside)
        let finishes = DesignChrome.makeButton(.secondary, title: "Nails & boards", image: DesignArt.icon(.palette, size: 24))
        finishes.addAction(UIAction { [weak self] _ in self?.host.openCosmeticPicker() }, for: .touchUpInside)
        card.add(makeGrid([hammer, finishes], columns: 2))
        card.add(DesignChrome.makeLabel("Wall color", font: DesignTypography.footnoteSemibold(), color: DesignPalette.walnutSoft))
        wallButtons = WallColor.allCases.map { wall in
            (wall, makeChoiceButton(title: wall.title, isSelected: false, identifier: "wall.\(wall.rawValue)") { [weak self] in
                PlayerFeedbackPreferences.wallColor = wall
                self?.host.applyLook()
                self?.showChosenWall()
            })
        }
        showChosenWall()
        card.add(makeGrid(wallButtons.map(\.button), columns: 3))
        return card
    }

    private func showChosenWall() {
        for (wall, button) in wallButtons {
            let isChosen = wall == PlayerFeedbackPreferences.wallColor
            button.configuration?.background.backgroundColor = isChosen ? DesignPalette.honey : DesignPalette.card
            button.configuration?.background.strokeColor = isChosen ? DesignPalette.honeyShade : DesignPalette.borderStrong
            button.accessibilityTraits = isChosen ? [.button, .selected] : .button
        }
    }

    // MARK: Save tools

    private func exportSave(from source: UIView?) {
        host.persistGame()
        guard let code = try? GamePersistence.exportCode(for: model.state) else {
            showInfo(title: "Couldn't Export", message: "Something went wrong while making the save code. Try again.")
            return
        }
        let sheet = UIActivityViewController(activityItems: [code], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = source ?? view
        sheet.popoverPresentationController?.sourceRect = (source ?? view).bounds
        present(sheet, animated: true)
    }

    private func askForImport() {
        let alert = UIAlertController(
            title: "Import Save",
            message: "Paste a save code. It replaces the game you're playing now, so export that first if you want it back.",
            preferredStyle: .alert
        )
        alert.addTextField { field in
            field.placeholder = "HAMMER1.…"
            field.autocorrectionType = .no
            field.autocapitalizationType = .none
            field.accessibilityIdentifier = "importField"
        }
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Replace My Game", style: .destructive) { [weak self, weak alert] _ in
            self?.importSave(alert?.textFields?.first?.text ?? "")
        })
        present(alert, animated: true)
    }

    private func importSave(_ code: String) {
        do {
            let loaded = try GamePersistence.importState(from: code)
            host.replaceGame(with: loaded.imported(over: model.state))
            showInfo(title: "Save Imported", message: "Welcome back to your workshop.")
        } catch let error as GamePersistence.ImportError {
            showInfo(title: "Couldn't Import", message: error.message)
        } catch {
            showInfo(title: "Couldn't Import", message: GamePersistence.ImportError.damaged.message)
        }
    }

    private func confirmWipe() {
        let alert = UIAlertController(
            title: "Wipe This Save?",
            message: "This is not a renovation. Nails, crew, Blueprints, the whole tree, and every mark are gone for good. Purchases stay.",
            preferredStyle: .alert
        )
        alert.addAction(UIAlertAction(title: "Cancel", style: .cancel))
        alert.addAction(UIAlertAction(title: "Continue", style: .destructive) { [weak self] _ in self?.confirmWipeAgain() })
        present(alert, animated: true)
    }

    private func confirmWipeAgain() {
        let alert = UIAlertController(title: "Really Wipe Everything?", message: "There is no undo.", preferredStyle: .alert)
        alert.addAction(UIAlertAction(title: "Keep My Game", style: .cancel))
        alert.addAction(UIAlertAction(title: "Wipe Save", style: .destructive) { [weak self] _ in
            guard let self else { return }
            self.host.replaceGame(with: self.model.state.wiped())
            self.host.select(.build)
        })
        present(alert, animated: true)
    }
}

extension VersionHistory {
    static func makeScreen() -> UIViewController {
        SettingsInfoViewController(
            title: title,
            art: .workshop,
            sections: entries.map { AppLegal.Section(title: $0.title, body: $0.body) }
        )
    }
}
