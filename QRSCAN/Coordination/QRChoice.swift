import Foundation

struct QRChoice: Equatable {
    let frameID: UUID
    let index: Int
    let bounds: CGRect
    let preview: String

    static func ordered(in batch: ScanBatch) -> [QRChoice] {
        let hosts = batch.codes.compactMap { ResultRouter().webURL($0.payload)?.host?.lowercased() }
        let counts = Dictionary(grouping: hosts, by: { $0 }).mapValues(\.count)
        return batch.frames.sorted {
            let a = $0.displayBounds, b = $1.displayBounds
            return a.minX == b.minX ? a.minY < b.minY : a.minX < b.minX
        }.flatMap { frame in
            frame.codes.indices.sorted {
                let a = frame.codes[$0].bounds, b = frame.codes[$1].bounds
                return a.midY == b.midY ? a.midX < b.midX : a.midY > b.midY
            }.map { index in
                let code = frame.codes[index]
                let preview: String
                if let url = ResultRouter().webURL(code.payload), let host = url.host {
                    // Distinguish same-site links without displaying query strings or fragments.
                    let path = counts[host.lowercased(), default: 0] > 1 ? url.path(percentEncoded: true) : ""
                    preview = host + String(path.prefix(60))
                } else {
                    preview = String(code.payload.prefix(80)).split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
                }
                return QRChoice(frameID: frame.id, index: index, bounds: code.bounds,
                                preview: preview.isEmpty ? "Text" : preview)
            }
        }
    }

    // Vision and unflipped AppKit views both use bottom-left origins.
    // Scale directly into the local point bounds, independent of backing scale.
    func rect(in area: CGRect) -> CGRect {
        CGRect(x: area.minX + bounds.minX * area.width, y: area.minY + bounds.minY * area.height,
               width: bounds.width * area.width, height: bounds.height * area.height)
    }
}
