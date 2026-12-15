import UIKit
import Social
import UniformTypeIdentifiers

class MimiShareViewController: SLComposeServiceViewController {
    override func isContentValid() -> Bool {
        return true
    }

    override func didSelectPost() {
        // Save shared text/media into App Group shared container when App Group is provisioned
        let text = contentText ?? ""
        if !text.isEmpty, let defaults = UserDefaults(suiteName: "group.com.mimi.lifearchive") {
            var queue = defaults.stringArray(forKey: "shared_pending_texts") ?? []
            queue.append(text)
            defaults.set(queue, forKey: "shared_pending_texts")
        }
        self.extensionContext?.completeRequest(returningItems: [], completionHandler: nil)
    }

    override func configurationItems() -> [Any]! {
        return []
    }
}
