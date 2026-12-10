//  BankareikningarTests — FELAG
//  Fleiri en einn bankareikningur á fyrirtæki, og eldri companies.xml sem hafa aðeins einn.
//  © 2026 NNV ehf.

import XCTest
@testable import FyrirtaekiKit

final class BankareikningarTests: XCTestCase {

    private var fileURL: URL!

    override func setUpWithError() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("felag-reikningar-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        fileURL = dir.appendingPathComponent("companies.xml")
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: fileURL.deletingLastPathComponent())
    }

    /// companies.xml eins og FELAG skrifaði hana áður en aukareikningar komu til.
    private let eldriSkra = """
    <?xml version="1.0" encoding="UTF-8"?>
    <companies active="6F1C1B1E-3C55-4C2B-9C59-2E4F6C1A7B10">
        <company>
            <bankAccount>0133-26-005422</bankAccount>
            <city>Reykjavík</city>
            <email></email>
            <id>6F1C1B1E-3C55-4C2B-9C59-2E4F6C1A7B10</id>
            <kennitala>4503158850</kennitala>
            <name>NNV ehf.</name>
            <phone></phone>
            <postalCode>101</postalCode>
            <street></street>
            <tagline></tagline>
            <vskNumber></vskNumber>
            <website></website>
        </company>
    </companies>
    """

    func testEldriSkraLesistMedEngumAukareikningum() throws {
        try Data(eldriSkra.utf8).write(to: fileURL)
        let file = CompanyStore(fileURL: fileURL).load()
        let nnv = try XCTUnwrap(file.companies.first)
        XCTAssertEqual(nnv.name, "NNV ehf.")
        XCTAssertEqual(nnv.bankAccount, "0133-26-005422")
        XCTAssertEqual(nnv.otherBankAccounts, [])
        XCTAssertEqual(nnv.allBankAccounts.map(\.number), ["0133-26-005422"])
    }

    func testEinnReikningurSkrifastEinsOgAdur() throws {
        let store = CompanyStore(fileURL: fileURL)
        let c = Company(name: "NNV ehf.", bankAccount: "0133-26-005422")
        try store.save(CompanyFile(active: c.id.uuidString, companies: [c]))
        let xml = try String(contentsOf: fileURL, encoding: .utf8)
        XCTAssertFalse(xml.contains("otherBankAccount"))
    }

    func testEinnAukareikningurFerHringinn() throws {
        let store = CompanyStore(fileURL: fileURL)
        let vaxta = NamedBankAccount(number: "0133-15-123456", name: "Vaxtareikningur")
        let c = Company(name: "NNV ehf.", bankAccount: "0133-26-005422", otherBankAccounts: [vaxta])
        try store.save(CompanyFile(active: c.id.uuidString, companies: [c]))
        let lesid = try XCTUnwrap(store.load().companies.first)
        XCTAssertEqual(lesid, c)
        XCTAssertEqual(lesid.allBankAccounts.map(\.name), ["", "Vaxtareikningur"])
    }

    func testTveirAukareikningarFaraHringinnIRod() throws {
        let store = CompanyStore(fileURL: fileURL)
        let a = NamedBankAccount(number: "0133-15-123456", name: "Vaxtareikningur")
        let b = NamedBankAccount(number: "0133-05-654321", name: "Gjaldeyrisreikningur")
        let c = Company(name: "NNV ehf.", bankAccount: "0133-26-005422", otherBankAccounts: [a, b])
        let annad = Company(name: "KOA ehf.")
        try store.save(CompanyFile(active: c.id.uuidString, companies: [c, annad]))
        let lesid = store.load()
        XCTAssertEqual(lesid.companies, [c, annad])
    }

    func testAllBankAccountsSleppirOgildumOgAudum() {
        let c = Company(bankAccount: "",
                        otherBankAccounts: [NamedBankAccount(number: "123", name: "Rangt"),
                                            NamedBankAccount(number: "013315123456", name: "Vaxta")])
        XCTAssertEqual(c.allBankAccounts.map(\.name), ["Vaxta"])
        XCTAssertFalse(c.otherBankAccountsAreValid)
    }

    func testAdalreikningurTalinnEinuSinni() {
        let velta = NamedBankAccount(number: "0133-26-005422", name: "Veltureikningur")
        let vaxta = NamedBankAccount(number: "0133-26-001542", name: "Vaxtareikningur")
        let c = Company(bankAccount: "0133-26-005422", otherBankAccounts: [vaxta, velta])
        XCTAssertEqual(c.allBankAccounts.map(\.number), ["0133-26-005422", "0133-26-001542"])
        XCTAssertTrue(c.isDuplicate(velta))
        XCTAssertFalse(c.isDuplicate(vaxta))
    }
}
