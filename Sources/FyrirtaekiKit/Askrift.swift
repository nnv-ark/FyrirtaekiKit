//  Askrift.swift — FyrirtaekiKit
//  Áskriftin sem FELAG selur og hin forritin njóta: ein færsla í sameigninni
//  (`FELAG/askrift.json`) sem segir hvaða áskrift er virk og hvaða forrit hún
//  opnar. FELAG skrifar hana eftir að hafa staðfest kaup með StoreKit; RUKK,
//  VSKiL, LAUNA, BLIZZ og BORK lesa hana.
//
//  Þrjár reglur sem halda þessu heiðarlegu:
//
//   1. Hvert forrit skrifar aðeins færslur fyrir sínar eigin vörur. FELAG
//      skrifar `is.nnv.felag.suite.*`, RUKK skrifar `is.calmail.kula.*`, og
//      svo framvegis. Þannig getur eitt forrit ekki búið til réttindi handa
//      öðru.
//   2. Réttindin koma úr App Store-færslu sem Apple hefur samþykkt — ekki úr
//      lykli, kóða eða vefkaupi (App Store-reglur 3.1.1).
//   3. `jws` ber hina undirrituðu færslu Apple óbreytta. Hún er geymd frá
//      fyrsta degi þótt ekkert sé að sannreyna hana enn, svo hægt sé að bæta
//      dulritunarlegri sannreyningu síðar án þess að breyta sniðinu.
//
//  Traustlíkanið í dag er ílátið sjálft (aðeins forrit teymisins komast í
//  það) auk þess sem `jws` gerir síðari sannreyningu mögulega.
//
//  © 2026 NNV ehf.

import Foundation

/// Vara sem veitir réttindi. Auðkennin verða að stemma við App Store Connect.
public enum AskriftVara: String, CaseIterable, Sendable {

    // Pakkinn sem FELAG selur: opnar öll forritin á pallinum.
    case pakkiManadarleg = "is.nnv.felag.suite.monthly"
    case pakkiArleg      = "is.nnv.felag.suite.yearly"

    // Einstakar áskriftir sem hvert forrit selur sjálft: opna aðeins það.
    case rukkArleg  = "is.calmail.kula.yearly"
    case vskilArleg = "is.nnv.vskil.yearly"
    case launaArleg = "is.nnv.launa.yearly"
    case blizzArleg = "is.nnv.blizz.yearly"

    /// Forritin sem varan opnar.
    ///
    /// Pakkinn opnar öll forrit pallsins sem hann er keyrður á (BORK þar
    /// með, enda Mac-forrit); BORK er ekki selt sér. Einstök
    /// áskrift opnar aðeins sitt forrit — sá sem kaupir VSKiL-áskrift fær
    /// VSKiL, ekki pakkann.
    public var adgangur: Set<FelagForrit> {
        switch self {
        case .pakkiManadarleg, .pakkiArleg:
            return Set(FelagForrit.aThessumPalli)
        case .rukkArleg:  return [.rukk]
        case .vskilArleg: return [.vskil]
        case .launaArleg: return [.launa]
        case .blizzArleg: return [.blizz]
        }
    }

    /// Varan úr auðkenni, eða nil ef hún er okkur ókunn.
    public init?(productId: String) {
        self.init(rawValue: productId)
    }

    /// Forritin sem auðkenni opnar — einnig fyrir auðkenni sem við þekkjum
    /// ekki enn.
    ///
    /// Þegar pakkinn verður seldur inni í hverju forriti fyrir sig (þá þarf
    /// hvert þeirra sína eigin vöru, sjá „Offering a Subscription Across
    /// Multiple Apps“ hjá Apple) fæst auðkenni sem við höfum ekki skráð hér
    /// enn. Öll slík bera `.suite.` í nafninu og opna því pakkann; annað
    /// ókunnugt auðkenni opnar ekki neitt.
    public static func adgangur(fyrirProductId productId: String) -> Set<FelagForrit> {
        if let vara = AskriftVara(productId: productId) { return vara.adgangur }
        if productId.contains(".suite.") { return Set(FelagForrit.aThessumPalli) }
        return []
    }
}

/// Ein staðfest áskrift eins og forritið sem keypti hana skrifaði hana.
public struct AskriftStada: Codable, Sendable, Equatable, Hashable {

    /// Vöruauðkennið, t.d. `is.nnv.felag.suite.monthly`.
    public var productId: String
    /// Næsta gildislok, eða nil ef færslan ber enga dagsetningu.
    public var expires: Date?
    /// Ef Apple hefur afturkallað kaupið (endurgreiðsla).
    public var revocation: Date?
    /// Undirrituð færsla Apple (`Transaction.jwsRepresentation` í StoreKit 2).
    public var jws: String
    /// Hvenær forritið staðfesti þetta síðast.
    public var uppfaert: Date

