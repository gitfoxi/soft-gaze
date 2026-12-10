import AppKit

let arguments = Array(CommandLine.arguments.dropFirst())
if arguments.first == "--render" {
    runRender(Array(arguments.dropFirst()))
}

let application = NSApplication.shared
let delegate = AppDelegate()
application.delegate = delegate
application.setActivationPolicy(.accessory)
application.run()
