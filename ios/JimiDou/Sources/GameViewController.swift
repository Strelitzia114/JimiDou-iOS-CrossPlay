import UIKit

final class GameViewController: UIViewController {
    private var gameView: GameView!

    override func loadView() {
        let gv = GameView(frame: UIScreen.main.bounds)
        self.gameView = gv
        self.view = gv
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        UIApplication.shared.isIdleTimerDisabled = true
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        gameView.onHostResume()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        gameView.onHostPause()
    }

    func handleResume() {
        UIApplication.shared.isIdleTimerDisabled = true
        gameView?.onHostResume()
    }

    func handlePause() {
        gameView?.onHostPause()
    }

    func handleDestroy() {
        UIApplication.shared.isIdleTimerDisabled = false
        gameView?.onHostDestroy()
    }

    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var shouldAutorotate: Bool { true }
}
