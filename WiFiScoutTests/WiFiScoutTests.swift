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
