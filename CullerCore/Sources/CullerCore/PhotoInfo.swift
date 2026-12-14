import Foundation
import ImageIO

/// The camera details of one photo (EXIF), ready to show in the info panel.
/// Only details the file actually has are included.
public struct PhotoInfo: Equatable, Sendable {
    public struct Row: Equatable, Sendable {
        public let label: String
        public let value: String
    }

    public struct Section: Equatable, Sendable {
        public let title: String
        public let rows: [Row]
    }

    public let sections: [Section]

    /// Reads the file's metadata (fast: only the header, no image decoding).
    public static func read(_ file: PhotoFile) -> PhotoInfo {
        let options = [kCGImageSourceShouldCache: false] as CFDictionary
        let props = CGImageSourceCreateWithURL(file.url as CFURL, options)
            .flatMap { CGImageSourceCopyPropertiesAtIndex($0, 0, options) as? [CFString: Any] } ?? [:]
        return PhotoInfo(file: file, properties: props)
    }

    /// Builds the panel from ImageIO properties.
    public init(file: PhotoFile, properties props: [CFString: Any]) {
        let exif = props[kCGImagePropertyExifDictionary] as? [CFString: Any] ?? [:]
        let aux = props[kCGImagePropertyExifAuxDictionary] as? [CFString: Any] ?? [:]
        let tiff = props[kCGImagePropertyTIFFDictionary] as? [CFString: Any] ?? [:]
        let gps = props[kCGImagePropertyGPSDictionary] as? [CFString: Any] ?? [:]

        var fileRows = [Row(label: "File", value: file.name), Row(label: "Size", value: ExifFormat.fileSize(file.size))]
        if let width = Self.number(props[kCGImagePropertyPixelWidth]),
           let height = Self.number(props[kCGImagePropertyPixelHeight]) {
            let rotated = (Self.number(props[kCGImagePropertyOrientation]) ?? 1) >= 5
            let (w, h) = rotated ? (Int(height), Int(width)) : (Int(width), Int(height))
            fileRows.append(Row(label: "Pixels",
                                value: "\(w) × \(h) (\(String(format: "%.1f", Double(w * h) / 1_000_000)) MP)"))
        }
        if let taken = Self.text(exif[kCGImagePropertyExifDateTimeOriginal]) ?? Self.text(tiff[kCGImagePropertyTIFFDateTime]) {
            fileRows.append(Row(label: "Taken", value: ExifFormat.date(taken)))
        }

        var camera: [Row] = []
        if let name = ExifFormat.camera(make: Self.text(tiff[kCGImagePropertyTIFFMake]),
                                        model: Self.text(tiff[kCGImagePropertyTIFFModel])) {
            camera.append(Row(label: "Camera", value: name))
        }
        if let lens = Self.text(exif[kCGImagePropertyExifLensModel]) ?? Self.text(aux[kCGImagePropertyExifAuxLensModel]) {
            camera.append(Row(label: "Lens", value: lens))
        }

        var exposure: [Row] = []
        if let focal = Self.number(exif[kCGImagePropertyExifFocalLength]), focal > 0 {
            let equivalent = Self.number(exif[kCGImagePropertyExifFocalLenIn35mmFilm]).flatMap { $0 > 0 ? $0 : nil }
            exposure.append(Row(label: "Focal length", value: ExifFormat.focalLength(focal, equivalent: equivalent)))
        }
        if let f = Self.number(exif[kCGImagePropertyExifFNumber]), f > 0 {
            exposure.append(Row(label: "Aperture", value: ExifFormat.aperture(f)))
        }
        if let t = Self.number(exif[kCGImagePropertyExifExposureTime]), t > 0 {
            exposure.append(Row(label: "Shutter", value: ExifFormat.shutter(t)))
        }
        if let iso = Self.number(exif[kCGImagePropertyExifISOSpeedRatings]) ?? Self.number(exif[kCGImagePropertyExifISOSpeed]),
           iso > 0 {
            exposure.append(Row(label: "ISO", value: String(Int(iso))))
        }
        if let bias = Self.number(exif[kCGImagePropertyExifExposureBiasValue]) {
            exposure.append(Row(label: "Exposure comp.", value: ExifFormat.exposureBias(bias)))
        }
        if let mode = Self.number(exif[kCGImagePropertyExifExposureProgram]).flatMap({ ExifFormat.program[Int($0)] }) {
            exposure.append(Row(label: "Mode", value: mode))
        }
        if let metering = Self.number(exif[kCGImagePropertyExifMeteringMode]).flatMap({ ExifFormat.metering[Int($0)] }) {
            exposure.append(Row(label: "Metering", value: metering))
        }
        if let flash = Self.number(exif[kCGImagePropertyExifFlash]) {
            exposure.append(Row(label: "Flash", value: Int(flash) & 1 == 1 ? "Fired" : "Did not fire"))
        }
        if let wb = Self.number(exif[kCGImagePropertyExifWhiteBalance]) {
            exposure.append(Row(label: "White balance", value: wb == 0 ? "Auto" : "Manual"))
        }

        var location: [Row] = []
        if let lat = Self.number(gps[kCGImagePropertyGPSLatitude]), let lon = Self.number(gps[kCGImagePropertyGPSLongitude]) {
            let ns = Self.text(gps[kCGImagePropertyGPSLatitudeRef]) ?? "N"
            let ew = Self.text(gps[kCGImagePropertyGPSLongitudeRef]) ?? "E"
            location.append(Row(label: "Location",
                                value: String(format: "%.5f° %@, %.5f° %@", abs(lat), ns, abs(lon), ew)))
            if let altitude = Self.number(gps[kCGImagePropertyGPSAltitude]) {
                let below = Self.number(gps[kCGImagePropertyGPSAltitudeRef]) == 1
                location.append(Row(label: "Altitude", value: String(format: "%.0f m", below ? -altitude : altitude)))
            }
        }

        sections = [Section(title: "File", rows: fileRows), Section(title: "Camera", rows: camera),
                    Section(title: "Exposure", rows: exposure), Section(title: "Location", rows: location)]
            .filter { !$0.rows.isEmpty }
    }

