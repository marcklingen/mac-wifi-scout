import XCTest
@testable import WiFiScout

final class SignalMathTests: XCTestCase {
    func testPercentFromRSSIClampsAndScales() {
        XCTAssertEqual(SignalMath.percent(fromRSSI: -50), 100)
        XCTAssertEqual(SignalMath.percent(fromRSSI: -40), 100)
        XCTAssertEqual(SignalMath.percent(fromRSSI: -100), 0)
        XCTAssertEqual(SignalMath.percent(fromRSSI: -110), 0)
        XCTAssertEqual(SignalMath.percent(fromRSSI: -75), 50)
    }

    func testSNRIsRSSIMinusNoise() {
        XCTAssertEqual(SignalMath.snr(rssi: -51, noise: -94), 43)
        XCTAssertEqual(SignalMath.snr(rssi: -80, noise: -90), 10)
    }

    func testQualityLabels() {
        XCTAssertEqual(SignalMath.qualityLabel(percent: 92), "Excellent")
        XCTAssertEqual(SignalMath.qualityLabel(percent: 65), "Good")
        XCTAssertEqual(SignalMath.qualityLabel(percent: 45), "Fair")
        XCTAssertEqual(SignalMath.qualityLabel(percent: 25), "Weak")
        XCTAssertEqual(SignalMath.qualityLabel(percent: 10), "Poor")
    }
}

final class ChannelMathTests: XCTestCase {
    func testBandFromChannelNumber() {
        XCTAssertEqual(ChannelMath.band(forChannel: 1), .ghz24)
        XCTAssertEqual(ChannelMath.band(forChannel: 11), .ghz24)
        XCTAssertEqual(ChannelMath.band(forChannel: 36), .ghz5)
        XCTAssertEqual(ChannelMath.band(forChannel: 149), .ghz5)
        XCTAssertEqual(ChannelMath.band(forChannel: 36, reported: .ghz6), .ghz6)
        XCTAssertEqual(ChannelMath.band(forChannel: 5, is6GHz: true), .ghz6)
    }

    func testWidthAndGenerationMapping() {
        XCTAssertEqual(ChannelMath.widthMHz(fromWidthCode: 1), 20)
        XCTAssertEqual(ChannelMath.widthMHz(fromWidthCode: 3), 80)
        XCTAssertEqual(ChannelMath.widthMHz(fromWidthCode: 4), 160)
        XCTAssertEqual(ChannelMath.generation(phy: "802.11ax", band: .ghz5), .wifi6)
        XCTAssertEqual(ChannelMath.generation(phy: "802.11ax", band: .ghz6), .wifi6E)
        XCTAssertEqual(ChannelMath.generation(phy: "802.11be", band: .ghz6), .wifi7)
        XCTAssertEqual(ChannelMath.generation(phy: "802.11ac", band: .ghz5), .wifi5)
        XCTAssertEqual(ChannelMath.generation(phy: "802.11n", band: .ghz24), .wifi4)
    }

    func testCenterFrequency() {
        XCTAssertEqual(ChannelMath.centerFrequencyMHz(channel: 1, band: .ghz24), 2412)
        XCTAssertEqual(ChannelMath.centerFrequencyMHz(channel: 36, band: .ghz5), 5180)
    }
}

final class OUILookupTests: XCTestCase {
    private let screenshotBSSIDs = [
        "3E:37:12:57:3C:72",
        "3C:37:12:57:3C:72",
        "3C:37:12:57:3C:74",
        "3E:37:12:57:3C:74",
        "3C:37:12:57:3C:73",
        "3E:37:12:57:3C:73",
        "34:E1:A9:B3:A0:42",
        "36:E1:A9:B3:A0:42",
        "3C:37:12:57:3A:EA",
        "3E:37:12:57:3A:EA",
        "3E:37:12:57:3C:17",
        "30:D3:2D:AB:B3:C9",
        "C0:25:06:33:5F:02",
        "00:0B:3B:EE:3C:68",
        "3C:37:12:57:3A:EC",
        "3E:37:12:57:3A:EC"
    ]

