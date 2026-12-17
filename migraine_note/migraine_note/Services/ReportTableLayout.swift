import CoreText
import UIKit

/// The same Core Text paragraph, font and padding are used for measuring, splitting and painting.
enum ReportTableLayout {
    static func attributed(_ text: String, font: UIFont, color: UIColor = .black) -> NSAttributedString {
        let style = NSMutableParagraphStyle()
        style.lineBreakMode = .byWordWrapping
        style.hyphenationFactor = 0
        return NSAttributedString(string: text, attributes: [
            .font: font, .foregroundColor: color, .paragraphStyle: style
        ])
    }

    static func rowHeight(texts: [String], widths: [CGFloat], font: UIFont, padding: CGFloat = 4) -> CGFloat {
        let measured = zip(texts, widths).map { text, width -> CGFloat in
            let typesetter = CTFramesetterCreateWithAttributedString(attributed(text, font: font))
            let size = CTFramesetterSuggestFrameSizeWithConstraints(
                typesetter, CFRange(location: 0, length: 0), nil,
                CGSize(width: max(1, width - padding * 2), height: .greatestFiniteMagnitude), nil
            )
            return size.height
        }
        return ceil(max(measured.max() ?? 0, font.lineHeight)) + 2 * padding + 2
    }

    static func visibleSlices(
        _ text: String, width: CGFloat, height: CGFloat, font: UIFont, padding: CGFloat = 4
    ) -> [String] {
        guard !text.isEmpty else { return [""] }
        let rect = CGRect(x: 0, y: 0, width: max(1, width - 2 * padding),
                          height: max(font.lineHeight, height - 2 * padding - 3))
        let path = CGPath(rect: rect, transform: nil)
        let typesetter = CTFramesetterCreateWithAttributedString(attributed(text, font: font))
        let source = text as NSString
        var offset = 0
        var result: [String] = []
        while offset < source.length {
            let frame = CTFramesetterCreateFrame(typesetter, CFRange(location: offset, length: 0), path, nil)
            let visible = CTFrameGetVisibleStringRange(frame)
            // Core Text offsets are UTF-16, not counts of Swift characters.
            var end = min(source.length, offset + visible.length)
            if end < source.length {
                end = source.rangeOfComposedCharacterSequence(at: end).location
            }
            if end <= offset {
                end = NSMaxRange(source.rangeOfComposedCharacterSequence(at: offset))
            }
            result.append(source.substring(with: NSRange(location: offset, length: end - offset)))
            offset = end
        }
        return result
    }

    static func draw(_ text: String, in rect: CGRect, font: UIFont, color: UIColor, context: CGContext) {
        guard !text.isEmpty else { return }
        let typesetter = CTFramesetterCreateWithAttributedString(attributed(text, font: font, color: color))
        let path = CGPath(rect: CGRect(origin: .zero, size: rect.size), transform: nil)
        let frame = CTFramesetterCreateFrame(typesetter, CFRange(location: 0, length: 0), path, nil)
        context.saveGState()
        context.textMatrix = .identity
        context.translateBy(x: rect.minX, y: rect.maxY)
        context.scaleBy(x: 1, y: -1)
        CTFrameDraw(frame, context)
        context.restoreGState()
    }
}