    /// The value shown next to `label`, if any.
    public func value(_ label: String) -> String? {
        sections.lazy.flatMap(\.rows).first { $0.label == label }?.value
    }

    private static func number(_ value: Any?) -> Double? {
        switch value {
        case let n as NSNumber: return n.doubleValue
        case let s as String: return Double(s)
        case let list as [Any]: return number(list.first)
        default: return nil
        }
    }

    private static func text(_ value: Any?) -> String? {
        guard let s = value as? String else { return nil }
        let trimmed = s.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}

/// How camera values are written in the info panel.
public enum ExifFormat {
    /// 0.004 → "1/250 s", 2.5 → "2.5 s".
    public static func shutter(_ seconds: Double) -> String {
        seconds >= 0.3 ? "\(short(seconds)) s" : "1/\(Int((1 / seconds).rounded())) s"
    }

    /// 2.8 → "f/2.8", 4 → "f/4".
    public static func aperture(_ f: Double) -> String { "f/\(short(f))" }

    /// 0.7 → "+0.7 EV", −3 → "−3 EV".
    public static func exposureBias(_ ev: Double) -> String {
        let rounded = (ev * 10).rounded() / 10
        if rounded == 0 { return "0 EV" }
        return (rounded > 0 ? "+" : "−") + short(abs(rounded)) + " EV"
    }

    /// 30 mm with a 45 mm full-frame equivalent → "30 mm (45 mm full-frame)".
    public static func focalLength(_ mm: Double, equivalent: Double?) -> String {
        guard let equivalent, Int(equivalent.rounded()) != Int(mm.rounded()) else { return "\(short(mm)) mm" }
        return "\(short(mm)) mm (\(Int(equivalent.rounded())) mm full-frame)"
    }

    public static func fileSize(_ bytes: Int64) -> String {
        String(format: "%.1f MB", Double(bytes) / 1_000_000)
    }

    /// "2019:12:25 11:50:21" → "2019-12-25 11:50:21".
    public static func date(_ exif: String) -> String {
        let parts = exif.split(separator: " ", maxSplits: 1)
        guard let day = parts.first else { return exif }
        return ([day.replacingOccurrences(of: ":", with: "-")] + parts.dropFirst().map(String.init)).joined(separator: " ")
    }

    /// Make and model without saying the brand twice ("NIKON CORPORATION" + "NIKON D40" → "NIKON D40").
    public static func camera(make: String?, model: String?) -> String? {
        switch (make, model) {
        case (nil, nil): return nil
        case (let make?, nil): return make
        case (nil, let model?): return model
        case (let make?, let model?):
            let brand = make.split(separator: " ").first.map { $0.lowercased() } ?? ""
            let first = model.split(separator: " ").first.map { $0.lowercased() } ?? ""
            return brand == first ? model : "\(make) \(model)"
        }
    }

    static let program: [Int: String] = [
        1: "Manual", 2: "Program", 3: "Aperture priority", 4: "Shutter priority",
        5: "Creative", 6: "Action", 7: "Portrait", 8: "Landscape",
    ]

    static let metering: [Int: String] = [
        1: "Average", 2: "Centre-weighted", 3: "Spot", 4: "Multi-spot", 5: "Matrix", 6: "Partial",
    ]

    /// At most one decimal, without a trailing ".0".
    private static func short(_ value: Double) -> String {
        let s = String(format: "%.1f", value)
        return s.hasSuffix(".0") ? String(s.dropLast(2)) : s
    }
}
