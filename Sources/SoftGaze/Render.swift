import AppKit
import WebKit

private func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data("SoftGaze: \(message)\n".utf8))
    exit(1)
}

/// `SoftGaze --render <scene> <out.png> [--delay <seconds>]`: draws a scene without showing it.
/// SOFTGAZE_SEED picks the variation; the default is 1.
@MainActor func runRender(_ arguments: [String]) -> Never {
    guard arguments.count == 2 || (arguments.count == 4 && arguments[2] == "--delay"),
        let delay = arguments.count == 4 ? Double(arguments[3]) : 0
    else { fail("usage: SoftGaze --render <scene> <out.png> [--delay <seconds>]") }
    let (name, output) = (arguments[0], URL(filePath: arguments[1]))

    let application = NSApplication.shared
    application.setActivationPolicy(.prohibited)
    let frame = NSRect(x: 0, y: 0, width: 2560, height: 1440)
    let scenesDir = URL(filePath: builtInScenesDir())
    let seed = ProcessInfo.processInfo.environment["SOFTGAZE_SEED"].flatMap(UInt32.init) ?? 1
    let view = makeSceneView(frame: frame, scenesDir: scenesDir, seed: seed)
    view.onLoaded = { error in
        if let error { fail("\(name): \(error)") }
        // Web views pause animations while out of sight, so the delay sets their clocks instead of waiting.
        view.evaluateJavaScript(
            "document.getAnimations().forEach(a => { a.pause(); a.currentTime = \(delay * 1000); }); 0")
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            view.takeSnapshot(with: nil) { image, error in
                guard let tiff = image?.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff) else {
                    fail("\(name): no picture: \(error?.localizedDescription ?? "unknown error")")
                }
                if isOneColor(bitmap) { fail("\(name): came out blank") }
                do {
                    try bitmap.representation(using: .png, properties: [:])!.write(to: output)
                } catch { fail(error.localizedDescription) }
                exit(0)
            }
        }
    }
    loadScene(name, in: view, scenesDir: scenesDir)
    application.run()
    exit(1)
}

private func isOneColor(_ bitmap: NSBitmapImageRep) -> Bool {
    let first = bitmap.colorAt(x: 0, y: 0)
    for y in stride(from: 0, to: bitmap.pixelsHigh, by: 37) {
        for x in stride(from: 0, to: bitmap.pixelsWide, by: 37) where bitmap.colorAt(x: x, y: y) != first {
            return false
        }
    }
    return true
}
