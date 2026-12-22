import Foundation

enum UnmountFailureReason: String {
    case unknown
    case volumeBusy = "volume_busy"
    case permissionDenied = "permission_denied"
    case notFound = "not_found"
    case timeout

    /// Retain only a closed classification, never paths, host names or raw tool output.
    init(status: Int32, stderr: String = "") {
        guard status != 0 else { self = .unknown; return }
        let lines = stderr.lowercased().split(whereSeparator: \.isNewline).map {
            $0.trimmingCharacters(in: .whitespaces)
        }
        if lines.contains(where: { $0.contains("resource busy") || $0.contains("device busy") || $0.contains("in use by") }) {
            self = .volumeBusy
        } else if lines.contains(where: { $0.contains("permission denied") || $0.contains("operation not permitted") }) {
            self = .permissionDenied
        } else if lines.contains(where: { $0.contains("no such file or directory") || $0.contains("is not currently mounted") }) {
            self = .notFound
        } else if lines.contains(where: { $0.contains("timed out") || $0.contains("operation timed out") }) {
            self = .timeout
        } else {
            self = .unknown
        }
    }
}
