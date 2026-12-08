//  AskriftTests — FELAG
//  Próf fyrir áskriftarsamninginn: hvenær áskrift gildir, hvaða forrit hún
//  opnar, og að eitt forrit geti ekki skrifað yfir færslur annars.
//
//  Prófin snerta ekki raunverulega sameignina — þau prófa eingöngu gerðirnar
//  og rökfræðina, svo ekkert er skrifað í ílát notandans.
//
//  © 2026 NNV ehf.

import XCTest
@testable import FyrirtaekiKit

final class AskriftTests: XCTestCase {

    private let nú = Date(timeIntervalSince1970: 1_800_000_000)

    private func stada(_ productId: String, expires: Date? = nil,
                       revocation: Date? = nil) -> AskriftStada {
        AskriftStada(productId: productId, expires: expires, revocation: revocation,
                     jws: "undirrituð-færsla", uppfaert: nú)
    }

    // MARK: Gildistími

    func testAskriftGildirMeðanHúnErEkkiÚtrunnin() {
        XCTAssertTrue(stada("is.nnv.felag.suite.monthly").erVirk(nu: nú),
                      "áskrift án lokadags gildir")
        XCTAssertTrue(stada("is.nnv.felag.suite.monthly",
                            expires: nú.addingTimeInterval(86_400)).erVirk(nu: nú))
        XCTAssertFalse(stada("is.nnv.felag.suite.monthly",
                             expires: nú.addingTimeInterval(-1)).erVirk(nu: nú),
                       "útrunnin áskrift gildir ekki")
    }

    func testAfturkallaðKaupGildirEkki() {
        let endurgreitt = stada("is.nnv.felag.suite.yearly",
                                expires: nú.addingTimeInterval(86_400),
                                revocation: nú.addingTimeInterval(-3600))
        XCTAssertFalse(endurgreitt.erVirk(nu: nú),
                       "endurgreidd áskrift má ekki opna neitt")
        XCTAssertFalse(endurgreitt.veitirAdgang(fyrir: .rukk, nu: nú))
    }

    // MARK: Hvað opnast

    func testPakkinnOpnarÖllForritinÁPallinum() throws {
        let pakki = stada("is.nnv.felag.suite.monthly", expires: nú.addingTimeInterval(86_400))
        for forrit in FelagForrit.aThessumPalli {
            XCTAssertTrue(pakki.veitirAdgang(fyrir: forrit, nu: nú),
                          "pakkinn á að opna \(forrit.heiti)")
        }
        XCTAssertFalse(AskriftVara.pakkiManadarleg.adgangur.contains(.billtobook),
                       "Bill To Book er iOS-forrit og er ekki í pakkanum")
    }

    func testPakkinnOpnarBORKEnEngEinstökÁskrift() {
        XCTAssertEqual(FelagForrit.bork.pallur, .mac)
        XCTAssertEqual(FelagForrit.bork.heiti, "BORK")
        #if os(macOS)
        XCTAssertTrue(AskriftVara.pakkiArleg.adgangur.contains(.bork))
        #endif
        for vara in AskriftVara.allCases where vara != .pakkiManadarleg && vara != .pakkiArleg {
            XCTAssertFalse(vara.adgangur.contains(.bork), "\(vara) á ekki að opna BORK")
        }
    }

    func testEinstökÁskriftOpnarAðeinsSittForrit() {
        let vskil = stada("is.nnv.vskil.yearly", expires: nú.addingTimeInterval(86_400))
        XCTAssertTrue(vskil.veitirAdgang(fyrir: .vskil, nu: nú))
        XCTAssertFalse(vskil.veitirAdgang(fyrir: .rukk, nu: nú),
                       "VSKiL-áskrift opnar ekki RUKK")
        let rukk = stada("is.calmail.kula.yearly", expires: nú.addingTimeInterval(86_400))
        XCTAssertTrue(rukk.veitirAdgang(fyrir: .rukk, nu: nú))
        XCTAssertFalse(rukk.veitirAdgang(fyrir: .blizz, nu: nú))
    }

