//  CompanyStore.swift — FyrirtaekiKit
//  Les og skrifar companies.xml — atómskrift svo lesendur sjái aldrei
//  hálfkláraða skrá.
//  © 2026 NNV ehf.

import Foundation
import XMLCoder
import os

/// Skráning kitsins — lesin með `log show --predicate 'subsystem == "is.nnv.felag.kit"'`.
private let kitLog = Logger(subsystem: "is.nnv.felag.kit", category: "companies")

/// Rót companies.xml. `active` er UUID-strengur virks fyrirtækis (það sem
/// lesendur eiga að nota sjálfkrafa); "@"-forskeytið gerir það að attribute.
public struct CompanyFile: Codable, Equatable, Sendable {
    public var active: String
    public var companies: [Company]

    public init(active: String, companies: [Company]) {
        self.active = active
        self.companies = companies
    }

    public enum CodingKeys: String, CodingKey {
        case active
        case companies = "company"
    }
}

extension CompanyFile: DynamicNodeEncoding {
    public static func nodeEncoding(for key: CodingKey) -> XMLEncoder.NodeEncoding {
        key.stringValue == CodingKeys.active.stringValue ? .attribute : .element
    }
}

/// Les og skrifar companies.xml. Sjálfgefið í sameigninni (App Group) þegar
/// forritið ber réttindin — þar ná öll fjögur forritin í hana án leyfis.
/// Annars á gamla staðnum, ~/Library/Application Support/FELAG/companies.xml.
public final class CompanyStore: Sendable {

    /// Gamli staðurinn. Utan sandkassa var þetta skráin sem forritin deildu í
    /// gegnum bókamerki; í sandkassa vísar sama slóð inn í eigið ílát.
    public static let gamlaSlod: URL = {
        FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("FELAG", isDirectory: true)
            .appendingPathComponent("companies.xml")
    }()

    /// Sameignin ef hún er til staðar, annars gamli staðurinn.
    public static var defaultFileURL: URL { Sameign.companiesURL ?? gamlaSlod }

    /// Skráin í sameigninni, ef hún er til. Forrit sem lesa companies.xml
    /// (RUKK, BLIZZ, VSKIL) eiga að reyna þetta fyrst og falla síðan á
    /// bókamerkið að FELAG-möppunni.
    public static var sameign: CompanyStore? {
        guard let url = Sameign.companiesURL,
              FileManager.default.fileExists(atPath: url.path) else { return nil }
        return CompanyStore(fileURL: url)
    }

    /// Færir companies.xml af gamla staðnum yfir í sameignina, einu sinni.
    /// Afritað en ekki flutt: eldri byggingar RUKK, BLIZZ og VSKIL lesa enn
    /// gamla staðinn í gegnum bókamerki. Gerir ekkert ef sameignin vantar, ef
    /// skrá er þegar þar (sameignin ræður) eða ef gamla skráin er ekki til.
    @discardableResult
    public static func flytjaISameign() -> Bool {
        guard let ny = Sameign.companiesURL else {
            kitLog.info("Sameign ekki til staðar — companies.xml helst á gamla staðnum.")
            return false
        }
        let fm = FileManager.default
        if fm.fileExists(atPath: ny.path) {
            kitLog.notice("companies.xml er þegar í sameigninni.")
            return false
        }
        guard fm.isReadableFile(atPath: gamlaSlod.path) else {
            kitLog.notice("Engin eldri companies.xml til að flytja.")
            return false
        }
        do {
            try fm.copyItem(at: gamlaSlod, to: ny)
            kitLog.notice("companies.xml afrituð í sameignina.")
            return true
        } catch {
            kitLog.error("Flutningur companies.xml mistókst: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    public let fileURL: URL

    public init(fileURL: URL = CompanyStore.defaultFileURL) {
        self.fileURL = fileURL
    }

    /// Les skrána. Vantar skrá eða ógilt innihald → sjálfgefið eitt tómt
    /// fyrirtæki. Ef `active` vísar ekki á til fyrirtæki er fyrsta notað.
    public func load() -> CompanyFile {
        let fallback = CompanyFile(active: "", companies: [Company()])
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? XMLDecoder().decode(CompanyFile.self, from: data),
              !decoded.companies.isEmpty else {
            return fallback
        }
        if decoded.companies.contains(where: { $0.id.uuidString == decoded.active }) {
            return decoded
        }
        var repaired = decoded
        repaired.active = decoded.companies[0].id.uuidString
        return repaired
    }

    /// Skrifar atómt: .atomic skrifar aðhlóðandi skrá og endurnefnir í einni
    //  aðgerð, svo lesandi aldrei sér hálfkláraða skrá.
    public func save(_ file: CompanyFile) throws {
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory,
                                                withIntermediateDirectories: true)
        let encoder = XMLEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(file, withRootKey: "companies")
        try data.write(to: fileURL, options: .atomic)
    }

    /// Aflúsar XML-innihald sem companies.xml. Hentar lesendum sem ná
    /// gögnunum á annan hátt en bein `load()` — t.d. í gegnum security-scoped
    /// bókamerki undir app-sandbox.
    public static func aflusa(_ gogn: Data) -> CompanyFile? {
        guard let file = try? XMLDecoder().decode(CompanyFile.self, from: gogn),
              !file.companies.isEmpty else { return nil }
        return file
    }
}
