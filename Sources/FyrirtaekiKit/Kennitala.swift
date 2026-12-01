//  Kennitala.swift — FyrirtaekiKit
//  Sömu reglur og í LAUNA: vartölupróf með þyngdunum 3,2,7,6,5,4,3,2.
//  © 2026 NNV ehf.

import Foundation

/// Íslensk kennitala með vartölu, svo innsláttarvillur nást strax.
///
/// Snið: DDMMÁÁ-NNVÖ
///   1–6   dagur (fyrirtæki: dagur + 40)
///   7–8   raðnúmer
///   9     vartala
///   10    aldarstafur (0 = 2000, 9 = 1900, 8 = 1800)
public struct Kennitala: Sendable, Equatable, Hashable, Codable {
    public let digits: String   // 10 tölustafir, engin bandstrik

    private static let weights = [3, 2, 7, 6, 5, 4, 3, 2]

    public init?(_ raw: String) {
        let d = raw.filter(\.isNumber)
        guard d.count == 10, Self.checksumIsValid(d) else { return nil }
        self.digits = d
    }

    /// Vartala reiknuð úr fyrstu átta stöfunum. Skilar nil ef leifin er 1 —
    /// þá er engin gild vartala til og talan getur ekki verið kennitala.
    static func checkDigit(_ first8: some StringProtocol) -> Int? {
        guard first8.count == 8 else { return nil }
        let sum = zip(first8, weights).reduce(0) { acc, pair in
            acc + (pair.0.wholeNumberValue ?? 0) * pair.1
        }
        let remainder = sum % 11
        if remainder == 1 { return nil }
        return remainder == 0 ? 0 : 11 - remainder
    }

    static func checksumIsValid(_ d: String) -> Bool {
        let chars = Array(d)
        guard let expected = checkDigit(d.prefix(8)) else { return false }
        return chars[8].wholeNumberValue == expected
    }

    /// Tómur strengur er leyfilegur (reitur ekki enn fylltur) — en ógild
    /// kennitala sem er ekki tóm er villa.
    public static func isValidOrEmpty(_ raw: String) -> Bool {
        raw.isEmpty || Kennitala(raw) != nil
    }

    /// Fyrirtæki fá dagsetningu + 40, svo dagurinn er hærri en 31.
    public var isCompany: Bool {
        (Int(digits.prefix(2)) ?? 0) > 31
    }

    /// Með bandstriki, eins og hún er alltaf skrifuð: 470222-1580
    public var formatted: String {
        let i = digits.index(digits.startIndex, offsetBy: 6)
        return "\(digits[..<i])-\(digits[i...])"
    }
}
