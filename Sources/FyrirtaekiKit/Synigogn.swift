//  Synigogn.swift — FyrirtaekiKit
//  Sýnigögnin sem fylgja kitinu: þrjú gerfifyrirtæki með gildum kennitölum,
//  gildum bankareikningum og merkis-myndum. FELAG býður þau í Help-valmyndinni
//  („Hlaða sýnigögnum“) svo App Review komist í gegnum forritið án þess að
//  þurfa að slá neitt inn — og svo hægt sé að sannreyna virkni án raungagna.
//
//  Sama skrá er hýst á nordnordvestur.com/felag-demo/companies.xml fyrir
//  App Review. Hún er aldrei skrifuð; hún er aðeins lesin og afrituð í
//  sýnigagnageymsluna (sjá FyrirtaekiGeymsla í FELAG).
//
//  © 2026 NNV ehf.

import Foundation

public enum Synigogn {

    /// Sýnigagnaskráin í kitinu, ef hún fylgdi byggingunni. Skráin er afrituð
    /// heilli möppu (`Gogn/`), svo slóðin ber möppuna með.
    public static var skra: URL? {
        Bundle.module.url(forResource: "synigogn", withExtension: "xml",
                          subdirectory: "Gogn")
    }

    /// Sýnigögnin. Skilar nil ef skráin vantar eða hún er ólæsileg — þá á
    /// FELAG einfaldlega ekki að bjóða sýnigagnahaminn.
    public static func lesa() -> CompanyFile? {
        guard let skra, let gogn = try? Data(contentsOf: skra) else { return nil }
        return CompanyStore.aflusa(gogn)
    }
}
