import Sentry
import XCTest
@testable import NetMounter

final class UnmountFailureDiagnosticsTests: XCTestCase {
    func testSameExitStatusHasDifferentReasonsWithoutTreatingItAsErrno() {
        let cases: [(String, UnmountFailureReason)] = [
            ("Error Unmounting Disk: Unmount failed: 16 in use by processes", .volumeBusy),
            ("diskutil: unmount failed: Device busy", .volumeBusy),
            ("Error Unmounting: Permission denied", .permissionDenied),
            ("diskutil: Operation not permitted", .permissionDenied),
            ("Volume is not currently mounted", .notFound),
            ("diskutil: No such file or directory", .notFound),
            ("Unmount operation timed out", .timeout),
            ("unrecognized output containing private-test-value", .unknown),
            ("", .unknown)
        ]
        for (output, reason) in cases {
            XCTAssertEqual(UnmountFailureReason(status: 1, stderr: output), reason)
        }
        XCTAssertEqual(UnmountFailureReason(status: 0, stderr: "anything"), .unknown)
    }

    func testDiskutilReasonParticipatesInTagsAndFingerprintButRawOutputDoesNot() {
        let event = Event(level: .error)
        event.tags = ["operation": "unmount", "error_family": "diskutil", "error_code": "1",
                      "diskutil_reason": "volume_busy", "stderr": "private-test-value"]
        DiagnosticsService.sanitize(event)
        XCTAssertEqual(event.tags?["diskutil_reason"], "volume_busy")
        XCTAssertNil(event.tags?["stderr"])
        let busyFingerprint = event.fingerprint
        event.tags = ["operation": "unmount", "error_family": "diskutil", "error_code": "1",
                      "diskutil_reason": "permission_denied"]
        DiagnosticsService.sanitize(event)
        XCTAssertEqual(event.tags?["diskutil_reason"], "permission_denied")
        XCTAssertNotEqual(event.fingerprint, busyFingerprint)
    }

    func testDiskutilReasonIsDroppedOutsideDiskutilFamily() {
        let event = Event(level: .error)
        event.tags = ["operation": "mount", "error_family": "mount", "error_code": "2",
                      "diskutil_reason": "volume_busy"]
        DiagnosticsService.sanitize(event)
        XCTAssertNil(event.tags?["diskutil_reason"])
    }

    func testUnmountErrorKeepsExistingEquatableUseAndCarriesReason() {
        XCTAssertEqual(UnmountError.toolFailed(1), .toolFailed(1))
        if case .toolFailed(1, let reason) = UnmountError.toolFailed(1, reason: .volumeBusy) {
            XCTAssertEqual(reason, .volumeBusy)
        } else {
            XCTFail("expected toolFailed with reason")
        }
        let failure = DiagnosticFailure(UnmountError.toolFailed(1, reason: .volumeBusy))
        XCTAssertEqual(failure.family, "diskutil")
        XCTAssertEqual(failure.code, 1)
        XCTAssertEqual(failure.diskutilReason, .volumeBusy)
        XCTAssertFalse(DiagnosticFailure(UnmountError.toolFailed(1)).expected)
    }
}
