//  ReikningayfirlitTests — FyrirtaekiKit
//  Gullpróf reikningayfirlitsins sem RUKK skrifar og BORK les. Gullskráin
//  (nafnhreinsuð) lýsir sömu reikningum og VSK-gullskráin, svo prófin sanna
//  líka að samningarnir tveir stemmi saman: útskattur reikninga tímabilsins
//  er nákvæmlega salan í VSK-yfirlitinu.
//
//  © 2026 NNV ehf.

import XCTest
@testable import FyrirtaekiKit

final class ReikningayfirlitTests: XCTestCase {

    private func gogn(_ nafn: String) throws -> Data {
        let slod = try XCTUnwrap(Bundle.module.url(forResource: nafn, withExtension: "json", subdirectory: "Gogn"))
        return try Data(contentsOf: slod)
    }

    private func gullskra() throws -> Data { try gogn("_bork-reikningar-4503158850") }

    private func json(_ gogn: Data) throws -> NSDictionary {
        try XCTUnwrap(try JSONSerialization.jsonObject(with: gogn) as? NSDictionary)
    }

    // MARK: Gullskráin

    func testGullskráLesist() throws {
        let y = try Reikningayfirlit.decode(try gullskra())
        XCTAssertEqual(y.tegund, Reikningayfirlit.tegundSnids)
        XCTAssertEqual(y.utgafa, 1)
        XCTAssertEqual(y.kennitala, "450315-8850")
        XCTAssertEqual(y.reikningar.count, 6)

        let r1043 = y.reikningar[2]
        XCTAssertEqual(r1043.numer, "1043")
        XCTAssertEqual(r1043.audkenni, "C7A1F3D2-1E5B-4A9C-8D7E-6F5A4B3C2D02")
        XCTAssertEqual(r1043.threp.map(\.threp), [24, 11])
        XCTAssertEqual(r1043.threp[0].netto, Decimal(string: "16129.03"), "aurar mega ekki tapast")
        XCTAssertEqual(r1043.samtala.samtals, 69_950)
        XCTAssertEqual(r1043.vidskiptavinur, .init(nafn: "Melás ehf.", kennitala: "5108112830"))

        let kredit = y.reikningar[3]
        XCTAssertTrue(kredit.kreditreikningur)
        XCTAssertEqual(kredit.kreditarNumer, "1040")
        XCTAssertEqual(kredit.kreditarAudkenni, y.reikningar[0].audkenni)
        XCTAssertEqual(kredit.samtala.samtals, -148_800, "kreditreikningur er með mínus")

        XCTAssertEqual(y.reikningar[1].stada, .greitt)
        XCTAssertNil(y.reikningar[4].vidskiptavinur.kennitala)
        XCTAssertEqual(y.reikningar[5].gjaldmidill, "EUR")
    }

    func testGullskráHringferðBætiFyrirBæti() throws {
        let gogn = try gullskra()
        let aftur = try Reikningayfirlit.decode(gogn).jsonEncoded()
        XCTAssertEqual(String(decoding: aftur, as: UTF8.self), String(decoding: gogn, as: UTF8.self))
    }

    func testGullskráHringferðMerkingarlegaJöfn() throws {
        let y = try Reikningayfirlit.decode(try gullskra())
        XCTAssertEqual(try Reikningayfirlit.decode(try y.jsonEncoded()), y)
    }

    /// Lyklarnir eru samningurinn: RUKK skrifar þá og BORK les þá.
    func testLyklarSamningsins() throws {
        let rot = try json(try gullskra())
        XCTAssertEqual(Set(rot.allKeys as? [String] ?? []),
                       ["tegund", "utgafa", "kennitala", "fyrirtaeki", "reikningar"])
        let reikningar = try XCTUnwrap(rot["reikningar"] as? [NSDictionary])
        XCTAssertEqual(Set(reikningar[0].allKeys as? [String] ?? []), [
            "audkenni", "numer", "kreditreikningur", "utgafudagur", "bokunardagur", "gjalddagi",
            "vidskiptavinur", "gjaldmidill", "stada", "threp", "samtala",
        ])
        XCTAssertEqual(Set(reikningar[3].allKeys as? [String] ?? []).subtracting(reikningar[0].allKeys as? [String] ?? []),
                       ["kreditarNumer", "kreditarAudkenni"])
        XCTAssertEqual(Set((reikningar[0]["threp"] as? [NSDictionary])?.first?.allKeys as? [String] ?? []),
                       ["threp", "netto", "vsk"])
        XCTAssertEqual(Set((reikningar[0]["samtala"] as? NSDictionary)?.allKeys as? [String] ?? []),
                       ["netto", "vsk", "samtals"])
        XCTAssertEqual(Set((reikningar[0]["vidskiptavinur"] as? NSDictionary)?.allKeys as? [String] ?? []),
                       ["nafn", "kennitala"])
        XCTAssertEqual(Set(Reikningayfirlit.Stada.allCases.map(\.rawValue)), ["sent", "greitt", "haettVid"])
    }