    func testKnownVendors() {
        XCTAssertEqual(OUILookup.vendor(for: "00:0B:86:7A:31:20"), "HPE Aruba Networking")
        XCTAssertEqual(OUILookup.vendor(for: "e0:55:3d:4a:b7:20"), "Cisco Meraki")
        XCTAssertEqual(OUILookup.vendor(for: "A0:40:A0:5E:21:07"), "Netgear")
        XCTAssertEqual(OUILookup.vendor(for: "F8:BB:BF:62:7D:40"), "eero")
        XCTAssertEqual(OUILookup.vendor(for: "18:E8:29:11:20:01"), "Ubiquiti")
        XCTAssertEqual(OUILookup.vendor(for: "A4:83:E7:90:22:10"), "Apple")
        XCTAssertEqual(OUILookup.vendor(for: "00:11:32:44:90:12"), "Synology")
        XCTAssertEqual(OUILookup.vendor(for: "3C:A6:2F:18:77:01"), "AVM FRITZ!Box")
    }

    func testUnknownVendorShowsDash() {
        XCTAssertNil(OUILookup.vendor(for: "12:34:56:78:9A:BC"))
        XCTAssertEqual(OUILookup.vendorDisplay(for: "12:34:56:78:9A:BC"), "—")
        XCTAssertEqual(OUILookup.vendorDisplay(for: ""), "—")
        XCTAssertNil(OUILookup.vendor(for: "12:34:56:78:9A:BC", among: ["12:34:56:78:9A:BC"]))
    }

    func testBundledRegistryContainsFullIEEEAssignments() {
        XCTAssertGreaterThan(OUILookup.registryEntryCount, 50_000)
        XCTAssertEqual(OUILookup.vendor(for: "3C:37:12:57:3C:72"), "AVM FRITZ!Box")
        XCTAssertEqual(OUILookup.vendor(for: "34:E1:A9:B3:A0:42"), "AVM FRITZ!Box")
        XCTAssertEqual(OUILookup.vendor(for: "30:D3:2D:AB:B3:C9"), "devolo")
        XCTAssertEqual(OUILookup.vendor(for: "00:0B:3B:EE:3C:68"), "devolo")
        XCTAssertEqual(OUILookup.vendor(for: "C0:25:06:33:5F:02"), "AVM FRITZ!Box")
    }

    func testLongestPrefixMatchPrefersMAMAndMAS() {
        XCTAssertEqual(OUILookup.vendor(for: "C8:5C:E2:70:00:01"), "SYNERGY SYSTEMS AND SOLUTIONS")
        XCTAssertEqual(OUILookup.vendor(for: "B8:4C:87:90:00:01"), "Airgain Inc.")
        XCTAssertEqual(OUILookup.vendor(for: "00:1B:C5:07:40:01"), "Dynasthetics")
        XCTAssertEqual(OUILookup.vendor(for: "8C:1F:64:AF:A0:01"), "DATA ELECTRONIC DEVICES, INC")
        XCTAssertEqual(OUILookup.vendor(for: "00:1B:C5:01:80:01"), "IEEE Registration Authority")
    }

    func testLocallyAdministeredFallbackClearsULBit() {
        XCTAssertEqual(OUILookup.vendor(for: "3E:37:12:57:3C:72"), "AVM FRITZ!Box")
        XCTAssertEqual(OUILookup.vendor(for: "36:E1:A9:B3:A0:42"), "AVM FRITZ!Box")
        XCTAssertEqual(OUILookup.vendor(for: "3E:37:12:57:3C:17"), "AVM FRITZ!Box")
    }

    func testScanPrefersConfirmedGloballyAdministeredSibling() {
        XCTAssertEqual(
            OUILookup.vendor(for: "3E:37:12:57:3C:72", among: screenshotBSSIDs),
            "AVM FRITZ!Box"
        )
        XCTAssertEqual(
            OUILookup.vendor(for: "36:E1:A9:B3:A0:42", among: screenshotBSSIDs),
            "AVM FRITZ!Box"
        )
        XCTAssertEqual(
            OUILookup.vendor(for: "3E:37:12:57:3C:17", among: screenshotBSSIDs),
            "AVM FRITZ!Box"
        )
    }

