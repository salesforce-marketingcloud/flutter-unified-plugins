import UserNotifications
import MCExtensionSDK
import UniformTypeIdentifiers

class NotificationService: SFMCNotificationService {

    override func sfmcProvideConfig() -> SFNotificationServiceConfig {
        #if DEBUG
        return SFNotificationServiceConfig(logLevel: .debug, shouldShowCarouselThumbnail: true)
        #else
        return SFNotificationServiceConfig(logLevel: .none, shouldShowCarouselThumbnail: true)
        #endif
    }

    override func sfmcDidReceive(_ request: UNNotificationRequest,
                                 mutableContent: UNMutableNotificationContent,
                                 withContentHandler contentHandler: @escaping ([AnyHashable: Any]?) -> Void) {
        guard let mediaUrlString = mutableContent.userInfo["_mediaUrl"] as? String,
              let mediaUrl = URL(string: mediaUrlString) else {
            contentHandler(nil)
            return
        }

        downloadMedia(from: mediaUrl) { [weak self] localUrl in
            guard let self = self else {
                contentHandler(nil)
                return
            }

            if let localUrl = localUrl,
               let attachment = self.createAttachment(from: localUrl) {
                mutableContent.attachments = [attachment]
            } else {
                self.setAltText(for: mutableContent)
            }

            contentHandler(nil)
        }
    }

    // MARK: - Media Handling

    private func downloadMedia(from url: URL, completion: @escaping (URL?) -> Void) {
        let session = URLSession(configuration: .default)
        session.downloadTask(with: url) { location, response, error in
            guard error == nil,
                  let httpResponse = response as? HTTPURLResponse,
                  (200...299).contains(httpResponse.statusCode),
                  let location = location else {
                completion(nil)
                return
            }

            let fileExtension = self.fileExtension(from: httpResponse.mimeType)
            let destinationUrl = URL(fileURLWithPath: location.path + fileExtension)

            try? FileManager.default.removeItem(at: destinationUrl)

            do {
                try FileManager.default.moveItem(at: location, to: destinationUrl)
                completion(destinationUrl)
            } catch {
                completion(nil)
            }
        }.resume()
    }

    private func createAttachment(from localUrl: URL) -> UNNotificationAttachment? {
        let options: [String: Any] = [
            UNNotificationAttachmentOptionsThumbnailHiddenKey: false,
            UNNotificationAttachmentOptionsThumbnailClippingRectKey:
                CGRect.zero.dictionaryRepresentation as Any
        ]
        return try? UNNotificationAttachment(
            identifier: "attachmentIdentifier",
            url: localUrl,
            options: options
        )
    }

    private func fileExtension(from mimeType: String?) -> String {
        guard let mimeType = mimeType else { return ".jpg" }

        if let utType = UTType(mimeType: mimeType),
           let ext = utType.preferredFilenameExtension {
            return "." + ext
        }
        return ".jpg"
    }

    private func setAltText(for content: UNMutableNotificationContent) {
        if let altText = content.userInfo["_mediaAlt"] as? String, !altText.isEmpty {
            content.body = altText
        }
    }
}