    /// Samtala hvers reiknings er summa þrepanna.
    func testSamtalaHversReikningsErSummaÞrepanna() throws {
        for r in try Reikningayfirlit.decode(try gullskra()).reikningar {
            XCTAssertEqual(Reikningayfirlit.Samtala(threp: r.threp), r.samtala, r.numer)
        }
    }

    /// Sömu reikningar og í VSK-gullskránni: ISK-reikningar maí–jún gefa
    /// nákvæmlega sölu VSK-yfirlitsins, röð fyrir röð.
    func testStemmirViðSöluVskGullskrárinnar() throws {
        let reikningar = try Reikningayfirlit.decode(try gullskra()).reikningar
        let vsk = try VskYfirlit.decode(try gogn("_vskil-4503158850-2026-24"))
        let iTimabili = reikningar.filter {
            $0.gjaldmidill == "ISK" && $0.bokunardagur >= vsk.dagsFra! && $0.bokunardagur <= vsk.dagsTil!
        }
        let radir = iTimabili.flatMap { r in
            r.threp.map { VskYfirlit.Rod(lysing: "", threp: $0.threp, netto: $0.netto, vsk: $0.vsk,
                                         audkenni: "\(r.audkenni)#\($0.threp)", dagsetning: r.bokunardagur) }
        }
        XCTAssertEqual(radir, vsk.sala.map { VskYfirlit.Rod(lysing: "", threp: $0.threp, netto: $0.netto, vsk: $0.vsk,
                                                            audkenni: $0.audkenni, dagsetning: $0.dagsetning) })
    }

    // MARK: Skráarheitið

    func testSkráarheiti() {
        XCTAssertEqual(Reikningayfirlit.skraarheiti(kennitala: "450315-8850"), "_bork-reikningar-4503158850.json")
        XCTAssertEqual(Reikningayfirlit.skraarheiti(kennitala: "4503158850"), "_bork-reikningar-4503158850.json")
        XCTAssertNil(Reikningayfirlit.skraarheiti(kennitala: ""))
        XCTAssertNil(Reikningayfirlit.skraarheiti(kennitala: "45031588"))
    }

    /// VSKIL les skiptimöppuna með `YfirlitSkra`; reikningayfirlitið má
    /// aldrei teljast VSK-yfirlit, hvaða kennitala sem er í nafninu.
    func testVskilTekurSkránaEkkiFyrirVskYfirlit() throws {
        let mappa = URL(fileURLWithPath: NSTemporaryDirectory())
        for kt in ["4503158850", "2026240000", "0101302129"] {
            let nafn = try XCTUnwrap(Reikningayfirlit.skraarheiti(kennitala: kt))
            XCTAssertNil(YfirlitSkra(nafn: nafn, mappa: mappa), nafn)
        }
    }

    func testRangtSniðKastar() {
        XCTAssertThrowsError(try Reikningayfirlit.decode(Data("ekki json".utf8)))
        XCTAssertThrowsError(try Reikningayfirlit.decode(Data(#"{"tegund":"RUKK-REIKNINGAR"}"#.utf8)))
        XCTAssertThrowsError(try Reikningayfirlit.decode(Data("""
        {"tegund":"RUKK-REIKNINGAR","utgafa":1,"kennitala":"4503158850","reikningar":[
         {"audkenni":"a","numer":"1","kreditreikningur":false,"utgafudagur":"2026-01-01",
          "bokunardagur":"2026-01-01","vidskiptavinur":{"nafn":"X"},"gjaldmidill":"ISK",
          "stada":"drog","threp":[],"samtala":{"netto":0,"vsk":0,"samtals":0}}]}
        """.utf8)), "óþekkt staða er ekki lesin sem önnur")
    }
}
