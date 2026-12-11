//  GervigreindTests — FyrirtaekiKit
//  Gervigreindin sem FELAG geymir fyrir öll forritin: gildið, geymslan
//  (skrá + lykill) í bráðabirgðamöppu og minnislyklakippu, og biðillinn
//  með gervineti. Ekkert próf kallar á raunverulega þjónustu.
//
//  © 2026 NNV ehf.

import XCTest
import os
@testable import FyrirtaekiKit

/// Netið í prófunum: skráir beiðnina og skilar tilbúnu svari.
final class Gervinet: Netkall, @unchecked Sendable {
    private let lock = OSAllocatedUnfairLock<[URLRequest]>(initialState: [])
    let kodi: Int
    let svar: String

    init(kodi: Int = 200, svar: String) {
        self.kodi = kodi
        self.svar = svar
    }

    var beidnir: [URLRequest] { lock.withLock { $0 } }

    func senda(_ beidni: URLRequest) async throws -> (Data, URLResponse) {
        lock.withLock { $0.append(beidni) }
        let http = HTTPURLResponse(url: beidni.url!, statusCode: kodi, httpVersion: nil, headerFields: nil)!
        return (Data(svar.utf8), http)
    }
}

final class GervigreindTests: XCTestCase {

    private var mappa: URL!

