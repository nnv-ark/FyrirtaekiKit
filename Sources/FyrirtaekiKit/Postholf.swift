//  Postholf.swift — FyrirtaekiKit
//  Pósthólfið sem forritin lesa kvittanir og reikninga úr (IMAP, TLS). Það er
//  slegið inn einu sinni, í FELAG, og öll forritin lesa það úr sameigninni:
//  þjónn, gátt, notandi og mappa í `FELAG/postholf.json`, lykilorðið eingöngu
//  í Keychain, undir sameiginlegri þjónustu sem öll forritin lesa. Lykilorðið
//  fer aldrei í skrá eða logg.
//
//  © 2026 NNV ehf.

import Foundation
import Security
import os

/// Eitt pósthólf. Lykilorðið er ekki hluti af gildinu.
public struct Postholf: Codable, Equatable, Sendable {
    public var thjonn: String
    public var gatt: Int
    public var notandi: String
    public var mappa: String

    public init(thjonn: String, gatt: Int = 993, notandi: String, mappa: String = "INBOX") {
        self.thjonn = thjonn
        self.gatt = gatt
        self.notandi = notandi
        self.mappa = mappa
    }

    /// Nóg skráð til að reyna tengingu (lykilorðið er sér).
    public var stillt: Bool {
        !thjonn.trimmingCharacters(in: .whitespaces).isEmpty
            && !notandi.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// Aðgangurinn í Keychain: notandi@þjónn.
    public var adgangur: String {
        "\(notandi.trimmingCharacters(in: .whitespaces))@\(thjonn.trimmingCharacters(in: .whitespaces))"
    }

    /// Google og fleiri sýna forritslykilorð með bilum („abcd efgh ijkl mnop“);
    /// þjónninn vill þau án bila.
    public static func hreinsaLykilord(_ lykilord: String) -> String {
        lykilord.components(separatedBy: .whitespacesAndNewlines).joined()
    }

    /// IMAP-þjónn þekktra póstveitna eftir léni netfangsins. Ekkert fyrir eigin
    /// lén: þar getur pósturinn verið hýstur hvar sem er og ágiskun villir.
    public static func thjonnFyrir(netfang: String) -> String? {
        let hlutar = netfang.trimmingCharacters(in: .whitespaces).lowercased().split(separator: "@")
        guard hlutar.count == 2, !hlutar[0].isEmpty else { return nil }
        switch hlutar[1] {
        case "gmail.com", "googlemail.com":
            return "imap.gmail.com"
        case "icloud.com", "me.com", "mac.com":
            return "imap.mail.me.com"
        case "outlook.com", "hotmail.com", "live.com", "msn.com":
            return "outlook.office365.com"
        case "yahoo.com":
            return "imap.mail.yahoo.com"
        case "simnet.is":
            return "imap.simnet.is"
        default:
            return nil
        }
    }
}

// MARK: - Geymsla

/// Villa við að geyma pósthólfið.
public enum Postholfsvilla: Error, Equatable, Sendable {
    /// Keychain svaraði með þessu OSStatus.
    case keychain(Int32)
    /// Skráin í sameigninni skrifaðist ekki.
    case skra
    /// Sameignin er ekki til (réttindin vantar í bygginguna).
    case enginSameign
}

/// Lykilorð pósthólfs, eftir aðgangi.
public protocol Postholfslyklar: Sendable {
    func lesa(_ adgangur: String) throws(Postholfsvilla) -> String?
    func geyma(_ lykilord: String, _ adgangur: String) throws(Postholfsvilla)
    func eyda(_ adgangur: String) throws(Postholfsvilla)
}

/// Pósthólfið í sameigninni: skráin og lykilorðið saman.
public struct Postholfsgeymsla: Sendable {

    public let slod: URL?
    public let lyklar: Postholfslyklar

    public init(slod: URL?, lyklar: Postholfslyklar) {
        self.slod = slod
        self.lyklar = lyklar
    }

    /// Geymslan eins og forritin nota hana: sameignin og lyklakippa hópsins.
    public static var sameign: Postholfsgeymsla {
        Postholfsgeymsla(slod: Sameign.postholfURL, lyklar: FelagLyklakippa())
    }

    /// Pósthólfið, eða nil ef ekkert er skráð.
    public func lesa() -> Postholf? {
        guard let slod, let gogn = try? Data(contentsOf: slod) else { return nil }
        return try? JSONDecoder().decode(Postholf.self, from: gogn)
    }

    /// Lykilorð pósthólfsins, eða nil ef það vantar.
    public func lykilord(_ holf: Postholf) -> String? {
        (try? lyklar.lesa(holf.adgangur)) ?? nil
    }

