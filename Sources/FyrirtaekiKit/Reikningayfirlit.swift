//  Reikningayfirlit.swift — FyrirtaekiKit
//  Reikningayfirlitið: allir útgefnir reikningar og kreditreikningar eins
//  fyrirtækis úr RUKK. RUKK skrifar það í Sameign í hvert sinn sem reikningar
//  breytast og BORK les það til að bóka reikningana og para innborganir
//  (ADR 0002 í BORK). Samningurinn býr hér svo bæði forritin lesi og skrifi
//  sama snið.
//
//  Lyklarnir á vírnum eru nöfn svæðanna, svo nafn á svæði má aldrei breytast;
//  breyting sem lesandi skilur ekki hækkar `utgafa`.
//
//  © 2026 NNV ehf.

import Foundation

/// Útgefnir reikningar eins fyrirtækis: ein skrá á hvert fyrirtæki.
///
/// Skráin heitir `_bork-reikningar-<kt>.json` (sjá `skraarheiti` og
/// `Sameign.reikningayfirlitURL`). Drög og tilboð eru aldrei með. Upphæðir
/// eru þær sem standa á reikningnum sjálfum, námundaðar í aura eins og í
/// VSK-yfirliti RUKK; kreditreikningar bera mínus. Þessi týpa sannreynir ekki
/// innihaldið — það gerir lesandinn (BORK).
public struct Reikningayfirlit: Codable, Sendable, Equatable, Hashable {

    /// Fast merki sniðsins.
    public static let tegundSnids = "RUKK-REIKNINGAR"
    /// Útgáfan sem skrifuð er í dag.
    public static let nyjastaUtgafa = 1
    /// Forskeyti skráarheitisins. Byrjar ekki á `_vskil-`, svo `YfirlitSkra`
    /// (og þar með VSKIL) tekur skrána aldrei fyrir VSK-yfirlit.
    public static let forskeyti = "_bork-reikningar-"

    /// Alltaf `RUKK-REIKNINGAR`.
    public var tegund: String
    /// Útgáfa sniðsins.
    public var utgafa: Int
    /// Kennitala útgáfufyrirtækisins eins og hún er skráð (með eða án bandstriks).
    public var kennitala: String
    /// Heiti útgáfufyrirtækisins.
    public var fyrirtaeki: String?
    /// Reikningarnir, í röð bókunardags og númers.
    public var reikningar: [Reikningur]

    public init(tegund: String = Reikningayfirlit.tegundSnids,
                utgafa: Int = Reikningayfirlit.nyjastaUtgafa,
                kennitala: String, fyrirtaeki: String?, reikningar: [Reikningur]) {
        self.tegund = tegund
        self.utgafa = utgafa
        self.kennitala = kennitala
        self.fyrirtaeki = fyrirtaeki
        self.reikningar = reikningar
    }

    /// Einn útgefinn reikningur eða kreditreikningur.
    public struct Reikningur: Codable, Sendable, Equatable, Hashable, Identifiable {
        /// Stöðugt auðkenni reikningsins; breytist aldrei, hvað sem breytist á
        /// reikningnum. Sama auðkenni og RUKK setur framan við raðir hans í
        /// VSK-yfirlitinu.
        public var audkenni: String
        /// Reikningsnúmerið eins og það stendur á reikningnum.
        public var numer: String
        /// Satt fyrir kreditreikning; upphæðir hans eru þá með mínus.
        public var kreditreikningur: Bool
        /// Númer reikningsins sem kreditreikningurinn leiðréttir.
        public var kreditarNumer: String?
        /// Auðkenni reikningsins sem kreditreikningurinn leiðréttir, ef hann finnst.
        public var kreditarAudkenni: String?
        /// Útgáfudagur (yyyy-MM-dd).
        public var utgafudagur: String
        /// Bókunardagur (yyyy-MM-dd): dagurinn sem reikningurinn telst til
        /// VSK-tímabils. Sjálfgefið sá sami og útgáfudagur.
        public var bokunardagur: String
        /// Gjalddagi (yyyy-MM-dd), ef settur.
        public var gjalddagi: String?
        public var vidskiptavinur: Vidskiptavinur
        /// ISO 4217 gjaldmiðill, t.d. `ISK`.
        public var gjaldmidill: String
        public var stada: Stada
        /// Ein röð á hvert VSK-þrep reikningsins, eftir afslátt.
        public var threp: [Threp]
        public var samtala: Samtala

