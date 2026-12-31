import SwiftUI
import UIKit

@main
struct CalcApp: App {
    var body: some Scene {
        WindowGroup {
            CalculatorViewControllerHost()
                .ignoresSafeArea()
        }
    }
}

private struct CalculatorViewControllerHost: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> UIViewController {
        UIStoryboard(name: "Main", bundle: nil).instantiateInitialViewController()!
    }

    func updateUIViewController(_ uiViewController: UIViewController, context: Context) {}
}