    public init(productId: String, expires: Date?, revocation: Date? = nil,
                jws: String, uppfaert: Date = .now) {
        self.productId = productId
        self.expires = expires
        self.revocation = revocation
        self.jws = jws
        self.uppfaert = uppfaert
    }

    public var vara: AskriftVara? { AskriftVara(productId: productId) }

    /// Satt meðan áskriftin gildir: ekki afturkölluð og ekki útrunnin.
    public func erVirk(nu: Date = .now) -> Bool {
        if revocation != nil { return false }
        guard let expires else { return true }
        return expires > nu
    }

    /// Satt ef þessi áskrift opnar tiltekið forrit.
    public func veitirAdgang(fyrir forrit: FelagForrit, nu: Date = .now) -> Bool {
        erVirk(nu: nu) && AskriftVara.adgangur(fyrirProductId: productId).contains(forrit)
    }
}

/// Skráin sjálf: allar staðfestu áskriftirnar sem forritin hafa skrifað.
public struct AskriftSkra: Codable, Sendable, Equatable {

    public var faerslur: [AskriftStada]

    public init(faerslur: [AskriftStada] = []) {
        self.faerslur = faerslur
    }

    /// Færslurnar sem gilda núna.
    public func virkar(nu: Date = .now) -> [AskriftStada] {
        faerslur.filter { $0.erVirk(nu: nu) }
    }

    /// Opnar eitthvað í skránni tiltekið forrit?
    public func veitirAdgang(fyrir forrit: FelagForrit, nu: Date = .now) -> Bool {
        faerslur.contains { $0.veitirAdgang(fyrir: forrit, nu: nu) }
    }

    /// Skilar nýrri skrá þar sem færslum tiltekinna vara hefur verið skipt út.
    ///
    /// Hvert forrit kallar á þetta með sínum eigin vöruauðkennum, svo það
    /// snertir aldrei færslur annarra forrita. Færslur sem eiga ekki lengur
    /// við (útrunnar, afturkallaðar) er einfaldlega sleppt í `nýjar`.
    public func skiptaUt(_ nýjar: [AskriftStada],
                         fyrir productIds: Set<String>) -> AskriftSkra {
        AskriftSkra(faerslur: faerslur.filter { !productIds.contains($0.productId) } + nýjar)
    }

    // MARK: Kóðun

    public static func kodari() -> JSONEncoder {
        let kodari = JSONEncoder()
        kodari.dateEncodingStrategy = .iso8601
        kodari.outputFormatting = [.prettyPrinted, .sortedKeys]
        return kodari
    }

    public static func lesari() -> JSONDecoder {
        let lesari = JSONDecoder()
        lesari.dateDecodingStrategy = .iso8601
        return lesari
    }

    public func jsonEncoded() throws -> Data { try Self.kodari().encode(self) }

    public static func decode(_ gogn: Data) throws -> AskriftSkra {
        try lesari().decode(AskriftSkra.self, from: gogn)
    }
}

public extension Sameign {

    /// Áskriftarskráin í sameigninni. Forritin deila henni á sama hátt og
    /// `companies.xml`: engin skráaval, engin bókamerki, engin netþjónusta.
    static var askriftURL: URL? {
        undirmappa("FELAG")?.appendingPathComponent("askrift.json")
    }

    /// Skrifar áskriftarskrána atómt, svo lesandi sjái hana aldrei hálfkláraða.
    @discardableResult
    static func skrifaAskrift(_ skra: AskriftSkra) -> Bool {
        guard let slod = askriftURL, let gogn = try? skra.jsonEncoded() else { return false }
        return (try? gogn.write(to: slod, options: .atomic)) != nil
    }

    /// Les áskriftarskrána. Skilar nil ef hún er ekki til eða ólæsileg —
    /// þá er einfaldlega engin áskrift í gangi.
    static func askrift() -> AskriftSkra? {
        guard let slod = askriftURL, let gogn = try? Data(contentsOf: slod) else { return nil }
        return try? AskriftSkra.decode(gogn)
    }

    /// Opnar skráin tiltekið forrit? Þetta er spurningin sem forritin spyrja.
    static func veitirAdgang(_ forrit: FelagForrit, nu: Date = .now) -> Bool {
        askrift()?.veitirAdgang(fyrir: forrit, nu: nu) ?? false
    }
}
