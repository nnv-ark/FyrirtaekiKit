//  Sameign.swift — FyrirtaekiKit
//  Sameiginlega svæðið sem FELAG og forritin deila: App Group
//  ílátið WS56KAUU82.is.nnv.felag. Þar býr companies.xml og það sem
//  forritin skiptast á (t.d. VSK-yfirlit RUKK fyrir VSKIL) — inni í
//  ílátinu þarf hvorki skráaval né bókamerki, því aðgangurinn fylgir
//  réttindunum sjálfum.
//
//  Réttindin (com.apple.security.application-groups) verða að vera þýdd
//  inn í hvert forrit; FELAG getur ekki veitt þau. Forrit án þeirra fær
//  `mappa == nil` og notar þá sína eldri leið áfram.
//
//  © 2026 NNV ehf.

import Foundation

/// Pallurinn sem forrit býr á. Sameignin er ein á hvoru tæki — Mac-forritin
/// deila ílátinu á Macnum, iOS-forritin sínu í símanum, og fyrirtækjaskráin
/// fer þar á milli sem einstefnu útgáfa (sjá `FelagSkeyti`).
public enum FelagPallur: String, Sendable {
    case mac
    case ios
}

/// Forritin sem FELAG deilir með. Ekkert annað er tengjanlegt.
public enum FelagForrit: String, CaseIterable, Identifiable, Sendable {
    case rukk  = "is.calmail.kula"
    case vskil = "is.nnv.vskil"
    case launa = "is.nnv.launa"
    case blizz = "is.nnv.blizz"
    case bork  = "is.nnv.bork"
    case billtobook = "is.nnv.billtobook"

    public var id: String { rawValue }

    /// Hvaða palli forritið tilheyrir.
    public var pallur: FelagPallur {
        switch self {
        case .billtobook: return .ios
        default:          return .mac
        }
    }

    /// Forritin sem eiga við þennan pall — það sem Tengingar-grindin sýnir.
    public static var aThessumPalli: [FelagForrit] {
        #if os(macOS)
        return allCases.filter { $0.pallur == .mac }
        #else
        return allCases.filter { $0.pallur == .ios }
        #endif
    }

    /// Nafnið eins og það birtist í viðmótinu.
    public var heiti: String {
        switch self {
        case .rukk:  return "RUKK"
        case .vskil: return "VSKIL"
        case .launa: return "LAUNA"
        case .blizz: return "BLIZZ"
        case .bork:  return "BORK"
        case .billtobook: return "Bill To Book"
        }
    }

    /// Stutt lýsing á hlutverki forritsins — sýnd undir nafninu.
    public var hlutverk: String {
        switch self {
        case .rukk:  return "Reikningar"
        case .vskil: return "Virðisaukaskattur"
        case .launa: return "Laun"
        case .blizz: return "Tímaskráning"
        case .bork:  return "Bókhald og banki"
        case .billtobook: return "Kvittanaskönnun (iPhone)"
        }
    }

    /// Forritið sem keyrir þessa stundina, ef það er eitt af okkar.
    public static var thettaForrit: FelagForrit? {
        Bundle.main.bundleIdentifier.flatMap(FelagForrit.init(rawValue:))
    }
}

/// Skráning eins forrits í sameigninni — það sem FELAG les til að vita hvað
/// er tengt. Forritið sjálft skrifar hana; FELAG skrifar hana aldrei fyrir
/// annað forrit, því þá væri hún ósönn.
public struct Tenging: Codable, Equatable, Sendable {
    public var bundleId: String
    public var heiti: String
    public var utgafa: String
    /// Síðast þegar forritið ræsti sig og staðfesti sameignina.
    public var sidastSed: Date

    public init(bundleId: String, heiti: String, utgafa: String, sidastSed: Date) {
        self.bundleId = bundleId
        self.heiti = heiti
        self.utgafa = utgafa
        self.sidastSed = sidastSed
    }
}

/// Ein VSK-yfirlitsskrá í skiptimöppunni: `_vskil-<kt>-<ár>-<tímabil>.json`.
public struct YfirlitSkra: Equatable, Sendable {
    public let url: URL
    /// Kennitala, tölustafir eingöngu.
    public let kennitala: String
    public let ar: Int
    public let timabil: Int