        public var id: String { audkenni }

        public init(audkenni: String, numer: String, kreditreikningur: Bool = false,
                    kreditarNumer: String? = nil, kreditarAudkenni: String? = nil,
                    utgafudagur: String, bokunardagur: String, gjalddagi: String?,
                    vidskiptavinur: Vidskiptavinur, gjaldmidill: String, stada: Stada,
                    threp: [Threp], samtala: Samtala) {
            self.audkenni = audkenni
            self.numer = numer
            self.kreditreikningur = kreditreikningur
            self.kreditarNumer = kreditarNumer
            self.kreditarAudkenni = kreditarAudkenni
            self.utgafudagur = utgafudagur
            self.bokunardagur = bokunardagur
            self.gjalddagi = gjalddagi
            self.vidskiptavinur = vidskiptavinur
            self.gjaldmidill = gjaldmidill
            self.stada = stada
            self.threp = threp
            self.samtala = samtala
        }
    }

    /// Kaupandinn eins og hann stendur á reikningnum.
    public struct Vidskiptavinur: Codable, Sendable, Equatable, Hashable {
        public var nafn: String
        /// Kennitala viðskiptavinar eins og hún er skráð; nil ef engin.
        public var kennitala: String?

        public init(nafn: String, kennitala: String?) {
            self.nafn = nafn
            self.kennitala = kennitala
        }
    }

    /// Staða reikningsins í RUKK.
    public enum Stada: String, Codable, Sendable, CaseIterable {
        /// Útgefinn og ógreiddur (líka gjaldfallinn).
        case sent
        /// Merktur greiddur í RUKK.
        case greitt
        /// Hætt við reikninginn í RUKK.
        case haettVid
    }

    /// Reikningurinn á einu VSK-þrepi.
    public struct Threp: Codable, Sendable, Equatable, Hashable {
        /// VSK-þrep sem heiltala: 0, 11 eða 24.
        public var threp: Int
        /// Upphæð án VSK, eftir afslátt.
        public var netto: Decimal
        /// VSK-upphæðin.
        public var vsk: Decimal

        public init(threp: Int, netto: Decimal, vsk: Decimal) {
            self.threp = threp
            self.netto = netto
            self.vsk = vsk
        }
    }

    /// Samtala reikningsins; summa þrepanna.
    public struct Samtala: Codable, Sendable, Equatable, Hashable {
        /// Án VSK.
        public var netto: Decimal
        public var vsk: Decimal
        /// Með VSK: það sem viðskiptavinurinn greiðir.
        public var samtals: Decimal

        public init(netto: Decimal, vsk: Decimal, samtals: Decimal) {
            self.netto = netto
            self.vsk = vsk
            self.samtals = samtals
        }

        /// Samtala þrepanna.
        public init(threp: [Threp]) {
            let netto = threp.reduce(Decimal(0)) { $0 + $1.netto }
            let vsk = threp.reduce(Decimal(0)) { $0 + $1.vsk }
            self.init(netto: netto, vsk: vsk, samtals: netto + vsk)
        }
    }

    // MARK: Skráin

    /// `_bork-reikningar-<kt>.json`, kennitalan sem tölustafir eingöngu svo
    /// sama fyrirtæki fái alltaf sama nafn. Nil ef kennitalan er ekki 10 stafir.
    public static func skraarheiti(kennitala: String) -> String? {
        let hreinsud = kennitala.filter(\.isNumber)
        guard hreinsud.count == 10 else { return nil }
        return "\(forskeyti)\(hreinsud).json"
    }

    // MARK: Kóðun

    /// Sami kóðari og VSK-yfirlitið: fallega prentað, raðaðir lyklar, engar
    /// dagsetningar (þær eru strengir). Sama innihald gefur því sömu bæti.
    public static func kodari() -> JSONEncoder { VskYfirlit.kodari() }

    public func jsonEncoded() throws -> Data { try Self.kodari().encode(self) }

    public static func decode(_ gogn: Data) throws -> Reikningayfirlit {
        try JSONDecoder().decode(Reikningayfirlit.self, from: gogn)
    }
}