    override func setUpWithError() throws {
        mappa = FileManager.default.temporaryDirectory
            .appendingPathComponent("gervigreind-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: mappa, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(at: mappa)
    }

    private func geymsla(_ lyklar: MinnisPostholfslyklar = MinnisPostholfslyklar()) -> Gervigreindargeymsla {
        Gervigreindargeymsla(slod: mappa.appendingPathComponent("gervigreind.json"), lyklar: lyklar)
    }

    private func meginmal(_ beidni: URLRequest) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: XCTUnwrap(beidni.httpBody)) as? [String: Any])
    }

    // MARK: Gildið

    func testSjalfgefidFyrirAnthropic() {
        let g = Gervigreind(thjonusta: .anthropic)
        XCTAssertEqual(g.slod, "https://api.anthropic.com/v1")
        XCTAssertEqual(g.likan, "claude-opus-5-5")
        XCTAssertTrue(g.stillt)
        XCTAssertTrue(g.tharfLykil)
        XCTAssertEqual(g.adgangur, "anthropic@api.anthropic.com")
    }

    func testAppleTharfHvorkiSlodNeLykil() throws {
        let g = Gervigreind(thjonusta: .apple)
        XCTAssertEqual(g.likan, "system")
        XCTAssertNil(g.grunnslod)
        XCTAssertTrue(g.stillt)
        XCTAssertTrue(g.erStadbundin)
        XCTAssertFalse(g.tharfLykil)
        // Bidillinn fæst án lykils og les aldrei lyklakippuna.
        let geymsla = geymsla()
        try geymsla.vista(g, lykill: "")
        XCTAssertNotNil(geymsla.bidill())
    }

    func testAppleLikonOgEngarNetbeidnir() async throws {
        let net = Gervinet(svar: "{}")
        let bidill = Gervigreindarbidill(gervigreind: Gervigreind(thjonusta: .apple), lykill: nil, net: net)
        let likon = try await bidill.likon()
        XCTAssertEqual(likon, ["system"])
        // Svarið kemur frá vélinni eða sem villa, aldrei af netinu.
        _ = try? await bidill.svara(kerfisbod: "Svaraðu með einu orði.", skilabod: [.notandi("Halló")], hamarkslengd: 16)
        XCTAssertTrue(net.beidnir.isEmpty)
    }

    func testStadbundidLikanTharfEnganLykil() {
        let ollama = Gervigreind(thjonusta: .openAISamhaeft, slod: "http://localhost:11434/v1/", likan: "llama3")
        XCTAssertTrue(ollama.erStadbundin)
        XCTAssertFalse(ollama.tharfLykil)
        XCTAssertEqual(ollama.grunnslod?.absoluteString, "http://localhost:11434/v1")
        XCTAssertFalse(Gervigreind(thjonusta: .openAISamhaeft, likan: "gpt").erStadbundin)
    }

    func testOgildSlodEdaAnLikansErEkkiStillt() {
        XCTAssertFalse(Gervigreind(thjonusta: .openAISamhaeft, slod: "ftp://x", likan: "a").stillt)
        XCTAssertFalse(Gervigreind(thjonusta: .openAISamhaeft, slod: "ekki slóð", likan: "a").stillt)
        XCTAssertFalse(Gervigreind(thjonusta: .openAISamhaeft, likan: "  ").stillt)
    }

    // MARK: Geymsla

    func testHringferdOgLykillILyklakippu() throws {
        let lyklar = MinnisPostholfslyklar()
        let geymsla = geymsla(lyklar)
        let g = Gervigreind(thjonusta: .anthropic)
        try geymsla.vista(g, lykill: " sk-ant-123 \n")
        XCTAssertEqual(geymsla.lesa(), g)
        XCTAssertEqual(geymsla.lykill(g), "sk-ant-123")
        let skra = try String(contentsOf: XCTUnwrap(geymsla.slod), encoding: .utf8)
        XCTAssertFalse(skra.contains("sk-ant"), "lykillinn má aldrei fara í skrána")
    }

    func testAuttLykilsvaediHelduLyklinum() throws {
        let geymsla = geymsla()
        var g = Gervigreind(thjonusta: .anthropic)
        try geymsla.vista(g, lykill: "sk-1")
        g.likan = "claude-sonnet-5-5"
        try geymsla.vista(g, lykill: "")
        XCTAssertEqual(geymsla.lykill(g), "sk-1")
        XCTAssertEqual(geymsla.lesa()?.likan, "claude-sonnet-5-5")
    }

    func testNySlodFlyturLykilinn() throws {
        let lyklar = MinnisPostholfslyklar()
        let geymsla = geymsla(lyklar)
        let fyrri = Gervigreind(thjonusta: .openAISamhaeft, likan: "gpt")
        try geymsla.vista(fyrri, lykill: "sk-o")
        let ny = Gervigreind(thjonusta: .openAISamhaeft, slod: "https://proxy.example.is/v1", likan: "gpt")
        try geymsla.vista(ny, lykill: "")
        XCTAssertEqual(geymsla.lykill(ny), "sk-o")
        XCTAssertNil(try lyklar.lesa(fyrri.adgangur))
    }

    func testSkiptAStadbundidOgTilBakaHelduLyklinum() throws {
        let lyklar = MinnisPostholfslyklar()
        let geymsla = geymsla(lyklar)
        let claude = Gervigreind(thjonusta: .anthropic)
        try geymsla.vista(claude, lykill: "sk-ant")
        let ollama = Gervigreind(thjonusta: .openAISamhaeft, slod: "http://localhost:11434/v1", likan: "gemma3:4b")
        try geymsla.vista(ollama, lykill: "")
        XCTAssertNil(try lyklar.lesa(ollama.adgangur), "staðbundið líkan fær ekki lykil Anthropic")
        XCTAssertEqual(try lyklar.lesa(claude.adgangur), "sk-ant", "lykillinn bíður á sínum stað")
        try geymsla.vista(claude, lykill: "")
        XCTAssertEqual(geymsla.lykill(claude), "sk-ant")
    }

    func testStadbundinnBidillSendirEnganLykil() async throws {
        let lyklar = MinnisPostholfslyklar()
        try lyklar.geyma("sk-leki", "openAISamhaeft@localhost")
        let geymsla = geymsla(lyklar)
        try geymsla.vista(Gervigreind(thjonusta: .openAISamhaeft, slod: "http://localhost:11434/v1", likan: "m"), lykill: "")
        let net = Gervinet(svar: #"{"choices":[{"message":{"content":"x"}}]}"#)
        let bidill = try XCTUnwrap(geymsla.bidill(net: net))
        _ = try await bidill.svara(kerfisbod: "", skilabod: [.notandi("x")])
        XCTAssertNil(net.beidnir.first?.value(forHTTPHeaderField: "Authorization"))
    }

    func testEydaFjarlaegirSkraOgLykil() throws {
        let lyklar = MinnisPostholfslyklar()
        let geymsla = geymsla(lyklar)
        let g = Gervigreind(thjonusta: .anthropic)
        try geymsla.vista(g, lykill: "sk")
        try geymsla.eyda()
        XCTAssertNil(geymsla.lesa())
        XCTAssertNil(try lyklar.lesa(g.adgangur))
    }

    func testBidillAdeinsFyrirVirkaOgStillta() throws {
        let geymsla = geymsla()
        XCTAssertNil(geymsla.bidill(), "ekkert skráð")
        try geymsla.vista(Gervigreind(thjonusta: .anthropic), lykill: "")
        XCTAssertNil(geymsla.bidill(), "Anthropic án lykils")
        try geymsla.vista(Gervigreind(thjonusta: .anthropic), lykill: "sk")
        XCTAssertNotNil(geymsla.bidill())
        try geymsla.vista(Gervigreind(thjonusta: .anthropic, virk: false), lykill: "")
        XCTAssertNil(geymsla.bidill(), "slökkt")
        try geymsla.vista(Gervigreind(thjonusta: .openAISamhaeft, slod: "http://localhost:1234/v1", likan: "m"), lykill: "")
        XCTAssertNotNil(geymsla.bidill(), "staðbundið líkan án lykils")
    }

    // MARK: Biðill — Anthropic

    func testAnthropicBeidniOgSvar() async throws {
        let net = Gervinet(svar: #"{"content":[{"type":"thinking","thinking":""},{"type":"text","text":"Halló"}],"stop_reason":"end_turn"}"#)
        let bidill = Gervigreindarbidill(gervigreind: Gervigreind(thjonusta: .anthropic), lykill: "sk-a", net: net)
        let svar = try await bidill.svara(kerfisbod: "kerfi", skilabod: [.notandi("hæ")])
        XCTAssertEqual(svar, "Halló")
        let beidni = try XCTUnwrap(net.beidnir.first)
        XCTAssertEqual(beidni.url?.absoluteString, "https://api.anthropic.com/v1/messages")
        XCTAssertEqual(beidni.value(forHTTPHeaderField: "x-api-key"), "sk-a")
        XCTAssertEqual(beidni.value(forHTTPHeaderField: "anthropic-version"), "2026-10-21")
        let m = try meginmal(beidni)
        XCTAssertEqual(m["model"] as? String, "claude-opus-5-5")
        XCTAssertEqual(m["system"] as? String, "kerfi")
        XCTAssertEqual((m["messages"] as? [[String: String]])?.first?["role"], "user")
    }

    func testAnthropicHofnunVerdurVilla() async {
        let net = Gervinet(svar: #"{"content":[],"stop_reason":"refusal"}"#)
        let bidill = Gervigreindarbidill(gervigreind: Gervigreind(thjonusta: .anthropic), lykill: "sk", net: net)
        do {
            _ = try await bidill.svara(kerfisbod: "", skilabod: [.notandi("x")])
            XCTFail("átti að hafna")
        } catch {
            XCTAssertEqual(error, .hafnad)
        }
    }

    func testRangurLykillVerdurThjonustuvilla() async {
        let net = Gervinet(kodi: 401, svar: #"{"type":"error","error":{"type":"authentication_error","message":"invalid x-api-key"}}"#)
        let bidill = Gervigreindarbidill(gervigreind: Gervigreind(thjonusta: .anthropic), lykill: "rangur", net: net)
        do {
            try await bidill.profa()
            XCTFail("átti að mistakast")
        } catch {
            XCTAssertEqual(error, .thjonusta(401, "invalid x-api-key"))
            XCTAssertEqual(error.lysing, "Lykillinn var ekki samþykktur.")
        }
    }

    func testLikonUrModels() async throws {
        let net = Gervinet(svar: #"{"data":[{"id":"claude-sonnet-5-5"},{"id":"claude-haiku-5-5"}]}"#)
        let bidill = Gervigreindarbidill(gervigreind: Gervigreind(thjonusta: .anthropic), lykill: "sk", net: net)
        let likon = try await bidill.likon()
        XCTAssertEqual(likon, ["claude-haiku-5-5", "claude-sonnet-5-5"])
        XCTAssertEqual(net.beidnir.first?.httpMethod, "GET")
        XCTAssertEqual(net.beidnir.first?.url?.absoluteString, "https://api.anthropic.com/v1/models")
    }

    // MARK: Biðill — OpenAI-samhæft

    func testOpenAIBeidniOgSvarAnLykils() async throws {
        let net = Gervinet(svar: #"{"choices":[{"message":{"role":"assistant","content":"Já"}}]}"#)
        let g = Gervigreind(thjonusta: .openAISamhaeft, slod: "http://localhost:11434/v1", likan: "llama3")
        let bidill = Gervigreindarbidill(gervigreind: g, lykill: nil, net: net)
        let svar = try await bidill.svara(kerfisbod: "kerfi", skilabod: [.notandi("hæ")])
        XCTAssertEqual(svar, "Já")
        let beidni = try XCTUnwrap(net.beidnir.first)
        XCTAssertEqual(beidni.url?.absoluteString, "http://localhost:11434/v1/chat/completions")
        XCTAssertNil(beidni.value(forHTTPHeaderField: "Authorization"))
        let skilabod = try XCTUnwrap(meginmal(beidni)["messages"] as? [[String: String]])
        XCTAssertEqual(skilabod.map { $0["role"] }, ["system", "user"])
    }

    func testOpenAIMedLykliSendirBearer() async throws {
        let net = Gervinet(svar: #"{"choices":[{"message":{"content":"x"}}]}"#)
        let bidill = Gervigreindarbidill(gervigreind: Gervigreind(thjonusta: .openAISamhaeft, likan: "gpt"), lykill: "sk-o", net: net)
        _ = try await bidill.svara(kerfisbod: "", skilabod: [.notandi("x")])
        XCTAssertEqual(net.beidnir.first?.value(forHTTPHeaderField: "Authorization"), "Bearer sk-o")
    }

    // MARK: JSON-svar

    func testJSONUrTextaMedUmbudum() async throws {
        struct T: Decodable, Equatable { let lykill: String }
        let texti = "Hér er svarið:\n```json\n{\"lykill\": \"6000\"}\n```"
        let net = Gervinet(svar: try String(data: JSONSerialization.data(withJSONObject: ["choices": [["message": ["content": texti]]]]), encoding: .utf8)!)
        let bidill = Gervigreindarbidill(gervigreind: Gervigreind(thjonusta: .openAISamhaeft, likan: "m"), lykill: "k", net: net)
        let t = try await bidill.svaraJSON(T.self, kerfisbod: "", skilabod: [.notandi("x")])
        XCTAssertEqual(t, T(lykill: "6000"))
    }

    func testOgiltJSONVerdurVilla() {
        struct T: Decodable { let lykill: String }
        XCTAssertThrowsError(try Gervigreindarbidill.afkoda(T.self, ur: "ekkert json hér"))
        XCTAssertThrowsError(try Gervigreindarbidill.afkoda(T.self, ur: #"{"annad": 1}"#))
    }

    func testRadgjafinnErSerSkraOgSerHlutiLyklakippunnar() {
        XCTAssertEqual(Sameign.radgjafaURL?.lastPathComponent, "gervigreind-radgjafi.json")
        XCTAssertNotEqual(Sameign.radgjafaURL, Sameign.gervigreindURL)
        XCTAssertNotEqual(Gervigreind.lyklakipputhjonustaRadgjafa, Gervigreind.lyklakipputhjonusta)
        XCTAssertEqual(Gervigreindargeymsla.radgjafi.slod, Sameign.radgjafaURL)
    }
}