    /// Les nafnið; nil ef það er ekki á sniði yfirlits.
    public init?(nafn: String, mappa: URL) {
        guard nafn.hasPrefix("_vskil-"), nafn.hasSuffix(".json") else { return nil }
        let kjarni = nafn.dropFirst("_vskil-".count).dropLast(".json".count)
        let hlutar = kjarni.split(separator: "-")
        guard hlutar.count >= 3,
              let ar = Int(hlutar[hlutar.count - 2]),
              let timabil = Int(hlutar[hlutar.count - 1]) else { return nil }
        let kt = hlutar.dropLast(2).joined().filter(\.isNumber)
        guard kt.count == 10 else { return nil }
        self.url = mappa.appendingPathComponent(nafn)
        self.kennitala = kt
        self.ar = ar
        self.timabil = timabil
    }
}

/// Aðgangur að sameiginlega ílátinu.
public enum Sameign {

    /// Auðkenni hópsins. Á macOS verður það að bera teymisnúmerið fremst;
    /// á iOS ber hópurinn `group.` forskeytið og ekkert teymi. Þetta eru TVÖ
    /// aðskilin ílát — eitt á hvoru tæki — ekki sama geymslan.
    #if os(macOS)
    public static let hopur = "WS56KAUU82.is.nnv.felag"
    #else
    public static let hopur = "group.is.nnv.felag"
    #endif

