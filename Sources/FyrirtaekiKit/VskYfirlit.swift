//  VskYfirlit.swift — FyrirtaekiKit
//  VSK-yfirlitið: samantekt eins VSK-tímabils sem VSKIL les. RUKK skrifar
//  það í dag (`VskSummaryExporter`), BORK tekur við (ADR 0002) og VSKIL les
//  (`RukkYfirlit`). Samningurinn býr hér svo allir lesi og skrifi sama snið.
//
//  Sniðið á vírnum er óbreytt frá því sem RUKK skrifar — lyklarnir eru
//  nöfn svæðanna, svo nafn á svæði má aldrei breytast. Lesið er bæði
//  útgáfa 1 (án `audkenni`/`dagsetning`) og útgáfa 2.
//
//  © 2026 NNV ehf.

import Foundation

/// VSK-yfirlit eins fyrirtækis fyrir eitt VSK-tímabil.
///
/// Skráin heitir `_vskil-<kt>-<ár>-<tímabil>.json` (sjá
/// `Sameign.yfirlitURL`). Þessi týpa sannreynir ekki innihaldið — það gerir
/// lesandinn (VSKIL), sem hafnar skrá ef `tegund`, `utgafa`, `timabil` eða
/// samtalan stemma ekki.
public struct VskYfirlit: Codable, Sendable, Equatable, Hashable {

    /// Fast merki sniðsins.
    public static let tegundSnids = "VSKIL-YFIRLIT"
    /// Útgáfan sem skrifuð er í dag: raðirnar bera `audkenni` og `dagsetning`.
    public static let nyjastaUtgafa = 2

    /// Alltaf `VSKIL-YFIRLIT`.
    public var tegund: String
    /// Útgáfa sniðsins (1 eða 2).
    public var utgafa: Int
    /// Kennitala fyrirtækisins eins og hún er skráð (með eða án bandstriks).
    public var kennitala: String?
    /// Heiti fyrirtækisins.
    public var fyrirtaeki: String?
    /// VSK-númer fyrirtækisins.
    public var vskNumer: String?
    /// Ár tímabilsins.
    public var ar: Int
    /// Tímabil í númerum Skattsins: 08 (jan–feb) … 48 (nóv–des).
    public var timabil: Int
    /// Heiti tímabilsins, t.d. „júl–ágú“.
    public var timabilHeiti: String?
    /// Fyrsti dagur tímabilsins (yyyy-MM-dd).
    public var dagsFra: String?
    /// Síðasti dagur tímabilsins (yyyy-MM-dd).
    public var dagsTil: String?
    /// Útgefnir reikningar og kreditreikningar (með mínus) — útskattur.
    public var sala: [Rod]
    /// Kostnaðarfærslur — innskattur.
    public var innkaup: [Rod]
    /// Samtala reiknuð af röðunum, námunduð í tvo aukastafi.
    public var samtala: Samtala

    public init(tegund: String = VskYfirlit.tegundSnids,
                utgafa: Int = VskYfirlit.nyjastaUtgafa,
                kennitala: String?, fyrirtaeki: String?, vskNumer: String?,
                ar: Int, timabil: Int, timabilHeiti: String?,
                dagsFra: String?, dagsTil: String?,
                sala: [Rod], innkaup: [Rod], samtala: Samtala) {
        self.tegund = tegund
        self.utgafa = utgafa
        self.kennitala = kennitala
        self.fyrirtaeki = fyrirtaeki
        self.vskNumer = vskNumer
        self.ar = ar
        self.timabil = timabil
        self.timabilHeiti = timabilHeiti
        self.dagsFra = dagsFra
        self.dagsTil = dagsTil
        self.sala = sala
        self.innkaup = innkaup
        self.samtala = samtala
    }

    /// Ein röð yfirlitsins: ein færsla á einu VSK-þrepi.
    public struct Rod: Codable, Sendable, Equatable, Hashable {
        /// Lýsing sem VSKIL birtir í færslulistanum.
        public var lysing: String
        /// VSK-þrep sem heiltala: 0, 11 eða 24.
        public var threp: Int
        /// Upphæð án VSK.
        public var netto: Decimal
        /// VSK-upphæðin.
        public var vsk: Decimal
        /// Stöðugt auðkenni raðarinnar: auðkenni upprunafærslunnar + `#þrep`.
        /// VSKIL flytur hverja röð inn nákvæmlega einu sinni eftir því.
        /// Nil í útgáfu 1.
        public var audkenni: String?
        /// Dagsetning færslunnar (yyyy-MM-dd). Nil í útgáfu 1.
        public var dagsetning: String?

        public init(lysing: String, threp: Int, netto: Decimal, vsk: Decimal,
                    audkenni: String? = nil, dagsetning: String? = nil) {
            self.lysing = lysing
            self.threp = threp
            self.netto = netto
            self.vsk = vsk
            self.audkenni = audkenni
            self.dagsetning = dagsetning
        }
    }

    /// Samtala tímabilsins — sömu svæði og VSK-skýrslan.
    public struct Samtala: Codable, Sendable, Equatable, Hashable {
        /// Velta í 24 % þrepi (án VSK).
        public var velta24: Decimal
        /// Velta í 11 % þrepi (án VSK).
        public var velta11: Decimal
        /// Undanþegin velta (0 %).
        public var undanthegin: Decimal
        /// Útskattur í 24 % þrepi.
        public var utskattur24: Decimal
        /// Útskattur í 11 % þrepi.
        public var utskattur11: Decimal
        /// Innskattur í 24 % þrepi.
        public var innskattur24: Decimal
        /// Innskattur í 11 % þrepi.
        public var innskattur11: Decimal

        public init(velta24: Decimal = 0, velta11: Decimal = 0, undanthegin: Decimal = 0,
                    utskattur24: Decimal = 0, utskattur11: Decimal = 0,
                    innskattur24: Decimal = 0, innskattur11: Decimal = 0) {
            self.velta24 = velta24
            self.velta11 = velta11
            self.undanthegin = undanthegin
            self.utskattur24 = utskattur24
            self.utskattur11 = utskattur11
            self.innskattur24 = innskattur24
            self.innskattur11 = innskattur11
        }
    }

    // MARK: Kóðun

    /// Sami kóðari og RUKK notar: fallega prentað, raðaðir lyklar, engar
    /// dagsetningar (þær eru strengir).
    public static func kodari() -> JSONEncoder {
        let kodari = JSONEncoder()
        kodari.outputFormatting = [.prettyPrinted, .sortedKeys]
        return kodari
    }

    public func jsonEncoded() throws -> Data { try Self.kodari().encode(self) }

    public static func decode(_ gogn: Data) throws -> VskYfirlit {
        try JSONDecoder().decode(VskYfirlit.self, from: gogn)
    }
}
