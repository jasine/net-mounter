import XCTest
@testable import NetMounter

final class ServerConfigDecodingTests: XCTestCase {
    func testLegacyConfigurationUsesDefaultsForFieldsAddedLater() throws {
        let config = ServerConfig(alias: "NAS", hostname: "nas.local", sharePath: "media")
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(config)) as? [String: Any])
        for key in ["serverProtocol", "autoMountRules", "pinnedFolders", "wolEnabled", "wolPort"] {
            object.removeValue(forKey: key)
        }
        let legacy = try JSONDecoder().decode(ServerConfig.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertEqual(legacy.serverProtocol, .smb)
        XCTAssertTrue(legacy.autoMountRules.isEmpty)
        XCTAssertTrue(legacy.pinnedFolders.isEmpty)
        XCTAssertFalse(legacy.wolEnabled)
        XCTAssertEqual(legacy.wolPort, 9)
    }
}
