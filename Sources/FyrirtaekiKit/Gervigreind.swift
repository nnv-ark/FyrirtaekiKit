//  Gervigreind.swift — FyrirtaekiKit
//  Gervigreindin sem forritin kalla á. Hún er tengd einu sinni, í FELAG
//  (ADR 0001 í FELAG): þjónusta, slóð og líkan í `FELAG/gervigreind.json`
//  í sameigninni, lykillinn eingöngu í login-lyklakippunni undir
//  `is.nnv.felag.gervigreind`. Lykillinn fer aldrei í skrá eða logg.
//
//  © 2026 NNV ehf.

import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Tenging við gervigreindarþjónustu. Lykillinn er ekki hluti af gildinu.
public struct Gervigreind: Codable, Equatable, Sendable {

    /// Hver svarar.
    public enum Thjonusta: String, Codable, CaseIterable, Identifiable, Sendable {
        /// Claude, um Messages API Anthropic.
        case anthropic
        /// OpenAI, Ollama, LM Studio og aðrar slóðir sem tala `chat/completions`.
        case openAISamhaeft
        /// Líkan Apple Intelligence á vélinni (FoundationModels, macOS 26+).
        /// Engin slóð, enginn lykill, og gögnin fara ekki af vélinni.
        case apple

        public var id: String { rawValue }

        public var heiti: String {
            switch self {
            case .anthropic:      return "Anthropic (Claude)"
            case .openAISamhaeft: return "OpenAI-samhæft"
            case .apple:          return "Apple Intelligence (á vélinni)"
            }
        }

        /// Grunnslóðin sem blaðið stingur upp á.
        public var sjalfgefinSlod: String {
            switch self {
            case .anthropic:      return "https://api.anthropic.com/v1"
            case .openAISamhaeft: return "https://api.openai.com/v1"
            case .apple:          return ""
            }
        }

        /// Líkanið sem blaðið stingur upp á áður en listinn er sóttur.
        public var sjalfgefidLikan: String {
            switch self {
            case .anthropic:      return "claude-opus-5-5"
            case .openAISamhaeft: return ""
            case .apple:          return Gervigreind.appleLikan
            }
        }
    }

    public var thjonusta: Thjonusta
    /// Grunnslóð með útgáfu, t.d. `https://api.anthropic.com/v1` eða
    /// `http://localhost:11434/v1` (Ollama).
    public var slod: String
    public var likan: String
    /// Slökkt gervigreind er ekki notuð, þótt hún sé stillt.
    public var virk: Bool

    public init(thjonusta: Thjonusta, slod: String? = nil, likan: String? = nil, virk: Bool = true) {
        self.thjonusta = thjonusta
        self.slod = slod ?? thjonusta.sjalfgefinSlod
        self.likan = likan ?? thjonusta.sjalfgefidLikan
        self.virk = virk
    }

    /// Slóðin sem köllin fara á, án skástriks í lokin; nil ef hún er ógild.
    public var grunnslod: URL? {
        var texti = slod.trimmingCharacters(in: .whitespaces)
        while texti.hasSuffix("/") { texti.removeLast() }
        guard let url = URL(string: texti), let skema = url.scheme?.lowercased(),
              skema == "https" || skema == "http", url.host != nil else { return nil }
        return url
    }

    /// Líkan á þessari vél (Ollama, LM Studio): þarf engan lykil og gögnin
    /// fara ekki af vélinni.
    public var erStadbundin: Bool {
        if thjonusta == .apple { return true }
        guard let host = grunnslod?.host?.lowercased() else { return false }
        return host == "localhost" || host == "127.0.0.1" || host == "::1" || host.hasSuffix(".local")
    }

    /// Anthropic og fjarlægar OpenAI-samhæfðar slóðir þurfa lykil.
    public var tharfLykil: Bool { !erStadbundin }

    /// Nóg skráð til að kalla (lykillinn er sér).
    public var stillt: Bool {
        if thjonusta == .apple { return true }
        return grunnslod != nil && !likan.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// Aðgangurinn í lyklakippunni: þjónusta@vél.
    public var adgangur: String {
        "\(thjonusta.rawValue)@\(grunnslod?.host ?? slod)"
    }

    /// Eina líkanið sem Apple býður: kerfislíkanið á vélinni.
    public static let appleLikan = "system"

    public static let lyklakipputhjonusta = "is.nnv.felag.gervigreind"
    /// Lyklakippuþjónusta ráðgjafans (sjá `Gervigreindargeymsla.radgjafi`).
    public static let lyklakipputhjonustaRadgjafa = "is.nnv.felag.gervigreind.radgjafi"
}

// MARK: - Geymsla

/// Villa við að geyma gervigreindina.
public enum Gervigreindargeymsluvilla: Error, Equatable, Sendable {
    case keychain(Int32)
    case skra
    case enginSameign
}

/// Gervigreindin í sameigninni: skráin og lykillinn saman.
public struct Gervigreindargeymsla: Sendable {

