//  FelagSkeyti.swift — FyrirtaekiKit
//  Útgáfa fyrirtækjaskrárinnar út úr sameigninni: það sem FELAG sendir frá sér
//  og önnur forrit hlusta eftir. Einstefna — FELAG gefur út, móttakandi tekur
//  við ef raðnúmerið er hærra en hans eigið. Engin sameining, engir árekstrar.
//
//  Sniðið er JSON (ekki XML eins og companies.xml) því það fer á milli tækja
//  og iOS-hliðin þarf enga XML-þýðingu. Sömu gerðir eru speglaðar í Bill To
//  Book — breytingar þurfa að fara þangað líka.
//
//  © 2026 NNV ehf.

import Foundation

/// Útgáfunúmer skrárinnar eins og það liggur í sameigninni.
/// `serial` er á sekúnduskala (unix-tími) svo það sé samanburðarhæft hvort sem
/// FELAG skrifaði það eða breytingatími companies.xml gaf það.
public struct FelagUtgafa: Codable, Sendable, Equatable {
    public var serial: Int
    public var generated: Date

    public init(serial: Int, generated: Date) {
        self.serial = serial
        self.generated = generated
    }
}

/// Fyrirtækjaskráin á leið út úr sameigninni. Aðeins auðkenni — engir
/// reikningar, engar kvittanir, engin leyndarmál.
public struct FelagSkeyti: Codable, Sendable, Equatable {

    /// Raðnúmer útgáfunnar. Móttakandi tekur aðeins við hærra númeri.
    public var serial: Int
    public var generated: Date
    /// UUID virks fyrirtækis eins og það er í companies.xml.
    public var active: String
    public var companies: [Company]

    public init(serial: Int, generated: Date, active: String, companies: [Company]) {
        self.serial = serial
        self.generated = generated
        self.active = active
        self.companies = companies
    }

    /// Satt þegar þetta skeyti er nýrra en það sem móttakandinn á fyrir.
    public func erNyrraEn(_ serial: Int) -> Bool { self.serial > serial }

    // MARK: Kóðun

    public static func kodari() -> JSONEncoder {
        let kodari = JSONEncoder()
        kodari.dateEncodingStrategy = .iso8601
        kodari.outputFormatting = [.sortedKeys]
        return kodari
    }

    public static func lesari() -> JSONDecoder {
        let lesari = JSONDecoder()
        lesari.dateDecodingStrategy = .iso8601
        return lesari
    }

    public func jsonEncoded() throws -> Data {
        try Self.kodari().encode(self)
    }

    public static func decode(_ gogn: Data) throws -> FelagSkeyti {
        try lesari().decode(FelagSkeyti.self, from: gogn)
    }
}

/// Útgefandinn: hvaða forrit sem ber App Group réttindin getur borið skrána
/// fram — RUKK, VSKIL, LAUNA og BLIZZ jafnt sem FELAG. FELAG helst eini
/// ritillinn; hin lesa aðeins og senda afrit áfram, svo FELAG þarf ekki að
/// vera í gangi til að sími fái skrána.
public enum FelagUtgefandi {

    /// Satt þegar þetta forrit getur yfirhöfuð borið skrána fram.
    public static var getBorid: Bool {
        Sameign.erTiltaek && CompanyStore.sameign != nil
    }

    /// Skeyti úr sameigninni, en aðeins ef hún er nýrri en það sem spyrjandinn
    /// á fyrir. Skilar nil þegar ekkert nýtt er að frétta.
    public static func skeyti(nyrraEn serial: Int) -> FelagSkeyti? {
        guard let utgafa = Sameign.utgafa(), utgafa.serial > serial,
              let store = CompanyStore.sameign else { return nil }
        let file = store.load()
        return FelagSkeyti(serial: utgafa.serial, generated: utgafa.generated,
                           active: file.active, companies: file.companies)
    }
}