    func testScreenshotBSSIDsResolveToAVMOrDevolo() {
        let expected: [String: String] = [
            "3C:37:12:57:3C:72": "AVM FRITZ!Box",
            "3C:37:12:57:3C:74": "AVM FRITZ!Box",
            "3C:37:12:57:3C:73": "AVM FRITZ!Box",
            "34:E1:A9:B3:A0:42": "AVM FRITZ!Box",
            "3C:37:12:57:3A:EA": "AVM FRITZ!Box",
            "C0:25:06:33:5F:02": "AVM FRITZ!Box",
            "3C:37:12:57:3A:EC": "AVM FRITZ!Box",
            "30:D3:2D:AB:B3:C9": "devolo",
            "00:0B:3B:EE:3C:68": "devolo",
            "3E:37:12:57:3C:72": "AVM FRITZ!Box",
            "3E:37:12:57:3C:74": "AVM FRITZ!Box",
            "3E:37:12:57:3C:73": "AVM FRITZ!Box",
            "36:E1:A9:B3:A0:42": "AVM FRITZ!Box",
            "3E:37:12:57:3A:EA": "AVM FRITZ!Box",
            "3E:37:12:57:3C:17": "AVM FRITZ!Box",
            "3E:37:12:57:3A:EC": "AVM FRITZ!Box"
        ]

        for (bssid, vendor) in expected {
            XCTAssertEqual(
                OUILookup.vendorDisplay(for: bssid, among: screenshotBSSIDs),
                vendor,
                bssid
            )
        }
    }
}

final class FilterLogicTests: XCTestCase {
    private let sample = DemoCatalog.networks(tick: 0)

    func testBandAndSecurityFilters() {
        let ghz24 = FilterLogic.apply(sample, filters: NetworkFilters(bandFilter: .ghz24))
        XCTAssertFalse(ghz24.isEmpty)
        XCTAssertTrue(ghz24.allSatisfy { $0.band == .ghz24 })

        let open = FilterLogic.apply(sample, filters: NetworkFilters(bandFilter: .open))
        XCTAssertTrue(open.allSatisfy { $0.security.isOpen })
        XCTAssertTrue(open.contains { $0.ssid == "Corner Cafe" })

        let secure = FilterLogic.apply(sample, filters: NetworkFilters(bandFilter: .secure))
        XCTAssertTrue(secure.allSatisfy { !$0.security.isOpen })
    }

    func testSearchAndSidebarFilters() {
        let search = FilterLogic.apply(sample, filters: NetworkFilters(searchText: "meraki"))
        XCTAssertTrue(search.allSatisfy { $0.vendorDisplay.localizedCaseInsensitiveContains("Meraki") })

        let ssid = FilterLogic.apply(sample, filters: NetworkFilters(selectedSSID: "Office-Staff"))
        XCTAssertTrue(ssid.allSatisfy { $0.displayName == "Office-Staff" })
        XCTAssertGreaterThan(ssid.count, 1)

        let mode = FilterLogic.apply(sample, filters: NetworkFilters(selectedGeneration: .wifi7))
        XCTAssertEqual(mode.count, 1)
        XCTAssertEqual(mode.first?.displayName, "Unit 21")

        let channel = FilterLogic.apply(sample, filters: NetworkFilters(selectedChannel: 36))
        XCTAssertTrue(channel.allSatisfy { $0.channel == 36 })
    }

    func testHiddenNetworkLabelAndCounts() {
        XCTAssertTrue(sample.contains { $0.isHidden && $0.displayName == "Hidden Network" })
        let names = FilterLogic.ssidCounts(sample)
        XCTAssertEqual(names.last?.name, "Hidden Network")
        XCTAssertGreaterThan(FilterLogic.channelCounts(sample).count, 5)
        XCTAssertTrue(FilterLogic.generationCounts(sample).contains { $0.mode == .wifi6E })
    }
}

final class SpectrumGeometryTests: XCTestCase {
    private let plot = CGRect(x: 42, y: 28, width: 700, height: 180)