    public let slod: URL?
    public let lyklar: Postholfslyklar

    public init(slod: URL?, lyklar: Postholfslyklar) {
        self.slod = slod
        self.lyklar = lyklar
    }

    /// Geymslan eins og forritin nota hana.
    public static var sameign: Gervigreindargeymsla {
        Gervigreindargeymsla(
            slod: Sameign.gervigreindURL,
            lyklar: FelagLyklakippa(thjonustuheiti: Gervigreind.lyklakipputhjonusta))
    }

    /// Ráðgjafinn: önnur, yfirleitt öflugri gervigreind (t.d. Claude) sem forritin
    /// spyrja þegar notandinn biður um það, oft á eftir litlu líkani á vélinni.
    /// Lykill hans er í eigin hluta lyklakippunnar, svo að eyða honum snertir
    /// aldrei lykil aðalgervigreindarinnar, þótt sama þjónusta sé notuð.
    public static var radgjafi: Gervigreindargeymsla {
        Gervigreindargeymsla(
            slod: Sameign.radgjafaURL,
            lyklar: FelagLyklakippa(thjonustuheiti: Gervigreind.lyklakipputhjonustaRadgjafa))
    }

    /// Gervigreindin, eða nil ef engin er skráð.
    public func lesa() -> Gervigreind? {
        guard let slod, let gogn = try? Data(contentsOf: slod) else { return nil }
        return try? JSONDecoder().decode(Gervigreind.self, from: gogn)
    }

    /// Lykillinn, eða nil ef hann vantar.
    public func lykill(_ gervigreind: Gervigreind) -> String? {
        (try? lyklar.lesa(gervigreind.adgangur)) ?? nil
    }

    /// Vistar gervigreindina. Autt lykilsvæði heldur vistaða lyklinum. Ef
    /// slóð sömu þjónustu breyttist flyst lykillinn á nýja aðganginn. Lykill
    /// annarrar þjónustu flyst aldrei: hann bíður á sínum aðgangi ef skipt er
    /// til baka, og staðbundið líkan fær engan lykil.
    public func vista(_ gervigreind: Gervigreind, lykill: String) throws(Gervigreindargeymsluvilla) {
        guard let slod else { throw .enginSameign }
        let fyrri = lesa()
        let hreinn = lykill.trimmingCharacters(in: .whitespacesAndNewlines)
        let flytja = fyrri.map { $0.thjonusta == gervigreind.thjonusta && $0.tharfLykil
                                  && $0.adgangur != gervigreind.adgangur } ?? false
        do {
            if gervigreind.tharfLykil {
                let geymdur = !hreinn.isEmpty ? hreinn
                    : self.lykill(gervigreind) ?? (flytja ? fyrri.flatMap(self.lykill) : nil)
                if let geymdur { try lyklar.geyma(geymdur, gervigreind.adgangur) }
                if flytja, let fyrri { try lyklar.eyda(fyrri.adgangur) }
            }
        } catch {
            if case .keychain(let stada) = error { throw .keychain(stada) }
            throw .skra
        }
        let kodari = JSONEncoder()
        kodari.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            try kodari.encode(gervigreind).write(to: slod, options: .atomic)
        } catch {
            throw .skra
        }
    }

    /// Fjarlægir gervigreindina og lykil hennar.
    public func eyda() throws(Gervigreindargeymsluvilla) {
        if let fyrri = lesa() {
            do { try lyklar.eyda(fyrri.adgangur) } catch {
                if case .keychain(let stada) = error { throw .keychain(stada) }
            }
        }
        guard let slod else { return }
        try? FileManager.default.removeItem(at: slod)
    }

