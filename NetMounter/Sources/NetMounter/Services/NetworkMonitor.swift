import Foundation
import Network
import CoreWLAN
import SystemConfiguration
import Combine
import Logging

private let logger = Logger(label: "NetworkMonitor")

class NetworkMonitor: ObservableObject {
    static let shared = NetworkMonitor()
    
    @Published var currentPath: NWPath?
    @Published var currentFingerprint: NetworkFingerprint?
    
    private var monitor: NWPathMonitor?
    private var monitorGeneration = UUID()
    private let monitorLock = NSLock()
    private let queue = DispatchQueue(label: "NetworkMonitor")
    private var cancellables = Set<AnyCancellable>()
    private let pathSubject = PassthroughSubject<(path: NWPath, generation: UUID), Never>()
    
    init(startMonitoring: Bool = true) {
        if startMonitoring { self.startMonitoring() }
    }
    
    func startMonitoring() {
        monitorLock.lock()
        let isMonitoring = monitor != nil
        monitorLock.unlock()
        guard !isMonitoring else { return }
        // Setup the pipeline:
        // 1. Receive path update
        // 2. Debounce to avoid rapid fluctuations (e.g. signal changes)
        // 3. Process on background queue (get SSID, etc.)
        // 4. Update Main properties only if changed
        
        pathSubject
            .debounce(for: .milliseconds(500), scheduler: queue)
            .sink { [weak self] path in
                self?.processPathUpdate(path.path, generation: path.generation)
            }
            .store(in: &cancellables)
            
        restartPathMonitor()
    }

    /// Restarting NWPathMonitor yields an initial path, even if the network is unchanged.
    /// Old asynchronous gateway lookups cannot publish into the new generation.
    func refreshAfterWake() {
        currentFingerprint = nil
        monitorLock.lock()
        let isMonitoring = monitor != nil
        monitorLock.unlock()
        if isMonitoring { restartPathMonitor() }
    }

    private func restartPathMonitor() {
        let generation = UUID()
        monitorLock.lock()
        monitor?.cancel()
        monitorGeneration = generation
        let next = NWPathMonitor()
        monitor = next
        monitorLock.unlock()
        next.pathUpdateHandler = { [weak self] path in
            self?.pathSubject.send((path, generation))
        }
        next.start(queue: queue)
    }

    private var currentMonitorGeneration: UUID {
        monitorLock.lock()
        defer { monitorLock.unlock() }
        return monitorGeneration
    }
    
    private func processPathUpdate(_ path: NWPath, generation: UUID) {
        var ssid: String? = nil
        var interfaceType: InterfaceType = .other

        // This runs on 'queue' (background), so XPC calls here won't block Main
        if path.usesInterfaceType(.wifi) {
            interfaceType = .wifi
            // Try to get SSID
            let client = CWWiFiClient.shared()
            if let interface = client.interface() {
                ssid = interface.ssid()
            }
        } else if path.usesInterfaceType(.wiredEthernet) {
            interfaceType = .wired
        }

        // If we are disconnected
        if path.status != .satisfied {
            DispatchQueue.main.async { [weak self] in
                guard let self = self, self.currentMonitorGeneration == generation else { return }
                self.currentPath = path
                if self.currentFingerprint != nil {
                    self.currentFingerprint = nil
                    logger.info("Network disconnected")
                }
            }
            return
        }

        // Always resolve gateway MAC as fallback when SSID is unavailable.
        if ssid == nil {
            DispatchQueue.global(qos: .utility).async { [weak self] in
                let gatewayMac = Self.getDefaultGatewayMAC()
                let fingerprint = NetworkFingerprint(
                    ssid: ssid,
                    gatewayMac: gatewayMac, interfaceType: interfaceType
                )
                self?.publishFingerprint(fingerprint, path: path, generation: generation)
            }
        } else {
            let fingerprint = NetworkFingerprint(
                ssid: ssid,
                gatewayMac: nil, interfaceType: interfaceType
            )
            publishFingerprint(fingerprint, path: path, generation: generation)
        }
    }

