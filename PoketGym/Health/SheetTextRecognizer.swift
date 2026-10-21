import Foundation
import ImageIO
import Vision

/// On-device OCR for a photographed result sheet. Lines come back in reading order
/// (top to bottom, then left to right) so a table label stays next to its value.
enum SheetTextRecognizer {
    enum Failure: Error { case unreadableImage, noText }

    static func recognizeText(in imageData: Data) throws -> String {
        guard let source = CGImageSourceCreateWithData(imageData as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { throw Failure.unreadableImage }
        let orientation = (CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])?[kCGImagePropertyOrientation] as? UInt32
        let request = VNRecognizeTextRequest()
        request.recognitionLevel = .accurate
        request.recognitionLanguages = ["ko-KR", "en-US"]
        request.usesLanguageCorrection = false
        let handler = VNImageRequestHandler(cgImage: image,
                                            orientation: orientation.flatMap(CGImagePropertyOrientation.init(rawValue:)) ?? .up)
        try handler.perform([request])
        let observations = request.results ?? []
        guard !observations.isEmpty else { throw Failure.noText }
        let rows = observations.sorted {
            abs($0.boundingBox.midY - $1.boundingBox.midY) > 0.01 ? $0.boundingBox.midY > $1.boundingBox.midY : $0.boundingBox.minX < $1.boundingBox.minX
        }
        return rows.compactMap { $0.topCandidates(1).first?.string }.joined(separator: "\n")
    }

    static func draft(fromImageData data: Data) throws -> BodyCompositionDraft {
        BodyCompositionSheetParser.parse(try recognizeText(in: data))
    }
}