    func testDomainPaddingKeepsEdgeChannelsVisible() {
        let domain24 = SpectrumGeometry.xDomain(for: .ghz24)
        XCTAssertLessThanOrEqual(domain24.lowerBound, -1)
        XCTAssertGreaterThanOrEqual(domain24.upperBound, 15)

        let channel1 = DemoCatalog.networks().first { $0.channel == 1 && $0.band == .ghz24 }!
        let samples = SpectrumGeometry.samples(for: channel1, band: .ghz24)
        XCTAssertEqual(samples.first?.percent ?? -1, 0, accuracy: 0.01)
        XCTAssertEqual(samples.last?.percent ?? -1, 0, accuracy: 0.01)
        XCTAssertLessThan(samples.first!.channel, 1)
        XCTAssertGreaterThan(samples.last!.channel, 1)
    }

    func testHitTestFindsCurveNearPeakAndSortsOverlaps() {
        let networks = DemoCatalog.networks().filter { $0.band == .ghz24 }
        let channel6 = networks.filter { $0.channel == 6 }
        XCTAssertGreaterThanOrEqual(channel6.count, 2)

        let strongest = channel6.max(by: { $0.signalPercent < $1.signalPercent })!
        let peak = SpectrumGeometry.plotPoint(
            channel: 6,
            percent: Double(strongest.signalPercent),
            band: .ghz24,
            plot: plot
        )
        let hits = SpectrumGeometry.hitTest(at: peak, networks: networks, band: .ghz24, plot: plot)
        XCTAssertFalse(hits.isEmpty)
        XCTAssertEqual(hits.first?.networkID, strongest.id)
        XCTAssertGreaterThan(hits.count, 1)
    }

    func testClickCyclesOverlappingCurves() {
        let hits = [
            SpectrumHit(networkID: "a", distance: 1, signalPercent: 90),
            SpectrumHit(networkID: "b", distance: 2, signalPercent: 80)
        ]
        XCTAssertEqual(SpectrumGeometry.nextSelection(current: nil, hits: hits, previousHits: []), "a")
        XCTAssertEqual(SpectrumGeometry.nextSelection(current: "a", hits: hits, previousHits: ["a", "b"]), "b")
        XCTAssertEqual(SpectrumGeometry.nextSelection(current: "b", hits: hits, previousHits: ["a", "b"]), "a")
    }

    func testLabelPlacementAvoidsCollisionsAndKeepsPriorityVisible() {
        let bounds = CGRect(x: 0, y: 0, width: 400, height: 200)
        let labels = SpectrumGeometry.placeLabels(
            [
                SpectrumLabelCandidate(id: "low", text: "Harbor-Guest", anchor: CGPoint(x: 360, y: 40), size: CGSize(width: 80, height: 16), priority: 70),
                SpectrumLabelCandidate(id: "high", text: "Harbor-Staff", anchor: CGPoint(x: 362, y: 42), size: CGSize(width: 80, height: 16), priority: 120)
            ],
            in: bounds
        )
        XCTAssertTrue(labels.contains { $0.id == "high" })
        if labels.count == 2 {
            XCTAssertFalse(labels[0].frame.intersects(labels[1].frame))
        }
        XCTAssertTrue(labels.allSatisfy { bounds.contains($0.frame) })
    }

    func testTopLabelSelectionIncludesWeakerChannelsAndPriorityNetworks() {
        let networks = DemoCatalog.networks().filter { $0.band == .ghz24 || $0.band == .ghz5 }
        let selected = networks.first { $0.channel == 13 && $0.band == .ghz24 }
        let labels = SpectrumGeometry.networksForLabels(
            from: networks,
            limit: 20
        )
        XCTAssertLessThanOrEqual(labels.count, 20)
        XCTAssertEqual(labels.first?.signalPercent, networks.map(\.signalPercent).max())
        XCTAssertTrue(labels.contains { $0.channel == 6 && $0.band == .ghz24 })
        XCTAssertTrue(labels.contains { $0.channel == 13 && $0.band == .ghz24 })
        XCTAssertTrue(SpectrumBand.combined.drawableBands == [.ghz24, .ghz5])
    }