    private func publishFingerprint(_ fingerprint: NetworkFingerprint, path: NWPath, generation: UUID) {
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.currentMonitorGeneration == generation else { return }
            self.currentPath = path
            if self.currentFingerprint != fingerprint {
                self.currentFingerprint = fingerprint
                DiagnosticsService.shared.breadcrumb(.networkChanged)
                logger.info("Network changed: \(String(describing: self.currentFingerprint))")
            }
        }
    }

    deinit { monitor?.cancel() }

    static func resolveCommand(_ candidates: [String]) -> String? {
        candidates.first { FileManager.default.fileExists(atPath: $0) }
    }

    /// Resolve the default gateway's MAC address for network fingerprinting.
    /// Prefers SystemConfiguration: on recent macOS `arp` can report "no entry" to apps.
    private static func getDefaultGatewayMAC() -> String? {
        // configd may publish the resolved address shortly after the path becomes satisfied.
        for attempt in 0..<5 {
            if attempt > 0 { Thread.sleep(forTimeInterval: 1) }
            if let mac = systemConfigurationGatewayMAC() { return mac }
        }
        return arpGatewayMAC()
    }

    private static func systemConfigurationGatewayMAC() -> String? {
        guard let store = SCDynamicStoreCreate(nil, "NetMounter" as CFString, nil, nil),
              let global = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any],
              let service = global["PrimaryService"] as? String,
              let ipv4 = SCDynamicStoreCopyValue(store, "State:/Network/Service/\(service)/IPv4" as CFString) as? [String: Any],
              let mac = ipv4["ARPResolvedHardwareAddress"] as? String else { return nil }
        return normalizedMAC(mac)
    }

    /// Matches the `arp` notation (no leading zeros) used by already saved rules.
    static func normalizedMAC(_ mac: String) -> String? {
        let bytes = mac.split(separator: ":").compactMap { UInt8($0, radix: 16) }
        guard bytes.count == 6 else { return nil }
        return bytes.map { String($0, radix: 16) }.joined(separator: ":")
    }

    private static func arpGatewayMAC() -> String? {
        guard let routePath = resolveCommand(["/sbin/route", "/usr/sbin/route"]) else { return nil }
        guard let arpPath = resolveCommand(["/usr/sbin/arp", "/sbin/arp"]) else { return nil }

        guard let gatewayIP = runCommand(routePath, arguments: ["-n", "get", "default"])
            .components(separatedBy: "\n")
            .first(where: { $0.contains("gateway:") })?
            .components(separatedBy: ":")
            .last?
            .trimmingCharacters(in: .whitespaces),
              !gatewayIP.isEmpty else { return nil }

        // 2. Resolve MAC via `arp`
        guard let arpLine = runCommand(arpPath, arguments: ["-n", gatewayIP])
            .components(separatedBy: "\n")
            .first(where: { $0.contains(gatewayIP) }) else { return nil }

        // arp output format: "? (192.168.1.1) at aa:bb:cc:dd:ee:ff on en0 ..."
        return Self.parseMACFromARPLine(arpLine)
    }

    private static let vpnInterfacePrefixes = ["utun", "ipsec", "ppp"]

    func isVPNRouted(host: String) -> Bool {
        guard let routePath = Self.resolveCommand(["/sbin/route", "/usr/sbin/route"]) else { return false }
        let output = Self.runCommand(routePath, arguments: ["-n", "get", host])
        guard let interfaceLine = output.components(separatedBy: "\n")
            .first(where: { $0.contains("interface:") }),
              let iface = interfaceLine.components(separatedBy: ":")
            .last?.trimmingCharacters(in: .whitespaces) else { return false }
        return Self.vpnInterfacePrefixes.contains(where: { iface.hasPrefix($0) })
    }

    static func parseMACFromARPLine(_ line: String) -> String? {
        let parts = line.components(separatedBy: " ")
        guard let atIndex = parts.firstIndex(of: "at"), atIndex + 1 < parts.count else { return nil }
        let mac = parts[atIndex + 1]
        guard mac.contains(":"), mac != "(incomplete)" else { return nil }
        return mac
    }

    static func runCommand(_ path: String, arguments: [String]) -> String {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            return String(data: data, encoding: .utf8) ?? ""
        } catch {
            return ""
        }
    }
}
