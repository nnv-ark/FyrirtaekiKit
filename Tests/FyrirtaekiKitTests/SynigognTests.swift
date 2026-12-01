//  SynigognTests — FELAG
//  Sýnigögnin sem fylgja kitinu (og eru hýst fyrir App Review) eru hluti af
//  afurðinni: þau mega ekki brotna þegar FyrirtaekiKit breytist. Þessi próf
//  passa að skráin sé lesanleg, að hún standist sömu sannreyningar og
//  forritið gerir og að hún sé í sama sniði og FELAG skrifar sjálft.
//
//  © 2026 NNV ehf.

import XCTest
@testable import FyrirtaekiKit

final class SynigognTests: XCTestCase {

    private var tempDir: URL!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("felag-synigogn-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: tempDir)
    }

    func testSynigognFylgjaByggingunni() throws {
        let file = try XCTUnwrap(Synigogn.lesa(), "synigogn.xml fylgdi ekki byggingunni")
        XCTAssertEqual(file.companies.count, 3, "sýnigögnin eiga að vera þrjú fyrirtæki")
        XCTAssertTrue(file.companies.contains { $0.id.uuidString == file.active },
                      "active á að vísa á eitt fyrirtækjanna")
    }

    /// Sömu prófanir og formið í FELAG sýnir notandanum: vartala kennitölu,
    /// 12 tölustafir í bankareikningi og merki sem er til.
    func testSynigogninStandastSannreyningarFormsins() throws {
        let file = try XCTUnwrap(Synigogn.lesa())
        for company in file.companies {
            XCTAssertFalse(company.name.isEmpty)
            XCTAssertTrue(company.kennitalaIsValid, "ógild kennitala: \(company.kennitala)")
            XCTAssertTrue(Kennitala(company.kennitala)?.isCompany == true,
                          "kennitalan á að vera fyrirtækjakennitala: \(company.kennitala)")
            XCTAssertTrue(company.bankAccountIsValid, "ógilt reikningsnúmer: \(company.bankAccount)")
            XCTAssertNotNil(company.logoData, "merki vantar á \(company.name)")
            XCTAssertFalse(company.city.isEmpty)
        }
    }

    /// Sýnigögn mega ekki innihalda raunveruleg netföng eða símanúmer.
    func testSynigogninEruGerfigogn() throws {
        let file = try XCTUnwrap(Synigogn.lesa())
        let synishorn = file.companies.filter { $0.email.hasSuffix("@example.is") }
        XCTAssertEqual(synishorn.count, file.companies.count,
                       "öll netföng sýnigagnanna eiga að enda á @example.is")
    }

    /// Sýnigögnin verða að vera í sama sniði og FELAG skrifar — skráin er
    /// lesin inn í sýnigagnageymsluna og síðan skrifuð áfram af forritinu.
    func testSynigogninHringekjaEinsOgForritidSkrifar() throws {
        let file = try XCTUnwrap(Synigogn.lesa())
        let slod = tempDir.appendingPathComponent("companies.xml")
        let store = CompanyStore(fileURL: slod)
        try store.save(file)
        XCTAssertEqual(store.load(), file)
    }
}
