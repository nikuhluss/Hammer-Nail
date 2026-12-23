//
//  PrivacyPolicyViewController.swift
//  Hammer + Nail
//

import UIKit

enum AppLegal {
    static let privacyPolicy = """
    Hammer + Nail Privacy Policy

    Last updated: December 23, 2026

    Hammer + Nail is a single-player construction idle game. This policy describes what the app stores and what is shared with Apple services you already use.

    What stays on your device
    Game progress (nails, Builder Bucks, jobs, upgrades, helpers, hammer colors) is saved locally on your iPhone or iPad. We do not run our own servers and we do not create player accounts.

    Apple services
    • In-App Purchases are processed by Apple. Apple may share purchase receipts with the app so we can unlock colors, Pro Hammer, or Builder Bucks crates.
    • Game Center is optional. If you are signed in, Apple receives your leaderboard score (total nails hammered) and your Game Center identity so the leaderboard can work.

    What we do not do
    • No ads
    • No third-party analytics or tracking SDKs
    • No sale of personal data
    • No collection of contacts, photos, location, microphone, or camera

    Children
    The game is a general-audience construction toy. It does not knowingly collect personal information from children.

    Your choices
    You can delete local progress by deleting the app. Game Center data is managed in iOS Settings. Purchase history is managed with your Apple ID.

    Contact
    Use the Support link on the Hammer + Nail App Store page to reach the developer.
    """
}

final class PrivacyPolicyViewController: UIViewController {
    private let textView = UITextView()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ConstructionTheme.sawdust
        title = "Privacy Policy"

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(closeTapped)
        )

        textView.text = AppLegal.privacyPolicy
        textView.font = UIFont.systemFont(ofSize: 16)
        textView.textColor = ConstructionTheme.darkWood
        textView.backgroundColor = .clear
        textView.isEditable = false
        textView.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(textView)

        NSLayoutConstraint.activate([
            textView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 8),
            textView.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 16),
            textView.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -16),
            textView.bottomAnchor.constraint(equalTo: view.bottomAnchor)
        ])
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}

final class SettingsViewController: UIViewController {
    var storeManager: StoreManager?

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ConstructionTheme.sawdust
        title = "Jobsite Settings"

        navigationItem.rightBarButtonItem = UIBarButtonItem(
            barButtonSystemItem: .done,
            target: self,
            action: #selector(closeTapped)
        )

        let stack = UIStackView()
        stack.axis = .vertical
        stack.spacing = 16
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)

        stack.addArrangedSubview(makeButton(title: "Privacy Policy", action: #selector(openPrivacy)))
        stack.addArrangedSubview(makeButton(title: "Restore Purchases", action: #selector(restorePurchases)))

        let note = UILabel()
        note.text = "Need help? Use the Support link on the App Store page for Hammer + Nail."
        note.font = UIFont.systemFont(ofSize: 14)
        note.textColor = ConstructionTheme.steel
        note.numberOfLines = 0
        stack.addArrangedSubview(note)

        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor, constant: 24),
            stack.leadingAnchor.constraint(equalTo: view.leadingAnchor, constant: 24),
            stack.trailingAnchor.constraint(equalTo: view.trailingAnchor, constant: -24)
        ])
    }

    private func makeButton(title: String, action: Selector) -> UIButton {
        let button = UIButton(type: .system)
        button.setTitle(title, for: .normal)
        button.titleLabel?.font = UIFont.systemFont(ofSize: 18, weight: .semibold)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = ConstructionTheme.safetyOrange
        button.layer.cornerRadius = 10
        button.heightAnchor.constraint(equalToConstant: 50).isActive = true
        button.addTarget(self, action: action, for: .touchUpInside)
        return button
    }

    @objc private func openPrivacy() {
        let privacy = PrivacyPolicyViewController()
        navigationController?.pushViewController(privacy, animated: true)
    }

    @objc private func restorePurchases() {
        guard let storeManager else { return }
        Task {
            await storeManager.restorePurchases()
            await MainActor.run {
                let alert = UIAlertController(
                    title: "Restore Complete",
                    message: "Non-consumable purchases such as color packs and Pro Hammer have been refreshed.",
                    preferredStyle: .alert
                )
                alert.addAction(UIAlertAction(title: "OK", style: .default))
                self.present(alert, animated: true)
            }
        }
    }

    @objc private func closeTapped() {
        dismiss(animated: true)
    }
}
