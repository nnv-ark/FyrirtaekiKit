//  PostholfTests — FyrirtaekiKit
//  Pósthólfið sem FELAG geymir fyrir öll forritin: gildið sjálft, þjónninn
//  sem giskað er á eftir léni, og geymslan (skrá + lykilorð) í bráðabirgðamöppu
//  og minnislyklakippu — prófin snerta hvorki sameignina né Keychain.
//
//  © 2026 NNV ehf.

import XCTest
@testable import FyrirtaekiKit

final class PostholfTests: XCTestCase {

    private var mappa: URL!

    override func setUpWithError() throws {
        mappa = FileManager.default.temporaryDirectory
            .appendingPathComponent("postholf-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: mappa, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: mappa)
    }

    private func geymsla(_ lyklar: MinnisPostholfslyklar = MinnisPostholfslyklar()) -> Postholfsgeymsla {
        Postholfsgeymsla(slod: mappa.appendingPathComponent("postholf.json"), lyklar: lyklar)
    }

    // MARK: Gildið

    func testAdgangurErNotandiOgThjonnAnBila() {
        let holf = Postholf(thjonn: " imap.gmail.com ", notandi: " oli@gmail.com ")
        XCTAssertEqual(holf.adgangur, "oli@gmail.com@imap.gmail.com")
        XCTAssertTrue(holf.stillt)
        XCTAssertFalse(Postholf(thjonn: "", notandi: "oli@gmail.com").stillt)
        XCTAssertFalse(Postholf(thjonn: "imap.gmail.com", notandi: "  ").stillt)
    }

    func testSjalfgefinGattOgMappa() {
        let holf = Postholf(thjonn: "imap.example.is", notandi: "a@example.is")
        XCTAssertEqual(holf.gatt, 993)
        XCTAssertEqual(holf.mappa, "INBOX")
    }

    func testLykilordAnBila() {
        XCTAssertEqual(Postholf.hreinsaLykilord("abcd efgh\nijkl mnop "), "abcdefghijklmnop")
    }

    // MARK: Þjónn eftir léni

    func testThekktLenFaRettanThjon() {
        XCTAssertEqual(Postholf.thjonnFyrir(netfang: "oli@gmail.com"), "imap.gmail.com")
        XCTAssertEqual(Postholf.thjonnFyrir(netfang: "Oli@GoogleMail.com"), "imap.gmail.com")
        XCTAssertEqual(Postholf.thjonnFyrir(netfang: "a@icloud.com"), "imap.mail.me.com")
        XCTAssertEqual(Postholf.thjonnFyrir(netfang: "a@me.com"), "imap.mail.me.com")
        XCTAssertEqual(Postholf.thjonnFyrir(netfang: "a@outlook.com"), "outlook.office365.com")
        XCTAssertEqual(Postholf.thjonnFyrir(netfang: "a@hotmail.com"), "outlook.office365.com")
        XCTAssertEqual(Postholf.thjonnFyrir(netfang: "a@yahoo.com"), "imap.mail.yahoo.com")
        XCTAssertEqual(Postholf.thjonnFyrir(netfang: "a@simnet.is"), "imap.simnet.is")
    }

    func testOthekktLenOgOgiltNetfangGefaEkkert() {
        XCTAssertNil(Postholf.thjonnFyrir(netfang: "kvittanir@fyrirtaeki.is"),
                     "eigið lén: ekki giskað, MX getur bent hvert sem er")
        XCTAssertNil(Postholf.thjonnFyrir(netfang: "ekkinetfang"))
        XCTAssertNil(Postholf.thjonnFyrir(netfang: "a@"))
    }

    // MARK: Geymslan

    func testTomGeymslaGefurEkkert() {
        XCTAssertNil(geymsla().lesa())
    }

    func testVistarOgLesHolfOgLykilord() throws {
        let g = geymsla()
        let holf = Postholf(thjonn: "imap.gmail.com", gatt: 993, notandi: "oli@gmail.com", mappa: "Kvittanir")
        try g.vista(holf, lykilord: "abcd efgh ijkl mnop")
        XCTAssertEqual(g.lesa(), holf)
        XCTAssertEqual(g.lykilord(holf), "abcdefghijklmnop")
    }

    func testSkrainGeymirAldreiLykilordid() throws {
        let g = geymsla()
        try g.vista(Postholf(thjonn: "imap.gmail.com", notandi: "oli@gmail.com"), lykilord: "leyndo")
        let texti = try String(contentsOf: mappa.appendingPathComponent("postholf.json"), encoding: .utf8)
        XCTAssertFalse(texti.contains("leyndo"))
    }

    func testAutLykilordHelurThviVistada() throws {
        let g = geymsla()
        let holf = Postholf(thjonn: "imap.gmail.com", notandi: "oli@gmail.com")
        try g.vista(holf, lykilord: "fyrsta")
        try g.vista(holf, lykilord: "")
        XCTAssertEqual(g.lykilord(holf), "fyrsta")
    }

    func testNyrAdgangurTekurLykilordidMed() throws {
        let lyklar = MinnisPostholfslyklar()
        let g = geymsla(lyklar)
        let gamalt = Postholf(thjonn: "imap.gmail.com", notandi: "oli@gmail.com")
        try g.vista(gamalt, lykilord: "fyrsta")
        let nytt = Postholf(thjonn: "imap.gmail.com", notandi: "kvittanir@gmail.com")
        try g.vista(nytt, lykilord: "")
        XCTAssertEqual(g.lykilord(nytt), "fyrsta", "autt lykilorð heldur því vistaða þótt notandinn breytist")
        XCTAssertNil(try lyklar.lesa(gamalt.adgangur), "gamli aðgangurinn situr ekki eftir")
    }

    func testEydaFjarlaegirSkraOgLykilord() throws {
        let lyklar = MinnisPostholfslyklar()
        let g = geymsla(lyklar)
        let holf = Postholf(thjonn: "imap.gmail.com", notandi: "oli@gmail.com")
        try g.vista(holf, lykilord: "fyrsta")
        try g.eyda()
        XCTAssertNil(g.lesa())
        XCTAssertNil(try lyklar.lesa(holf.adgangur))
    }

    func testOnyttSkraGefurEkkert() throws {
        try Data("ekki json".utf8).write(to: mappa.appendingPathComponent("postholf.json"))
        XCTAssertNil(geymsla().lesa())
    }
}
