//  FyrirtaekiKitTests — FELAG
//  © 2026 NNV ehf.

import XCTest
@testable import FyrirtaekiKit

final class FyrirtaekiKitTests: XCTestCase {

    // MARK: Hjálparfall

    private var tempDir: URL!
    private var fileURL: URL!
    private var store: CompanyStore!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("felag-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        fileURL = tempDir.appendingPathComponent("companies.xml")
        store = CompanyStore(fileURL: fileURL)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    private func sampleCompany(name: String = "KOA arkitektar ehf.") -> Company {
        Company(name: name,
                kennitala: "4702221580",
                vskNumber: "123456",
                street: "Laugavegur 1",
                postalCode: "101",
                city: "Reykjavík",
                phone: "5551234",
                email: "koa@example.is",
                website: "https://koa.is",
                bankAccount: "0101-26-123456",
                tagline: "Arkitektar",
                logoData: Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]))
    }

    // MARK: XML hringekja

    func testRoundTripPreservesEverything() throws {
        let a = sampleCompany()
        let b = Company(name: "Kaffi Selja ehf.", kennitala: "5203194760")
        let original = CompanyFile(active: b.id.uuidString, companies: [a, b])

        try store.save(original)
        let loaded = store.load()

        XCTAssertEqual(loaded, original)
        XCTAssertEqual(loaded.companies.count, 2)
        XCTAssertEqual(loaded.companies[0].logoData, a.logoData)
        XCTAssertEqual(loaded.active, b.id.uuidString)
    }

    func testXMLIsHumanReadableWithRootAttributes() throws {
        let company = sampleCompany()
        let file = CompanyFile(active: company.id.uuidString, companies: [company])
        try store.save(file)

        let xml = try String(contentsOf: fileURL, encoding: .utf8)
        XCTAssertTrue(xml.contains("<companies active=\"\(company.id.uuidString)\">"),
                      "active á að vera attribute á rótinni:\n\(xml)")
        XCTAssertTrue(xml.contains("<company>"), "færslur eiga að heita <company>")
        XCTAssertTrue(xml.contains("<kennitala>4702221580</kennitala>"))
    }

    func testMissingFileReturnsOneDefaultCompany() {
        let loaded = store.load()
        XCTAssertEqual(loaded.companies.count, 1)
        XCTAssertEqual(loaded.companies[0].name, "")
    }

    func testCorruptFileReturnsOneDefaultCompany() throws {
        try Data("ekki xml".utf8).write(to: fileURL)
        let loaded = store.load()
        XCTAssertEqual(loaded.companies.count, 1)
    }

    func testActiveFallbackWhenIDNotFound() throws {
        let a = sampleCompany()
        let file = CompanyFile(active: UUID().uuidString, companies: [a])
        try store.save(file)
        let loaded = store.load()
        XCTAssertEqual(loaded.active, a.id.uuidString)
    }

    func testRepeatedWritesNeverTorn() throws {
        let company = sampleCompany()
        for i in 0..<50 {
            var c = company
            c.name = "Fyrirtæki \(i)"
            try store.save(CompanyFile(active: c.id.uuidString, companies: [c]))
            let loaded = store.load()
            XCTAssertEqual(loaded.companies[0].name, "Fyrirtæki \(i)")
        }
    }

    // MARK: Kennitala

    func testKennitalaChecksum() {
        XCTAssertNotNil(Kennitala("4702221580"))          // gild (vartala 8)
        XCTAssertNotNil(Kennitala("4702221581"))          // síðasti stafur er aldarstafur — vartalan breytist ekki
        XCTAssertNil(Kennitala("4702221510"))             // röng vartala (ætti 8, fær 1)
        XCTAssertNil(Kennitala("470222158"))              // of stutt
        XCTAssertNil(Kennitala("47022215800"))            // of löng
        XCTAssertNil(Kennitala("abcdefghij"))             // ekki tölur
        XCTAssertEqual(Kennitala("4702221580")?.formatted, "470222-1580")
        XCTAssertEqual(Kennitala.isValidOrEmpty(""), true)
        XCTAssertEqual(Kennitala.isValidOrEmpty("4702221510"), false)
    }

    // MARK: Bankareikningur

    func testBankAccountFormat() {
        let acc = BankAccount("0101-26-123456")
        XCTAssertNotNil(acc)
        XCTAssertEqual(acc?.bank, "0101")
        XCTAssertEqual(acc?.ledger, "26")
        XCTAssertEqual(acc?.number, "123456")
        XCTAssertEqual(acc?.formatted, "0101-26-123456")
        XCTAssertEqual(acc?.digits, "010126123456")
        XCTAssertNil(BankAccount("0101-26-12345"))        // 11 tölustafir
        XCTAssertNil(BankAccount(""))
        XCTAssertEqual(BankAccount.isValidOrEmpty(""), true)
        XCTAssertEqual(BankAccount.isValidOrEmpty("12"), false)
    }

    // MARK: Útgáfa skrárinnar (FelagSkeyti)

    func testSkeytiRoundTrip() throws {
        let skeyti = FelagSkeyti(serial: 1_758_000_000,
                                 generated: Date(timeIntervalSince1970: 1_758_000_000),
                                 active: UUID().uuidString,
                                 companies: [sampleCompany(), sampleCompany(name: "NNV ehf.")])
        let aftur = try FelagSkeyti.decode(try skeyti.jsonEncoded())
        XCTAssertEqual(aftur, skeyti)
        XCTAssertEqual(aftur.companies.map(\.kennitala), skeyti.companies.map(\.kennitala))
    }

    /// Einstefnureglan: aðeins hærra raðnúmer er tekið gilt. Jafnt númer telst
    /// ekki nýrra — annars myndi sama skráin ganga fram og til baka.
    func testSkeytiTekurAdeinsVidHaerraRadnumeri() {
        let skeyti = FelagSkeyti(serial: 12, generated: .now, active: "", companies: [sampleCompany()])
        XCTAssertTrue(skeyti.erNyrraEn(11))
        XCTAssertFalse(skeyti.erNyrraEn(12))
        XCTAssertFalse(skeyti.erNyrraEn(13))
    }

    /// Hópauðkennið er ekki það sama á pöllunum — macOS ber teymið, iOS `group.`.
    func testHopurBerRettForskeyti() {
        #if os(macOS)
        XCTAssertEqual(Sameign.hopur, "WS56KAUU82.is.nnv.felag")
        XCTAssertTrue(FelagForrit.aThessumPalli.contains(.rukk))
        XCTAssertFalse(FelagForrit.aThessumPalli.contains(.billtobook))
        #else
        XCTAssertEqual(Sameign.hopur, "group.is.nnv.felag")
        XCTAssertTrue(FelagForrit.aThessumPalli.contains(.billtobook))
        #endif
        XCTAssertEqual(FelagForrit.billtobook.pallur, .ios)
        XCTAssertEqual(FelagForrit.rukk.pallur, .mac)
    }
}
