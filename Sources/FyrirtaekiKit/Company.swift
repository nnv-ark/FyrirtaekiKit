//  Company.swift — FyrirtaekiKit
//  Sameiginlegu fyrirtækjagögnin sem VSKIL, RUKK, BLIZZ og LAUNA þurfa.
//  © 2026 NNV ehf.

import Foundation

/// Eitt fyrirtæki — sameiginleg kjarnupplýsingar (engin leyndarmál hér;
/// veflykillinn býr í lyklakippunni hjá VSKIL eins og áður).
public struct Company: Identifiable, Codable, Hashable, Sendable {

    // Auðkenni
    public var id: UUID
    public var name: String
    public var kennitala: String        // 10 tölustafir, engin bandstrik
    public var vskNumber: String        // VSK-númer

    // Heimilisfang
    public var street: String
    public var postalCode: String
    public var city: String

    // Samskipti
    public var phone: String
    public var email: String
    public var website: String

    // Banki og merki
    public var bankAccount: String      // 1234-56-789012
    /// Aðrir bankareikningar fyrirtækisins, t.d. vaxtareikningur. `bankAccount`
    /// er áfram aðalreikningurinn sem RUKK prentar á reikninga.
    public var otherBankAccounts: [NamedBankAccount]
    public var tagline: String
    public var logoData: Data?

    public init(id: UUID = UUID(),
                name: String = "",
                kennitala: String = "",
                vskNumber: String = "",
                street: String = "",
                postalCode: String = "",
                city: String = "",
                phone: String = "",
                email: String = "",
                website: String = "",
                bankAccount: String = "",
                otherBankAccounts: [NamedBankAccount] = [],
                tagline: String = "",
                logoData: Data? = nil) {
        self.id = id
        self.name = name
        self.kennitala = kennitala
        self.vskNumber = vskNumber
        self.street = street
        self.postalCode = postalCode
        self.city = city
        self.phone = phone
        self.email = email
        self.website = website
        self.bankAccount = bankAccount
        self.otherBankAccounts = otherBankAccounts
        self.tagline = tagline
        self.logoData = logoData
    }

    /// Nafn til að sýna í fyrirtækjavalmynd.
    public var displayName: String { name.isEmpty ? "Ónefnt fyrirtæki" : name }

    // MARK: Sannreynir

    public var kennitalaIsValid: Bool { Kennitala.isValidOrEmpty(kennitala) }
    public var bankAccountIsValid: Bool { BankAccount.isValidOrEmpty(bankAccount) }
    public var otherBankAccountsAreValid: Bool { otherBankAccounts.allSatisfy(\.isValid) }

    /// Allir bankareikningar fyrirtækisins: aðalreikningurinn fyrst (nafnlaus),
    /// síðan hinir. Auðir, ógildir og tvíteknir reikningar sleppa; sé
    /// aðalreikningurinn líka í `otherBankAccounts` er hann aðeins talinn einu sinni.
    public var allBankAccounts: [NamedBankAccount] {
        let main = BankAccount(bankAccount).map { NamedBankAccount(number: $0.formatted) }
        var seen = Set<String>()
        return ([main].compactMap { $0 } + otherBankAccounts).filter {
            guard let digits = BankAccount($0.number)?.digits else { return false }
            return seen.insert(digits).inserted
        }
    }

    /// Satt ef reikningurinn er sami og aðalreikningurinn eða annar aukareikningur á undan honum.
    public func isDuplicate(_ account: NamedBankAccount) -> Bool {
        guard let digits = BankAccount(account.number)?.digits else { return false }
        if BankAccount(bankAccount)?.digits == digits { return true }
        let before = otherBankAccounts.prefix { $0.id != account.id }
        return before.contains { BankAccount($0.number)?.digits == digits }
    }

    // MARK: Codable

    // Merkið er geymt sem base64-strengur í XML, ekki sem hrátt blob.
    private enum CodingKeys: String, CodingKey {
        case id, name, kennitala, vskNumber
        case street, postalCode, city
        case phone, email, website
        case bankAccount, tagline
        case otherBankAccounts = "otherBankAccount"
        case logoBase64 = "logo"
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
        kennitala = try c.decodeIfPresent(String.self, forKey: .kennitala) ?? ""
        vskNumber = try c.decodeIfPresent(String.self, forKey: .vskNumber) ?? ""
        street = try c.decodeIfPresent(String.self, forKey: .street) ?? ""
        postalCode = try c.decodeIfPresent(String.self, forKey: .postalCode) ?? ""
        city = try c.decodeIfPresent(String.self, forKey: .city) ?? ""
        phone = try c.decodeIfPresent(String.self, forKey: .phone) ?? ""
        email = try c.decodeIfPresent(String.self, forKey: .email) ?? ""
        website = try c.decodeIfPresent(String.self, forKey: .website) ?? ""
        bankAccount = try c.decodeIfPresent(String.self, forKey: .bankAccount) ?? ""
        // Eldri skrár hafa engan otherBankAccount; þá er listinn tómur.
        otherBankAccounts = try c.decodeIfPresent([NamedBankAccount].self, forKey: .otherBankAccounts) ?? []
        tagline = try c.decodeIfPresent(String.self, forKey: .tagline) ?? ""
        if let base64 = try c.decodeIfPresent(String.self, forKey: .logoBase64),
           !base64.isEmpty {
            logoData = Data(base64Encoded: base64)
        } else {
            logoData = nil
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(kennitala, forKey: .kennitala)
        try c.encode(vskNumber, forKey: .vskNumber)
        try c.encode(street, forKey: .street)
        try c.encode(postalCode, forKey: .postalCode)
        try c.encode(city, forKey: .city)
        try c.encode(phone, forKey: .phone)
        try c.encode(email, forKey: .email)
        try c.encode(website, forKey: .website)
        try c.encode(bankAccount, forKey: .bankAccount)
        // Ekkert skrifað þegar listinn er tómur, svo skrá með einum reikningi er óbreytt.
        if !otherBankAccounts.isEmpty {
            try c.encode(otherBankAccounts, forKey: .otherBankAccounts)
        }
        try c.encode(tagline, forKey: .tagline)
        try c.encodeIfPresent(logoData?.base64EncodedString(), forKey: .logoBase64)
    }
}

/// Bankareikningur með nafni, t.d. „Vaxtareikningur“. Í companies.xml:
/// `<otherBankAccount><id>…</id><number>0133-15-123456</number><name>Vaxtareikningur</name></otherBankAccount>`.
public struct NamedBankAccount: Identifiable, Codable, Hashable, Sendable {
    public var id: UUID
    public var number: String   // 1234-56-789012
    public var name: String

    public init(id: UUID = UUID(), number: String = "", name: String = "") {
        self.id = id
        self.number = number
        self.name = name
    }

    public var isValid: Bool { BankAccount(number) != nil }

    private enum CodingKeys: String, CodingKey { case id, number, name }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        number = try c.decodeIfPresent(String.self, forKey: .number) ?? ""
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? ""
    }
}