    /// Rót ílátsins — nil ef forritið ber ekki réttindin (þá gildir gamla
    /// leiðin: notandi velur möppu og bókamerki er geymt).
    public static var mappa: URL? {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: hopur)
    }

    /// Satt þegar sameignin er til staðar fyrir þetta forrit.
    public static var erTiltaek: Bool { mappa != nil }

    /// companies.xml í sameigninni — sami samningur og FELAG-mappan hafði.
    public static var companiesURL: URL? {
        undirmappa("FELAG")?.appendingPathComponent("companies.xml")
    }

    /// Mappan sem forritin skiptast á skrám í (t.d. `_vskil-…json` frá RUKK).
    public static var skiptimappa: URL? { undirmappa("skipti") }

    /// Útgáfunúmer fyrirtækjaskrárinnar.
    public static var utgafuURL: URL? {
        undirmappa("FELAG")?.appendingPathComponent("utgafa.json")
    }

    /// Núverandi útgáfa skrárinnar, eða nil ef engin companies.xml er til.
    /// FELAG skrifar `utgafa.json` við hverja vistun; vanti hana (eldri FELAG)
    /// er breytingatími companies.xml notaður — hann hækkar líka einhliða á
    /// þessari vél og er á sama kvarða og raðnúmerið, svo leiðirnar blandast.
    public static func utgafa() -> FelagUtgafa? {
        guard let companies = companiesURL,
              FileManager.default.fileExists(atPath: companies.path) else { return nil }
        if let slod = utgafuURL, let gogn = try? Data(contentsOf: slod) {
            let lesari = JSONDecoder()
            lesari.dateDecodingStrategy = .iso8601
            if let utgafa = try? lesari.decode(FelagUtgafa.self, from: gogn) { return utgafa }
        }
        let attrs = try? FileManager.default.attributesOfItem(atPath: companies.path)
        let breytt = (attrs?[.modificationDate] as? Date) ?? Date(timeIntervalSince1970: 0)
        return FelagUtgafa(serial: Int(breytt.timeIntervalSince1970), generated: breytt)
    }

    /// Hækkar útgáfunúmerið — FELAG kallar á þetta eftir hverja vistun.
    /// Gólfið er líðandi stund í sekúndum svo númerið sé á sama kvarða og
    /// breytingatíminn sem varaleiðin gefur.
    @discardableResult
    public static func haekkaUtgafu(_ nu: Date = Date()) -> FelagUtgafa? {
        guard let slod = utgafuURL else { return nil }
        let fyrra = utgafa()?.serial ?? 0
        let utgafa = FelagUtgafa(serial: max(fyrra + 1, Int(nu.timeIntervalSince1970)),
                                 generated: nu)
        let kodari = JSONEncoder()
        kodari.outputFormatting = [.prettyPrinted, .sortedKeys]
        kodari.dateEncodingStrategy = .iso8601
        guard let gogn = try? kodari.encode(utgafa) else { return nil }
        try? gogn.write(to: slod, options: .atomic)
        return utgafa
    }

    /// VSK-yfirlit tímabils á föstum stað — RUKK skrifar, VSKIL les. Nafnið
    /// er það sama og handvirki útflutningurinn notar svo báðar leiðir gefi
    /// sömu skrá.
    ///
    /// Kennitalan fer inn sem tölustafir eingöngu („4702221580“) svo sama
    /// fyrirtæki fái alltaf sama nafn, hvort sem hún er skráð með bandstriki
    /// eða ekki. Skráin tilheyrir einu fyrirtæki og engu öðru.
    public static func yfirlitURL(kennitala: String, ar: Int, timabil: Int) -> URL? {
        let hreinsud = kennitala.filter(\.isNumber)
        guard hreinsud.count == 10 else { return nil }
        return skiptimappa?.appendingPathComponent("_vskil-\(hreinsud)-\(ar)-\(timabil).json")
    }

    /// Reikningayfirlit fyrirtækis á föstum stað — RUKK skrifar, BORK les.
    /// Ein skrá á hvert fyrirtæki (`_bork-reikningar-<kt>.json`); nil ef
    /// kennitalan er ekki 10 stafir eða sameignin er ekki til.
    public static func reikningayfirlitURL(kennitala: String) -> URL? {
        guard let nafn = Reikningayfirlit.skraarheiti(kennitala: kennitala) else { return nil }
        return skiptimappa?.appendingPathComponent(nafn)
    }

    /// VSK-yfirlit eins fyrirtækis í skiptimöppunni — aðeins skrár sem bera
    /// kennitölu þess (eldri nöfn með bandstriki meðtalin). Skrár annarra
    /// fyrirtækja sjást aldrei hér.
    public static func yfirlitSkrar(kennitala: String) -> [YfirlitSkra] {
        let kt = kennitala.filter(\.isNumber)
        guard kt.count == 10, let mappa = skiptimappa,
              let nofn = try? FileManager.default.contentsOfDirectory(atPath: mappa.path)
        else { return [] }
        return nofn.compactMap { nafn in
            guard let s = YfirlitSkra(nafn: nafn, mappa: mappa), s.kennitala == kt else { return nil }
            return s
        }
        .sorted { ($0.ar, $0.timabil) > ($1.ar, $1.timabil) }
    }

    // MARK: Tengingar

    /// Býr til ílátið og undirmöppurnar. FELAG kallar á þetta í ræsingu svo
    /// sameignin sé til áður en nokkur reynir að lesa hana — skilar nil ef
    /// réttindin vantar í bygginguna.
    @discardableResult
    public static func undirbua() -> URL? {
        guard mappa != nil else { return nil }
        _ = undirmappa("FELAG")
        _ = undirmappa("skipti")
        return tengingamappa()
    }

    /// Skráir forritið sem keyrir núna sem tengt. Kallað í ræsingu — ódýrt,
    /// og heldur `sidastSed` réttu svo FELAG geti sýnt hvenær forritið sást.
    @discardableResult
    public static func skraSig() -> Tenging? {
        guard let forrit = FelagForrit.thettaForrit, let mappa = tengingamappa() else { return nil }
        let utgafa = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"
        let tenging = Tenging(bundleId: forrit.rawValue, heiti: forrit.heiti,
                              utgafa: utgafa, sidastSed: Date())
        let kodari = JSONEncoder()
        kodari.outputFormatting = [.prettyPrinted, .sortedKeys]
        kodari.dateEncodingStrategy = .iso8601
        guard let gogn = try? kodari.encode(tenging) else { return nil }
        try? gogn.write(to: mappa.appendingPathComponent("\(forrit.rawValue).json"), options: .atomic)
        return tenging
    }

    /// Skráning forrits, eða nil ef það hefur aldrei tengst.
    public static func tenging(_ forrit: FelagForrit) -> Tenging? {
        guard let mappa = tengingamappa(),
              let gogn = try? Data(contentsOf: mappa.appendingPathComponent("\(forrit.rawValue).json"))
        else { return nil }
        let lesari = JSONDecoder()
        lesari.dateDecodingStrategy = .iso8601
        return try? lesari.decode(Tenging.self, from: gogn)
    }

    /// Allar skráningar sem finnast.
    public static func tengingar() -> [FelagForrit: Tenging] {
        var safn: [FelagForrit: Tenging] = [:]
        for forrit in FelagForrit.allCases {
            if let t = tenging(forrit) { safn[forrit] = t }
        }
        return safn
    }

    /// Fjarlægir skráningu forrits. Forritið heldur réttindunum og skráir sig
    /// aftur í næstu ræsingu — þetta er „gleymdu því núna", ekki lokun.
    public static func aftengja(_ forrit: FelagForrit) {
        guard let mappa = tengingamappa() else { return }
        try? FileManager.default.removeItem(at: mappa.appendingPathComponent("\(forrit.rawValue).json"))
    }

    // MARK: Einkamál

    private static func tengingamappa() -> URL? { undirmappa("tengingar") }

    /// Undirmappa ílátsins, búin til ef hún vantar.
    static func undirmappa(_ nafn: String) -> URL? {
        guard let mappa else { return nil }
        let slod = mappa.appendingPathComponent(nafn, isDirectory: true)
        try? FileManager.default.createDirectory(at: slod, withIntermediateDirectories: true)
        return slod
    }
}
