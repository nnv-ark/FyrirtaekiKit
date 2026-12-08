# FyrirtaekiKit

Shared Swift package for NNV's Icelandic business apps (RUKK, FELAG, VSKIL,
Bill To Book). It defines the company registry (`companies.xml`), kennitala
and bank-account validation, the shared folder (*sameign*) where the apps
exchange the registry, VAT summaries and the invoice list (`Reikningayfirlit`, RUKK → BORK), and a set of demo data with three
fictional companies.

- macOS 14+ / iOS 17+, Swift 5.9+
- Dependency: [XMLCoder](https://github.com/CoreOffice/XMLCoder)

```swift
.package(url: "https://github.com/nnv-ark/FyrirtaekiKit.git", from: "1.2.0")
```

```sh
swift test
```

All kennitölur, bank accounts and contact details in the demo data and tests
are fictional.

License: MIT © 2026 NNV ehf.
