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

    private var sample: [Destination] {
        [
            make("macOS", "My Mac", os: "macOS"),
            make("device", "Alex-iPhone", version: "27.0", transport: "wired"),
            make("simulator", "iPhone 17", version: "27.2"),
            make("simulator", "iPad Pro", version: "27.2"),
            make("simulator", "Apple Watch Ultra", os: "watchOS", version: "12.0"),
        ]
    }

    @Test func blankQueryKeepsEverything() {
        #expect(DestinationGroup.groups(for: sample, matching: "") == DestinationGroup.groups(for: sample))
        #expect(DestinationGroup.groups(for: sample, matching: "  ") == DestinationGroup.groups(for: sample))
    }

    @Test func filterMatchesNameCaseInsensitivelyAndDropsEmptyGroups() {
        let groups = DestinationGroup.groups(for: sample, matching: "ipad")
        #expect(groups.map(\.title) == ["iOS 27.2 Simulators"])
        #expect(groups[0].destinations.map(\.name) == ["iPad Pro"])
        #expect(groups[0].showsOSInRow == false)
    }

    @Test func filterMatchesOSAndVersion() {
        #expect(DestinationGroup.groups(for: sample, matching: "WATCHOS").flatMap(\.destinations).map(\.name)
            == ["Apple Watch Ultra"])
        #expect(DestinationGroup.groups(for: sample, matching: "27.2").flatMap(\.destinations).map(\.name)
            == ["iPhone 17", "iPad Pro"])
        #expect(DestinationGroup.groups(for: sample, matching: "macos").map(\.title) == ["This Mac"])
    }

    @Test func filterMatchesDisplayName() {
        let groups = DestinationGroup.groups(for: sample, matching: "iphone (ios 27.0")
        #expect(groups.map(\.title) == ["Devices"])
    }

    @Test func filterWithNoMatchesIsEmpty() {
        #expect(DestinationGroup.groups(for: sample, matching: "pixel").isEmpty)
    }

    @Test func outputFlagsGoBeforePassthrough() {
        #expect(SweetPadClient.withOutputFlags(["run", "--", "A=1"], ["-o", "ndjson"]) == ["run", "-o", "ndjson", "--", "A=1"])
        #expect(SweetPadClient.withOutputFlags(["build"], ["-o", "json"]) == ["build", "-o", "json"])
    }

    @Test func resolvedHighlightKeepsAVisibleHighlight() {
        #expect(DestinationSearchList.resolvedHighlight("b", visible: ["a", "b", "c"]) == "b")
    }

    @Test func resolvedHighlightFallsBackToFirstVisible() {
        #expect(DestinationSearchList.resolvedHighlight("gone", visible: ["a", "b"]) == "a")
        #expect(DestinationSearchList.resolvedHighlight("gone", visible: ["only"]) == "only")
    }

    @Test func resolvedHighlightWithNilHighlightUsesFirstVisible() {
        #expect(DestinationSearchList.resolvedHighlight(nil, visible: ["a", "b"]) == "a")
    }

    @Test func resolvedHighlightIsNilWhenNothingIsVisible() {
        #expect(DestinationSearchList.resolvedHighlight("a", visible: []) == nil)
        #expect(DestinationSearchList.resolvedHighlight(nil, visible: []) == nil)
    }
}
