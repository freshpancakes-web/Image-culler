import Foundation

/// File extensions (uppercased, no dot) the app shows.
public enum SupportedFormats {
    public static let raw: Set<String> = [
        "CR2", "CR3", "CRW", "NEF", "NRW", "ARW", "SR2", "SRF", "RAF", "ORF",
        "RW2", "PEF", "DNG", "SRW", "3FR", "IIQ", "ERF", "MEF", "MOS", "X3F",
    ]
    public static let raster: Set<String> = ["JPG", "JPEG", "HEIC", "HEIF", "PNG", "TIF", "TIFF"]
    public static var all: Set<String> { raw.union(raster) }
}
