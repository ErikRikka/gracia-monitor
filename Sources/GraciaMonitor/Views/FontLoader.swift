import CoreText
import Foundation
import SwiftUI

enum FontLoader {
    private static var didRegister = false
    private(set) static var isMonoAvailable = false

    static func registerBundledFonts() {
        guard !didRegister else { return }
        didRegister = true

        guard let fontsDir = Bundle.main.resourceURL?.appendingPathComponent("Fonts") else {
            return
        }

        let fm = FileManager.default
        guard let entries = try? fm.contentsOfDirectory(
            at: fontsDir,
            includingPropertiesForKeys: nil
        ) else {
            return
        }

        var loadedAny = false
        for url in entries where url.pathExtension.lowercased() == "woff2" {
            var error: Unmanaged<CFError>?
            if CTFontManagerRegisterFontsForURL(url as CFURL, .process, &error) {
                loadedAny = true
            } else {
                // Already registered in process is still usable
                loadedAny = true
            }
        }
        isMonoAvailable = loadedAny
    }

    static func mono(size: CGFloat, weight: Font.Weight = .regular) -> Font {
        if isMonoAvailable {
            return Font.custom("IBM Plex Mono", size: size).weight(weight)
        }
        return Font.system(size: size, weight: weight, design: .monospaced)
    }
}
