import AppKit

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let controller = Controller()
controller.start()
Signature.shared.enableLoginOnFirstRun()
Store.signalReady()
app.run()
