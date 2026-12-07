//  VskYfirlitTests — FyrirtaekiKit
//  Gullpróf VSK-yfirlitsins: skrá á nákvæmlega því sniði sem RUKK skrifar
//  (`VskSummaryExporter`, útgáfa 2, nafnhreinsuð) verður að lesast og
//  skrifast aftur bæti fyrir bæti. Breytist nafn á svæði hér brotnar VSKIL.
//
//  © 2026 NNV ehf.

import XCTest
@testable import FyrirtaekiKit

final class VskYfirlitTests: XCTestCase {

    private func gullskra() throws -> Data {
        let slod = try XCTUnwrap(Bundle.module.url(forResource: "_vskil-4503158850-2026-24",
                                                   withExtension: "json",
                                                   subdirectory: "Gogn"))
        return try Data(contentsOf: slod)
    }

    private func json(_ gogn: Data) throws -> NSDictionary {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: gogn) as? NSDictionary)
    }

    // MARK: Gullskráin

    func testGullskráLesist() throws {
        let y = try VskYfirlit.decode(try gullskra())
        XCTAssertEqual(y.tegund, VskYfirlit.tegundSnids)
        XCTAssertEqual(y.utgafa, 2)
        XCTAssertEqual(y.kennitala, "450315-8850")
        XCTAssertEqual(y.ar, 2026)
        XCTAssertEqual(y.timabil, 24)
        XCTAssertEqual(y.timabilHeiti, "maí–jún")
        XCTAssertEqual(y.sala.count, 5)
        XCTAssertEqual(y.innkaup.count, 5)
        XCTAssertEqual(y.sala[1].netto, Decimal(string: "16129.03"), "aurar mega ekki tapast")
        XCTAssertEqual(y.sala[3].vsk, -28800, "kreditreikningur er með mínus")
        XCTAssertEqual(y.innkaup[0].audkenni, "5B0E2C1A-7D44-4F1E-9C3B-2A6D8E0F1A01#24")
        XCTAssertEqual(y.innkaup[0].dagsetning, "2026-05-07")
        XCTAssertEqual(y.samtala.velta24, Decimal(string: "746129.03"))
    }

    func testGullskráHringferðBætiFyrirBæti() throws {
        let gogn = try gullskra()
        let aftur = try VskYfirlit.decode(gogn).jsonEncoded()
        XCTAssertEqual(String(decoding: aftur, as: UTF8.self),
                       String(decoding: gogn, as: UTF8.self))
    }

    func testGullskráHringferðMerkingarlegaJöfn() throws {
        let gogn = try gullskra()
        let y = try VskYfirlit.decode(gogn)
        XCTAssertEqual(try VskYfirlit.decode(try y.jsonEncoded()), y)
        XCTAssertEqual(try json(try y.jsonEncoded()), try json(gogn))
    }

    /// Lyklarnir eru samningurinn — sömu nöfn og RUKK skrifar og VSKIL les.
    func testLyklarStemmaViðSniðRUKK() throws {
        let rot = try json(try VskYfirlit.decode(try gullskra()).jsonEncoded())
        XCTAssertEqual(Set(rot.allKeys as? [String] ?? []), [
            "tegund", "utgafa", "kennitala", "fyrirtaeki", "vskNumer", "ar", "timabil",
            "timabilHeiti", "dagsFra", "dagsTil", "sala", "innkaup", "samtala",
        ])
        let rod = try XCTUnwrap((rot["sala"] as? [NSDictionary])?.first)
        XCTAssertEqual(Set(rod.allKeys as? [String] ?? []),
                       ["lysing", "threp", "netto", "vsk", "audkenni", "dagsetning"])
        let samtala = try XCTUnwrap(rot["samtala"] as? NSDictionary)
        XCTAssertEqual(Set(samtala.allKeys as? [String] ?? []), [
            "velta24", "velta11", "undanthegin",
            "utskattur24", "utskattur11", "innskattur24", "innskattur11",
        ])
    }

    /// Gullskráin er raunsæ: samtalan er sú sem VSKIL reiknar af röðunum.
    func testSamtalaGullskrárStemmirViðRaðirnar() throws {
        let y = try VskYfirlit.decode(try gullskra())
        func summa(_ rodir: [VskYfirlit.Rod], threp: Int, _ svaedi: KeyPath<VskYfirlit.Rod, Decimal>) -> Decimal {
            rodir.filter { $0.threp == threp }.reduce(0) { $0 + $1[keyPath: svaedi] }
        }
        XCTAssertEqual(summa(y.sala, threp: 24, \.netto), y.samtala.velta24)
        XCTAssertEqual(summa(y.sala, threp: 11, \.netto), y.samtala.velta11)
        XCTAssertEqual(summa(y.sala, threp: 0, \.netto), y.samtala.undanthegin)
        XCTAssertEqual(summa(y.sala, threp: 24, \.vsk), y.samtala.utskattur24)
        XCTAssertEqual(summa(y.sala, threp: 11, \.vsk), y.samtala.utskattur11)
        XCTAssertEqual(summa(y.innkaup, threp: 24, \.vsk), y.samtala.innskattur24)
        XCTAssertEqual(summa(y.innkaup, threp: 11, \.vsk), y.samtala.innskattur11)
    }

    // MARK: Útgáfa 1

    /// Eldri skrár (útgáfa 1) bera hvorki auðkenni né dagsetningu á röðum og
    /// geta vantað hausinn — þær lesast samt og skrifast án lyklanna.
    func testÚtgáfaEittLesistOgSkrifastÁnNýjuLyklanna() throws {
        let gogn = Data("""
        {"tegund":"VSKIL-YFIRLIT","utgafa":1,"ar":2026,"timabil":40,
         "sala":[{"lysing":"Reikningur 7","threp":24,"netto":1000,"vsk":240}],
         "innkaup":[],
         "samtala":{"velta24":1000,"velta11":0,"undanthegin":0,"utskattur24":240,
                    "utskattur11":0,"innskattur24":0,"innskattur11":0}}
        """.utf8)
        let y = try VskYfirlit.decode(gogn)
        XCTAssertNil(y.sala[0].audkenni)
        XCTAssertNil(y.kennitala)
        let rod = try XCTUnwrap((try json(try y.jsonEncoded())["sala"] as? [NSDictionary])?.first)
        XCTAssertNil(rod["audkenni"])
        XCTAssertNil(rod["dagsetning"])
    }

    func testRangtSniðKastar() {
        XCTAssertThrowsError(try VskYfirlit.decode(Data("ekki json".utf8)))
        XCTAssertThrowsError(try VskYfirlit.decode(Data(#"{"tegund":"VSKIL-YFIRLIT"}"#.utf8)))
    }
}
