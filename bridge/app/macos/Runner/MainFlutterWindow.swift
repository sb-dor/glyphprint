import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  // Set by the login entry, to start behind the menu bar icon.
  private var startHidden = CommandLine.arguments.contains("--hidden")

  override func order(_ place: NSWindow.OrderingMode, relativeTo otherWin: Int) {
    super.order(place, relativeTo: otherWin)
    if startHidden && place != .out {
      startHidden = false
      setIsVisible(false)
    }
  }

  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