    /// Biðill fyrir virka, stillta gervigreind; nil annars. Þetta er það sem
    /// forritin kalla áður en þau sýna gervigreindarhnapp.
    public func bidill(net: Netkall = URLSessionNetkall()) -> Gervigreindarbidill? {
        guard let gervigreind = lesa(), gervigreind.virk, gervigreind.stillt else { return nil }
        // Staðbundið líkan fær aldrei lykil, og lyklakippan er ekki einu sinni lesin.
        guard gervigreind.tharfLykil else {
            return Gervigreindarbidill(gervigreind: gervigreind, lykill: nil, net: net)
        }
        guard let lykill = lykill(gervigreind), !lykill.isEmpty else { return nil }
        return Gervigreindarbidill(gervigreind: gervigreind, lykill: lykill, net: net)
    }
}

extension Sameign {
    /// Gervigreindin sem FELAG geymir fyrir forritin, án lykils.
    public static var gervigreindURL: URL? {
        undirmappa("FELAG")?.appendingPathComponent("gervigreind.json")
    }

    /// Ráðgjafinn sem FELAG geymir fyrir forritin, án lykils.
    public static var radgjafaURL: URL? {
        undirmappa("FELAG")?.appendingPathComponent("gervigreind-radgjafi.json")
    }
}

// MARK: - Biðill

/// Ein skilaboð í samtali.
public struct Skilabod: Equatable, Sendable {
    public enum Hlutverk: String, Sendable {
        case notandi
        case gervigreind
    }
    public var hlutverk: Hlutverk
    public var texti: String

    public init(_ hlutverk: Hlutverk, _ texti: String) {
        self.hlutverk = hlutverk
        self.texti = texti
    }

    public static func notandi(_ texti: String) -> Skilabod { Skilabod(.notandi, texti) }
}

/// Villa frá gervigreindinni.
public enum Gervigreindarvilla: Error, Equatable, Sendable {
    /// Slóðin er ógild.
    case ogildSlod
    /// Komst ekki á þjónustuna (net, vél ekki í gangi).
    case net(String)
    /// Þjónustan svaraði með villu, t.d. 401 (rangur lykill) eða 404 (líkan).
    case thjonusta(Int, String)
    /// Svarið var ekki á því sniði sem beðið var um.
    case oskiljanlegtSvar
    /// Líkanið hafnaði beiðninni.
    case hafnad
    /// Líkanið er ekki tiltækt á þessari vél (t.d. Apple Intelligence óvirkt).
    case ekkiTiltaek(String)

    /// Lýsing fyrir notandann.
    public var lysing: String {
        switch self {
        case .ogildSlod:              return "Slóðin er ógild."
        case .net(let s):             return "Náði ekki sambandi: \(s)"
        case .thjonusta(401, _), .thjonusta(403, _):
                                      return "Lykillinn var ekki samþykktur."
        case .thjonusta(let k, let s): return "Þjónustan svaraði með villu \(k): \(s)"
        case .oskiljanlegtSvar:       return "Svarið var ekki á réttu sniði."
        case .hafnad:                 return "Líkanið hafnaði beiðninni."
        case .ekkiTiltaek(let s):     return s
        }
    }
}

/// Netlagið, svo prófin keyri án nets.
public protocol Netkall: Sendable {
    func senda(_ beidni: URLRequest) async throws -> (Data, URLResponse)
}

public struct URLSessionNetkall: Netkall {
    public init() {}
    public func senda(_ beidni: URLRequest) async throws -> (Data, URLResponse) {
        try await URLSession.shared.data(for: beidni)
    }
}

/// Kallar á gervigreindina, eins fyrir allar þjónustur.
public struct Gervigreindarbidill: Sendable {

    public let gervigreind: Gervigreind
    private let lykill: String?
    private let net: Netkall

    /// API-útgáfa Anthropic sem beiðnirnar eru skrifaðar fyrir.
    static let anthropicUtgafa = "2026-10-21"

    public init(gervigreind: Gervigreind, lykill: String?, net: Netkall = URLSessionNetkall()) {
        self.gervigreind = gervigreind
        self.lykill = lykill.flatMap { $0.isEmpty ? nil : $0 }
        self.net = net
    }

    /// Líkönin sem þjónustan býður, í stafrófsröð.
    public func likon() async throws(Gervigreindarvilla) -> [String] {
        if gervigreind.thjonusta == .apple { return [Gervigreind.appleLikan] }
        let gogn = try await kalla(beidni(slod: "models", adferd: "GET", meginmal: nil))
        struct Listi: Decodable { struct Likan: Decodable { let id: String }; let data: [Likan] }
        guard let listi = try? JSONDecoder().decode(Listi.self, from: gogn) else { throw .oskiljanlegtSvar }
        return listi.data.map(\.id).sorted()
    }

