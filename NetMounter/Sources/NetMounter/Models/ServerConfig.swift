import Foundation

enum NetworkProtocol: String, Codable, CaseIterable {
    case smb
    case afp
    case nfs
    case webdav

    var scheme: String {
        switch self {
        case .smb: return "smb"
        case .afp: return "afp"
        case .nfs: return "nfs"
        case .webdav: return "https" // WebDAV over HTTPS
        }
    }

    /// Default port used for connectivity checks
    var defaultPort: UInt16 {
        switch self {
        case .smb: return 445
        case .afp: return 548
        case .nfs: return 2049
        case .webdav: return 443
        }
    }

    /// 用于 UI 显示的协议名称
    var displayName: String {
        switch self {
        case .smb: return "SMB"
        case .afp: return "AFP"
        case .nfs: return "NFS"
        case .webdav: return "WebDAV"
        }
    }
}

struct PinnedFolder: Codable, Identifiable {
    let id: UUID
    var name: String
    var subpath: String

    init(id: UUID = UUID(), name: String, subpath: String) {
        self.id = id
        self.name = name
        self.subpath = subpath
    }
}

struct AutoMountRule: Codable, Identifiable {
    var id: UUID = UUID()
    var fingerprint: NetworkFingerprint
    var enabled: Bool = true
}

struct ServerConfig: Codable, Identifiable {
    var id: UUID = UUID()
    var alias: String
    var serverProtocol: NetworkProtocol = .smb
    var hostname: String
    var sharePath: String // e.g., "shared" in smb://host/shared
    var username: String?
    // We store a reference to the password in the Keychain, not the password itself.
    var keychainItemId: String?
    
    // Missing in older configurations: ordinary-user NFS mounts are the default.
    var nfsReservedPort: Bool?

    var usesReservedNFSPort: Bool {
        get { nfsReservedPort ?? false }
        set { nfsReservedPort = newValue }
    }

    // Auto-mount rules
    var autoMountRules: [AutoMountRule] = []
    var pinnedFolders: [PinnedFolder] = []

    // Wake-on-LAN
    var wolEnabled: Bool = false
    var wolMACAddress: String?
    var wolBroadcastAddress: String?
    var wolPort: UInt16 = 9

    var normalizedSharePath: String {
        sharePath.trimmingCharacters(in: CharacterSet(charactersIn: "/\\").union(.whitespacesAndNewlines))
    }

    /// A mount needs a concrete share/export path — `smb://host` with no share
    /// (or NFS with no export) is not a mountable target and must be rejected
    /// before calling into NetFS, which otherwise hangs on such input.
    var isValidMountTarget: Bool {
        !normalizedSharePath.isEmpty && (serverProtocol != .nfs || !normalizedSharePath.split(separator: "/").contains { $0 == "." || $0 == ".." })
    }

    var isValidHostname: Bool {
        !hostname.isEmpty && !hostname.hasPrefix("-") && hostname.rangeOfCharacter(from: .whitespacesAndNewlines) == nil
            && !hostname.contains("/") && !hostname.contains("\\") && !hostname.contains("@")
            && URL(string: mountURLString)?.host != nil
    }

    var validationMessage: String? {
        if alias.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return String(localized: "Enter a name for this server.", bundle: .module)
        }
        if !isValidHostname {
            return String(localized: "Enter a hostname or IP only, without a protocol prefix, slashes, or spaces.", bundle: .module)
        }
        if !isValidMountTarget {
            return String(localized: "Enter a share or export path.", bundle: .module)
        }
        return nil
    }

    mutating func setAutoMountEnabled(_ enabled: Bool, fingerprint: NetworkFingerprint?) {
        if enabled && autoMountRules.isEmpty, let fingerprint {
            autoMountRules.append(AutoMountRule(fingerprint: fingerprint))
        } else {
            for index in autoMountRules.indices { autoMountRules[index].enabled = enabled }
        }
    }

    var hasEnabledAutoMountRules: Bool {
        autoMountRules.contains { $0.enabled }
    }

    func shouldAutoMount(for fingerprint: NetworkFingerprint?, isVPN: Bool) -> Bool {
        guard hasEnabledAutoMountRules else { return false }
        let fingerprintMatch = fingerprint.map { fp in
            autoMountRules.contains { $0.enabled && $0.fingerprint.matches(fp) }
        } ?? false
        return fingerprintMatch || isVPN
    }
    
    var shareURL: URL? {
        var components = URLComponents()
        components.scheme = "netmounter"
        components.host = "add"
        components.queryItems = [
            URLQueryItem(name: "host", value: hostname),
            URLQueryItem(name: "proto", value: serverProtocol.rawValue),
            URLQueryItem(name: "share", value: sharePath),
            URLQueryItem(name: "alias", value: alias),
        ]
        return components.url
    }

    var urlString: String {
        var components = URLComponents()
        components.scheme = serverProtocol.scheme
        components.host = hostname

        let cleanPath = normalizedSharePath

        // Path must start with / for URLComponents
        let pathToAdd = "/\(cleanPath)"

        // If sharePath is empty (or became empty), we might just want to point to root if allowed,
        // but typically for smb mounting we want a share.
        // If empty, URLComponents.path = "/" results in smb://host/
        if !cleanPath.isEmpty {
            components.path = pathToAdd
        }

        if let user = username, !user.isEmpty {
            components.user = user
        }

        return components.string ?? ""
    }

    /// URL for mounting — deliberately WITHOUT credentials in the URL.
    /// Credentials are passed as separate arguments to NetFSMountURLAsync;
    /// embedding the username in the URL *and* passing it as an argument makes
    /// the mount hang. Used only for mounting, not for display (see urlString).
    var mountURLString: String {
        var components = URLComponents()
        components.scheme = serverProtocol.scheme
        components.host = hostname
        let cleanPath = normalizedSharePath
        if !cleanPath.isEmpty {
            components.path = "/\(cleanPath)"
        }
        return components.string ?? ""
    }
}

private extension ServerConfig {
    enum CodingKeys: String, CodingKey {
        case id
        case alias
        case serverProtocol
        case hostname
        case sharePath
        case username
        case keychainItemId
        case nfsReservedPort
        case autoMountRules
        case pinnedFolders
        case wolEnabled
        case wolMACAddress
        case wolBroadcastAddress
        case wolPort
    }
}

extension ServerConfig {
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID(),
            alias: try container.decode(String.self, forKey: .alias),
            serverProtocol: try container.decodeIfPresent(NetworkProtocol.self, forKey: .serverProtocol) ?? .smb,
            hostname: try container.decode(String.self, forKey: .hostname),
            sharePath: try container.decode(String.self, forKey: .sharePath),
            username: try container.decodeIfPresent(String.self, forKey: .username),
            keychainItemId: try container.decodeIfPresent(String.self, forKey: .keychainItemId),
            nfsReservedPort: try container.decodeIfPresent(Bool.self, forKey: .nfsReservedPort),
            autoMountRules: try container.decodeIfPresent([AutoMountRule].self, forKey: .autoMountRules) ?? [],
            pinnedFolders: try container.decodeIfPresent([PinnedFolder].self, forKey: .pinnedFolders) ?? [],
            wolEnabled: try container.decodeIfPresent(Bool.self, forKey: .wolEnabled) ?? false,
            wolMACAddress: try container.decodeIfPresent(String.self, forKey: .wolMACAddress),
            wolBroadcastAddress: try container.decodeIfPresent(String.self, forKey: .wolBroadcastAddress),
            wolPort: try container.decodeIfPresent(UInt16.self, forKey: .wolPort) ?? 9
        )
    }
}