    /// Vistar pósthólfið. Autt lykilorð heldur því vistaða, líka ef notandi
    /// eða þjónn breyttist — þá flyst það á nýja aðganginn.
    public func vista(_ holf: Postholf, lykilord: String) throws(Postholfsvilla) {
        guard let slod else { throw .enginSameign }
        let fyrra = lesa()
        let hreint = Postholf.hreinsaLykilord(lykilord)
        let geymt = hreint.isEmpty ? fyrra.flatMap(self.lykilord) : hreint
        if let geymt {
            try lyklar.geyma(geymt, holf.adgangur)
        }
        if let fyrra, fyrra.adgangur != holf.adgangur {
            try lyklar.eyda(fyrra.adgangur)
        }
        let kodari = JSONEncoder()
        kodari.outputFormatting = [.prettyPrinted, .sortedKeys]
        do {
            try kodari.encode(holf).write(to: slod, options: .atomic)
        } catch {
            throw .skra
        }
    }

    /// Fjarlægir pósthólfið og lykilorð þess.
    public func eyda() throws(Postholfsvilla) {
        if let fyrra = lesa() { try lyklar.eyda(fyrra.adgangur) }
        guard let slod else { return }
        try? FileManager.default.removeItem(at: slod)
    }
}

extension Sameign {
    /// Pósthólfið sem FELAG geymir fyrir forritin, án lykilorðs.
    public static var postholfURL: URL? {
        undirmappa("FELAG")?.appendingPathComponent("postholf.json")
    }
}

// MARK: - Keychain

/// Lykilorðið í login-lyklakippunni undir þjónustunni `is.nnv.felag.postholf`.
///
/// Ekki data protection lyklakippan með App Group sem aðgangshóp: hún krefst
/// `application-identifier` úr provisioning profile og forritin eru undirrituð
/// án þess (SecItem skilar -34018). Í login-lyklakippunni á forritið sem bjó
/// hlutinn til aðganginn; hin forritin spyrja notandann einu sinni og muna
/// svarið („Always Allow“). Aðgangslistinn fylgir undirritun teymisins, svo
/// ný bygging spyr ekki aftur.
public struct FelagLyklakippa: Postholfslyklar {

    public static let thjonusta = "is.nnv.felag.postholf"

    /// Þjónustan sem hlutirnir búa undir: pósthólfsins sjálfgefið, en
    /// Gervigreind geymir lykilinn sinn undir `is.nnv.felag.gervigreind`.
    public let thjonustuheiti: String

    public init(thjonustuheiti: String = FelagLyklakippa.thjonusta) {
        self.thjonustuheiti = thjonustuheiti
    }

    private func fyrirspurn(_ adgangur: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword,
         kSecAttrService: thjonustuheiti,
         kSecAttrAccount: adgangur]
    }

    public func lesa(_ adgangur: String) throws(Postholfsvilla) -> String? {
        var leit = fyrirspurn(adgangur)
        leit[kSecReturnData] = true
        leit[kSecMatchLimit] = kSecMatchLimitOne
        var nidurstada: CFTypeRef?
        let stada = SecItemCopyMatching(leit as CFDictionary, &nidurstada)
        if stada == errSecItemNotFound { return nil }
        guard stada == errSecSuccess else { throw .keychain(stada) }
        guard let gogn = nidurstada as? Data, let lykilord = String(data: gogn, encoding: .utf8),
              !lykilord.isEmpty else { return nil }
        return lykilord
    }

    public func geyma(_ lykilord: String, _ adgangur: String) throws(Postholfsvilla) {
        let eigindi: [CFString: Any] = [
            kSecValueData: Data(lykilord.utf8),
            kSecAttrLabel: "FELAG \(thjonustuheiti == Self.thjonusta ? "pósthólf" : "gervigreind") (\(adgangur))"
        ]
        let uppfaert = SecItemUpdate(fyrirspurn(adgangur) as CFDictionary, eigindi as CFDictionary)
        if uppfaert == errSecSuccess { return }
        guard uppfaert == errSecItemNotFound else { throw .keychain(uppfaert) }
        let nytt = fyrirspurn(adgangur).merging(eigindi) { $1 }
            .merging([kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlock]) { $1 }
        let baett = SecItemAdd(nytt as CFDictionary, nil)
        guard baett == errSecSuccess else { throw .keychain(baett) }
    }

    public func eyda(_ adgangur: String) throws(Postholfsvilla) {
        let stada = SecItemDelete(fyrirspurn(adgangur) as CFDictionary)
        guard stada == errSecSuccess || stada == errSecItemNotFound else { throw .keychain(stada) }
    }
}

/// Í minni, fyrir prófanir og forskoðun.
public final class MinnisPostholfslyklar: Postholfslyklar {
    private let geymt = OSAllocatedUnfairLock<[String: String]>(initialState: [:])

    public init() {}

    public func lesa(_ adgangur: String) throws(Postholfsvilla) -> String? { geymt.withLock { $0[adgangur] } }
    public func geyma(_ lykilord: String, _ adgangur: String) throws(Postholfsvilla) {
        geymt.withLock { $0[adgangur] = lykilord }
    }
    public func eyda(_ adgangur: String) throws(Postholfsvilla) {
        _ = geymt.withLock { $0.removeValue(forKey: adgangur) }
    }
}