    /// Svar gervigreindarinnar sem texti.
    public func svara(kerfisbod: String, skilabod: [Skilabod], hamarkslengd: Int = 4096)
        async throws(Gervigreindarvilla) -> String {
        switch gervigreind.thjonusta {
        case .anthropic:
            let meginmal: [String: Any] = [
                "model": gervigreind.likan,
                "max_tokens": hamarkslengd,
                "system": kerfisbod,
                "messages": skilabod.map { ["role": $0.hlutverk == .notandi ? "user" : "assistant", "content": $0.texti] },
            ]
            let gogn = try await kalla(beidni(slod: "messages", adferd: "POST", meginmal: meginmal))
            return try Self.lesaAnthropic(gogn)
        case .openAISamhaeft:
            let meginmal: [String: Any] = [
                "model": gervigreind.likan,
                "messages": [["role": "system", "content": kerfisbod]]
                    + skilabod.map { ["role": $0.hlutverk == .notandi ? "user" : "assistant", "content": $0.texti] },
            ]
            let gogn = try await kalla(beidni(slod: "chat/completions", adferd: "POST", meginmal: meginmal))
            return try Self.lesaOpenAI(gogn)
        case .apple:
            return try await Self.svaraApple(kerfisbod: kerfisbod, skilabod: skilabod, hamarkslengd: hamarkslengd)
        }
    }

    /// Svar gervigreindarinnar afkóðað sem JSON. Kerfisboðið þarf að biðja um
    /// eitt JSON-gildi; texti utan um það (t.d. ```json) er hunsaður.
    public func svaraJSON<T: Decodable>(_ tegund: T.Type, kerfisbod: String, skilabod: [Skilabod],
                                        hamarkslengd: Int = 4096) async throws(Gervigreindarvilla) -> T {
        let texti = try await svara(kerfisbod: kerfisbod, skilabod: skilabod, hamarkslengd: hamarkslengd)
        return try Self.afkoda(tegund, ur: texti)
    }

    /// Prófar tenginguna með stystu mögulegu beiðni.
    public func profa() async throws(Gervigreindarvilla) {
        _ = try await svara(kerfisbod: "Svaraðu með einu orði.", skilabod: [.notandi("Halló")], hamarkslengd: 16)
    }

    // MARK: Innviðir

    static func afkoda<T: Decodable>(_ tegund: T.Type, ur texti: String) throws(Gervigreindarvilla) -> T {
        guard let byrjun = texti.firstIndex(where: { $0 == "{" || $0 == "[" }),
              let endir = texti.lastIndex(where: { $0 == "}" || $0 == "]" }),
              byrjun <= endir,
              let gogn = String(texti[byrjun...endir]).data(using: .utf8),
              let gildi = try? JSONDecoder().decode(tegund, from: gogn)
        else { throw .oskiljanlegtSvar }
        return gildi
    }

    static func lesaAnthropic(_ gogn: Data) throws(Gervigreindarvilla) -> String {
        struct Svar: Decodable {
            struct Bitur: Decodable { let type: String; let text: String? }
            let content: [Bitur]
            let stop_reason: String?
        }
        guard let svar = try? JSONDecoder().decode(Svar.self, from: gogn) else { throw .oskiljanlegtSvar }
        if svar.stop_reason == "refusal" { throw .hafnad }
        let texti = svar.content.filter { $0.type == "text" }.compactMap(\.text).joined()
        guard !texti.isEmpty else { throw .oskiljanlegtSvar }
        return texti
    }

    static func lesaOpenAI(_ gogn: Data) throws(Gervigreindarvilla) -> String {
        struct Svar: Decodable {
            struct Val: Decodable { struct Bod: Decodable { let content: String? }; let message: Bod }
            let choices: [Val]
        }
        guard let svar = try? JSONDecoder().decode(Svar.self, from: gogn),
              let texti = svar.choices.first?.message.content, !texti.isEmpty
        else { throw .oskiljanlegtSvar }
        return texti
    }

