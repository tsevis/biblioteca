import CoreGraphics
import Foundation

/// Builds `djvused` scripts that give DjVu pages a searchable, selectable text layer.
///
/// DjVu and PDF both put the origin at the bottom-left, so line frames only
/// need scaling from points to pixels.
enum DjVuTextLayer {
    static func script(page: Int, lines: [TextLine], pageSize: CGSize, dpi: Int) -> String {
        let scale = CGFloat(dpi) / 72
        func pixels(_ value: CGFloat) -> Int { Int((value * scale).rounded()) }

        let zones = lines.map { line in
            " (line \(pixels(line.frame.minX)) \(pixels(line.frame.minY)) "
                + "\(pixels(line.frame.maxX)) \(pixels(line.frame.maxY)) \"\(escape(line.text))\")"
        }
        return "select \(page)\nset-txt\n"
            + "(page 0 0 \(pixels(pageSize.width)) \(pixels(pageSize.height))\n"
            + zones.joined(separator: "\n") + ")\n.\n"
    }

    private static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: " ")
    }
}
