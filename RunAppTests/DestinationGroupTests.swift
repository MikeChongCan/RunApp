import Foundation
@testable import RunApp
import Testing

struct DestinationGroupTests {
    private func make(_ kind: String, _ name: String, os: String = "iOS", version: String = "", transport: String? = nil) -> Destination {
        Destination(
            sweetPadKind: kind, name: name, os: os, osVersion: version, udid: kind == "macOS" ? nil : name,
            destination: name, booted: nil, connection: kind == "device" ? "connected" : nil,
            transport: transport, pairing: nil
        )
    }

    @Test func groupsMacDevicesAndSimulatorsByRuntime() {
        let groups = DestinationGroup.groups(for: [
            make("macOS", "My Mac", os: "macOS"),
            make("simulator", "iPhone 17", version: "27.2"),
            make("device", "Alex-iPhone", version: "27.0", transport: "wired"),
            make("simulator", "iPhone 17 Pro", version: "26.5"),
            make("simulator", "iPad Pro", version: "27.2"),
        ])
        #expect(groups.map(\.title) == ["This Mac", "Devices", "iOS 27.2 Simulators", "iOS 26.5 Simulators"])
        #expect(groups[2].destinations.map(\.name) == ["iPhone 17", "iPad Pro"])
        #expect(groups[2].itemTitle(groups[2].destinations[0]) == "iPhone 17")
        #expect(groups[1].itemTitle(groups[1].destinations[0]) == "Alex-iPhone (iOS 27.0) · USB")
    }

    @Test func outputFlagsGoBeforePassthrough() {
        #expect(SweetPadClient.withOutputFlags(["run", "--", "A=1"], ["-o", "ndjson"]) == ["run", "-o", "ndjson", "--", "A=1"])
        #expect(SweetPadClient.withOutputFlags(["build"], ["-o", "json"]) == ["build", "-o", "json"])
    }
}