    func beidni(slod endi: String, adferd: String, meginmal: [String: Any]?) throws(Gervigreindarvilla) -> URLRequest {
        guard let grunnur = gervigreind.grunnslod else { throw .ogildSlod }
        var beidni = URLRequest(url: grunnur.appendingPathComponent(endi))
        beidni.httpMethod = adferd
        beidni.timeoutInterval = 120
        if let meginmal {
            beidni.setValue("application/json", forHTTPHeaderField: "Content-Type")
            beidni.httpBody = try? JSONSerialization.data(withJSONObject: meginmal)
        }
        switch gervigreind.thjonusta {
        case .anthropic:
            beidni.setValue(Self.anthropicUtgafa, forHTTPHeaderField: "anthropic-version")
            if let lykill { beidni.setValue(lykill, forHTTPHeaderField: "x-api-key") }
        case .openAISamhaeft:
            if let lykill { beidni.setValue("Bearer \(lykill)", forHTTPHeaderField: "Authorization") }
        case .apple:
            break
        }
        return beidni
    }

    private func kalla(_ beidni: URLRequest) async throws(Gervigreindarvilla) -> Data {
        let gogn: Data
        let svar: URLResponse
        do {
            (gogn, svar) = try await net.senda(beidni)
        } catch {
            throw .net(error.localizedDescription)
        }
        let kodi = (svar as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(kodi) else {
            struct Villa: Decodable { struct Innri: Decodable { let message: String? }; let error: Innri? }
            let skilabod = (try? JSONDecoder().decode(Villa.self, from: gogn))?.error?.message
                ?? String(decoding: gogn.prefix(200), as: UTF8.self)
            throw .thjonusta(kodi, skilabod)
        }
        return gogn
    }
}

// MARK: - Apple Intelligence

extension Gervigreindarbidill {

    /// Hvort líkan Apple er tilbúið á vélinni, og annars hvers vegna ekki.
    public static var appleStada: Gervigreindarvilla? {
        #if canImport(FoundationModels)
        if #available(macOS 26.0, iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return nil
            case .unavailable(.deviceNotEligible):
                return .ekkiTiltaek("Þessi tölva styður ekki Apple Intelligence.")
            case .unavailable(.appleIntelligenceNotEnabled):
                return .ekkiTiltaek("Kveiktu á Apple Intelligence í kerfisstillingum.")
            case .unavailable(.modelNotReady):
                return .ekkiTiltaek("Líkan Apple er ekki tilbúið enn; það er líklega að hlaðast niður.")
            case .unavailable:
                return .ekkiTiltaek("Líkan Apple er ekki tiltækt.")
            }
        }
        #endif
        return .ekkiTiltaek("Apple Intelligence krefst macOS 26 eða nýrra.")
    }

    static func svaraApple(kerfisbod: String, skilabod: [Skilabod], hamarkslengd: Int)
        async throws(Gervigreindarvilla) -> String {
        if let villa = appleStada { throw villa }
        #if canImport(FoundationModels)
        if #available(macOS 26.0, iOS 26.0, *) {
            // Fyrri skilaboð fylgja sem texti; síðustu skilaboð notandans eru spurningin.
            let spurning: String
            if skilabod.count == 1, let eina = skilabod.first {
                spurning = eina.texti
            } else {
                spurning = skilabod.map { ($0.hlutverk == .notandi ? "Notandi: " : "Svar: ") + $0.texti }
                    .joined(separator: "\n\n")
            }
            let seta = LanguageModelSession(instructions: kerfisbod)
            do {
                let svar = try await seta.respond(
                    to: spurning,
                    options: GenerationOptions(samplingMode: .greedy, maximumResponseTokens: hamarkslengd))
                let texti = svar.content.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !texti.isEmpty else { throw Gervigreindarvilla.oskiljanlegtSvar }
                return texti
            } catch let villa as Gervigreindarvilla {
                throw villa
            } catch let villa as LanguageModelSession.GenerationError {
                switch villa {
                case .guardrailViolation, .refusal:
                    throw .hafnad
                case .exceededContextWindowSize:
                    throw .ekkiTiltaek("Beiðnin er of löng fyrir líkan Apple.")
                case .unsupportedLanguageOrLocale:
                    throw .ekkiTiltaek("Líkan Apple styður ekki tungumál beiðninnar.")
                default:
                    throw .ekkiTiltaek(villa.localizedDescription)
                }
            } catch {
                throw .ekkiTiltaek(error.localizedDescription)
            }
        }
        #endif
        throw .ekkiTiltaek("Apple Intelligence krefst macOS 26 eða nýrra.")
    }
}
