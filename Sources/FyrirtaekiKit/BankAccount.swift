//  BankAccount.swift — FyrirtaekiKit
//  Sömu reglur og í LAUNA: 4-2-6 tölustafir.
//  © 2026 NNV ehf.

import Foundation

/// Íslenskur bankareikningur: banki-höfuðbók-reikningsnúmer, 4-2-6 tölustafir.
///
/// Engin vartala er til — aðeins lengd og form er hægt að sannreyna. Það
/// grípur innsláttarvillur en ekki ranga tölu.
public struct BankAccount: Sendable, Equatable, Hashable, Codable {
    public let bank: String     // 4
    public let ledger: String   // 2 (höfuðbók)
    public let number: String   // 6

    public init?(_ raw: String) {
        let d = raw.filter(\.isNumber)
        // Sum kerfi sleppa fremstu núllum í höfuðbók eða reikningsnúmeri.
        guard d.count == 12 else { return nil }
        bank = String(d.prefix(4))
        ledger = String(d.dropFirst(4).prefix(2))
        number = String(d.suffix(6))
    }

    /// Eins og reikningsnúmer er alltaf skrifað: 0101-26-123456
    public var formatted: String { "\(bank)-\(ledger)-\(number)" }

    /// Tölustafirnir tólf, án bandstrika — sniðið sem skrár nota.
    public var digits: String { bank + ledger + number }

    /// Tómur strengur er leyfilegur (reitur ekki enn fylltur).
    public static func isValidOrEmpty(_ raw: String) -> Bool {
        raw.isEmpty || BankAccount(raw) != nil
    }
}
