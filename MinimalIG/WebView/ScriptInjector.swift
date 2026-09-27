import Foundation
import WebKit

enum ScriptInjector {
    static func json<T: Encodable>(_ value: T) throws -> String {
        String(decoding: try JSONEncoder().encode(value), as: UTF8.self)
    }

    static func install(into controller: WKUserContentController, options: CleanerOptions) throws {
        guard let jsURL = Bundle.main.url(forResource: "instagram-cleaner", withExtension: "js"),
              let cssURL = Bundle.main.url(forResource: "instagram-cleaner", withExtension: "css") else {
            throw NSError(domain: "MinimalIG", code: 1, userInfo: [NSLocalizedDescriptionKey: "Cleaner 리소스가 없습니다."])
        }
        let js = try String(contentsOf: jsURL, encoding: .utf8)
        let css = try String(contentsOf: cssURL, encoding: .utf8)
        let source = "window.__minimalIGOptions = \(try json(options));\nwindow.__minimalIGCSS = \(try json(css));\n" + js
        controller.removeAllUserScripts()
        controller.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentStart, forMainFrameOnly: true))
    }
}