    /// Þegar pakkinn verður seldur inni í hverju forriti fyrir sig fáum við
    /// auðkenni sem við þekkjum ekki enn — þau eiga samt að opna pakkann.
    func testÓkunnugtPakkAuðkenniOpnarPakkannEnEkkertAnnað() {
        let framtíðar = AskriftVara.adgangur(fyrirProductId: "is.calmail.kula.suite.yearly")
        XCTAssertEqual(framtíðar, Set(FelagForrit.aThessumPalli))
        XCTAssertTrue(AskriftVara.adgangur(fyrirProductId: "is.nnv.eitthvad.other.yearly").isEmpty,
                      "ókunnugt auðkenni án .suite. opnar ekki neitt")
    }

    // MARK: Skráin og skiptin

    func testSkráSvararFyrirForrit() {
        let skra = AskriftSkra(faerslur: [
            stada("is.nnv.felag.suite.monthly", expires: nú.addingTimeInterval(86_400)),
            stada("is.calmail.kula.yearly", expires: nú.addingTimeInterval(-10)),
        ])
        XCTAssertTrue(skra.veitirAdgang(fyrir: .vskil, nu: nú), "pakkinn opnar VSKiL")
        XCTAssertTrue(skra.veitirAdgang(fyrir: .rukk, nu: nú))
        XCTAssertEqual(skra.virkar(nu: nú).count, 1, "útrunna færslan er ekki virk")
    }

    /// Aðalreglan: forrit skiptir aðeins um sínar eigin færslur.
    func testSkiptaUtSnertirEkkiFærslurAnnarraForrita() {
        let upphaf = AskriftSkra(faerslur: [
            stada("is.calmail.kula.yearly", expires: nú.addingTimeInterval(86_400)),
            stada("is.nnv.felag.suite.monthly", expires: nú.addingTimeInterval(-5)),
        ])
        let eftir = upphaf.skiptaUt(
            [stada("is.nnv.felag.suite.yearly", expires: nú.addingTimeInterval(86_400))],
            fyrir: [AskriftVara.pakkiManadarleg.rawValue, AskriftVara.pakkiArleg.rawValue])

        XCTAssertEqual(eftir.faerslur.count, 2)
        XCTAssertTrue(eftir.faerslur.contains { $0.productId == "is.calmail.kula.yearly" },
                      "RUKK-færslan á að standa óhreyfð")
        XCTAssertTrue(eftir.faerslur.contains { $0.productId == "is.nnv.felag.suite.yearly" })
        XCTAssertFalse(eftir.faerslur.contains { $0.productId == "is.nnv.felag.suite.monthly" },
                       "gamla FELAG-færslan á að hverfa")
    }

    /// Útrunnar og afturkallaðar færslur mega ekki skilja eftir sig réttindi.
    func testSkiptaUtMedTómriListiHreinsarRéttindi() {
        let upphaf = AskriftSkra(faerslur: [
            stada("is.nnv.felag.suite.monthly", expires: nú.addingTimeInterval(86_400)),
        ])
        let eftir = upphaf.skiptaUt([], fyrir: [AskriftVara.pakkiManadarleg.rawValue])
        XCTAssertFalse(eftir.veitirAdgang(fyrir: .rukk, nu: nú))
    }

    // MARK: Sniðið

    func testSkráinHringekjuÞolirDagsetningar() throws {
        let skra = AskriftSkra(faerslur: [
            stada("is.nnv.felag.suite.yearly", expires: nú.addingTimeInterval(86_400)),
            AskriftStada(productId: "is.nnv.blizz.yearly", expires: nil,
                         jws: "x.y.z", uppfaert: nú),
        ])
        XCTAssertEqual(try AskriftSkra.decode(try skra.jsonEncoded()), skra)
    }

    func testÓlæsilegSkráSkilarEngumRéttindum() {
        XCTAssertNil(try? AskriftSkra.decode(Data("ekki json".utf8)))
    }
}
