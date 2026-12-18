import AppKit
import SwiftUI

final class Panel: NSPanel {
  override var canBecomeKey: Bool { true }
  override func cancelOperation(_ sender: Any?) { NSApp.terminate(nil) }
}

// Window Server coordinates start at the primary screen's top left.
func dock(_ rect: CGRect, in screen: CGRect, width: CGFloat) -> CGRect {
  let width = min(width, screen.width)
  let outside = rect.maxX + 4
  let x = outside + width <= screen.maxX ? outside : rect.maxX - width
  let height = min(max(rect.height, 380), screen.height)
  return CGRect(x: max(screen.minX, min(x, screen.maxX - width)),
                y: max(screen.minY, min(rect.minY, screen.maxY - height)), width: width, height: height)
}

final class Controller: NSObject, NSApplicationDelegate {
  let model = Model()
  let panel = Panel(contentRect: NSRect(x: 0, y: 0, width: 344, height: 680),
                    styleMask: [.nonactivatingPanel, .resizable, .borderless], backing: .buffered, defer: false)
  var visible: Bool?

  func applicationDidFinishLaunching(_ notification: Notification) {
    panel.isReleasedWhenClosed = false
    panel.hidesOnDeactivate = false
    panel.level = .floating
    panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
    panel.isOpaque = false
    panel.backgroundColor = .clear
    panel.hasShadow = true
    panel.minSize = NSSize(width: 300, height: 380)
    panel.maxSize = NSSize(width: 780, height: 10000)
    panel.appearance = NSAppearance(named: .darkAqua)
    let content = NSHostingView(rootView: InspectorView(model: model))
    content.sizingOptions = []
    content.wantsLayer = true
    content.layer?.cornerRadius = 11
    content.layer?.masksToBounds = true
    content.layer?.borderWidth = 1
    content.layer?.borderColor = NSColor.white.withAlphaComponent(0.12).cgColor
    panel.contentView = content
    follow()
    Timer.scheduledTimer(withTimeInterval: 0.25, repeats: true) { [weak self] _ in self?.follow() }
    DispatchQueue.global().async {
      while let line = readLine() {
        DispatchQueue.main.async { self.model.receive(Data(line.utf8)) }
      }
      DispatchQueue.main.async { NSApp.terminate(nil) }
    }
  }

  func follow() {
    guard !panel.inLiveResize else { return }
    let apps = NSRunningApplication.runningApplications(withBundleIdentifier: "com.superlogical.rex")
    guard !apps.isEmpty else { NSApp.terminate(nil); return }
    let front = NSWorkspace.shared.frontmostApplication?.processIdentifier
    guard let rex = apps.first(where: { $0.processIdentifier == front || front == getpid() }),
          let primary = NSScreen.screens.first,
          let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID)
            as? [[String:Any]] else { hide(); return }
    for window in windows {
      guard window[kCGWindowOwnerPID as String] as? pid_t == rex.processIdentifier,
            window[kCGWindowLayer as String] as? Int == 0,
            let bounds = window[kCGWindowBounds as String] as? NSDictionary,
            var rect = CGRect(dictionaryRepresentation: bounds), rect.width > 250, rect.height > 180 else { continue }
      rect.origin.y = primary.frame.maxY - rect.maxY
      let screen = NSScreen.screens.max { a,b in
        let left = a.frame.intersection(rect), right = b.frame.intersection(rect)
        return left.width * left.height < right.width * right.height
      } ?? primary
      let frame = dock(rect, in: screen.visibleFrame, width: panel.frame.width)
      if panel.frame != frame { panel.setFrame(frame, display: true) }
      if visible != true {
        if visible == false { model.send("resume") }
        panel.orderFrontRegardless()
        visible = true
      }
      return
    }
    hide()
  }

  func hide() {
    guard visible != false else { return }
    panel.orderOut(nil)
    model.send("pause")
    visible = false
  }
}

signal(SIGPIPE, SIG_IGN)
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let controller = Controller()
app.delegate = controller
app.run()
