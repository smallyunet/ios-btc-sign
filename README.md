# id-wallet-test – BTC Testnet Signer Demo

This project now includes a minimal Bitcoin Testnet P2WPKH signer using Trust Wallet Core, plus a simple SwiftUI screen to try it out.

## What was added

- `BTCSigner.swift`
  - `UTXOModel` data model
  - Hex parsing helpers
  - `parseUTXOsFromJSON(_:)` for Esplora/Blockstream-style UTXO JSON
  - `signBTC_Testnet_P2WPKH(...)` signer that uses WalletCore when present and gracefully stubs otherwise
- `ContentView.swift`
  - A small form to paste UTXO JSON, enter mnemonic, recipient, fee rate, and optional change address, then sign

## Add Trust Wallet Core (iOS)

1) In Xcode, select the project in the navigator, then:
   - File > Add Package Dependencies…
   - Enter repository URL: `https://github.com/trustwallet/wallet-core`
   - Choose the latest stable version.
   - Select the product named `WalletCore` and add it to the iOS app target.

2) Build notes:
   - The package provides a prebuilt `xcframework` for iOS. If you hit simulator linking issues, try a real device build or update to a release that includes the simulator slice.
   - No additional linker flags should be necessary; the binary framework carries its requirements.

No macOS target: WalletCore’s Swift package focuses on iOS. The code uses `#if canImport(WalletCore)` so the app still builds without the package, but signing will be stubbed.

## Try it in the app

- Open the app on an iOS simulator or device.
- In the “BTC Sign Demo” screen:
  - Paste or tap “Paste sample” to prefill a minimal UTXO JSON
  - Enter your BIP39 mnemonic (testnet funds only)
  - Enter a Testnet recipient address (tb1…)
  - Optional: change address and derivation path (default m/84'/1'/0'/0/0)
  - Set fee rate (sats/byte)
  - Tap “Sign (Testnet P2WPKH)”
- If WalletCore is linked, you’ll get a raw transaction hex ready for broadcast.

## Programmatic usage

Call the signer from anywhere in the app:

- Build a `[UTXOModel]`
- Call `signBTC_Testnet_P2WPKH(mnemonic:utxoList:amountSats:byteFee:toAddress:changeAddress:useMaxAmount:derivationPath:)`
- If `useMaxAmount` is true, the function sweeps all UTXOs minus fee to `toAddress`.

## Safety notes

- Use testnet only; addresses should start with `tb1` for P2WPKH.
- Keep mnemonics secure; never hardcode real mnemonics in source.
- Validate UTXO JSON from your backend or a trusted API.

## Troubleshooting

- Build succeeds but signing returns nil:
  - Check that WalletCore is added to the app target and appears under “Frameworks, Libraries, and Embedded Content”.
  - Verify UTXO `txid`, `vout`, and `scriptpubkey` are correct. `txid` should be big-endian as hex; the code flips it internally per Bitcoin’s little-endian outpoint.
- Linker or architecture errors on simulator:
  - Try building for a physical device or update to an xcframework release that includes simulator slices.
# ios-btc-sign