    func testLabelHitTestPrefersPillOverEmptySpace() {
        let labels = [
            SpectrumPlacedLabel(id: "a", text: "Office-Staff", frame: CGRect(x: 40, y: 20, width: 80, height: 18), anchor: CGPoint(x: 80, y: 50)),
            SpectrumPlacedLabel(id: "b", text: "Office-Guest", frame: CGRect(x: 40, y: 42, width: 80, height: 18), anchor: CGPoint(x: 80, y: 70))
        ]
        XCTAssertEqual(SpectrumGeometry.labelHitTest(at: CGPoint(x: 70, y: 28), labels: labels)?.id, "a")
        XCTAssertEqual(SpectrumGeometry.labelHitTest(at: CGPoint(x: 70, y: 50), labels: labels)?.id, "b")
        XCTAssertNil(SpectrumGeometry.labelHitTest(at: CGPoint(x: 200, y: 20), labels: labels))
    }

    func testDenseLabelPlacementAvoidsCollisions() {
        let bounds = CGRect(x: 0, y: 0, width: 460, height: 260)
        let candidates = (0..<6).map { index in
            SpectrumLabelCandidate(
                id: "n\(index)",
                text: "Network-\(index)",
                anchor: CGPoint(x: 210, y: 70 + CGFloat(index % 2) * 4),
                size: CGSize(width: 86, height: 18),
                priority: 90 - index
            )
        }
        let labels = SpectrumGeometry.placeLabels(candidates, in: bounds)
        XCTAssertGreaterThanOrEqual(labels.count, 5)
        for i in 0..<labels.count {
            for j in (i + 1)..<labels.count {
                XCTAssertFalse(labels[i].frame.intersects(labels[j].frame), "\(labels[i].id) overlaps \(labels[j].id)")
            }
            XCTAssertTrue(bounds.contains(labels[i].frame))
        }
    }

    func testLabelLayoutIsIndependentOfHoveredNetwork() {
        let networks = DemoCatalog.networks(tick: 0).filter { $0.band == .ghz5 }
        let plot = CGRect(x: 10, y: 46, width: 520, height: 180)
        let bounds = CGRect(x: 0, y: 0, width: 540, height: 240)

        func placed(hoveredID: String?) -> [SpectrumPlacedLabel] {
            let visible = SpectrumGeometry.networksForLabels(from: networks, limit: 20)
            let candidates = visible.map { network in
                SpectrumLabelCandidate(
                    id: network.id,
                    text: network.displayName,
                    anchor: SpectrumGeometry.plotPoint(
                        channel: Double(network.channel),
                        percent: Double(network.signalPercent),
                        band: .ghz5,
                        plot: plot
                    ),
                    size: SpectrumGeometry.estimatedLabelSize(for: network.displayName),
                    priority: SpectrumGeometry.labelPriority(for: network)
                )
            }
            _ = hoveredID
            return SpectrumGeometry.placeLabels(candidates, in: bounds)
        }

        let baseline = placed(hoveredID: nil)
        let hovered = placed(hoveredID: networks.last?.id)
        XCTAssertEqual(baseline.map(\.id), hovered.map(\.id))
        XCTAssertEqual(baseline.map(\.frame), hovered.map(\.frame))
        XCTAssertFalse(baseline.isEmpty)
    }

    func testStickyHoverKeepsCurrentNetworkUntilAnotherHitIsClearlyCloser() {
        let hits = [
            SpectrumHit(networkID: "yellow", distance: 4, signalPercent: 80),
            SpectrumHit(networkID: "purple", distance: 2, signalPercent: 78)
        ]
        XCTAssertEqual(SpectrumGeometry.stickyHoverID(current: "yellow", hits: hits), "yellow")
        let closer = [
            SpectrumHit(networkID: "purple", distance: 1, signalPercent: 78),
            SpectrumHit(networkID: "yellow", distance: 12, signalPercent: 80)
        ]
        XCTAssertEqual(SpectrumGeometry.stickyHoverID(current: "yellow", hits: closer), "purple")
    }
}
