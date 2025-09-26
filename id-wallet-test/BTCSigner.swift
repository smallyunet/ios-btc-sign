//
//  BTCSigner.swift
//  id-wallet-test
//
//  A lightweight Bitcoin testnet P2WPKH signer using Trust Wallet Core when available.
//  Includes minimal helpers for hex parsing and UTXO JSON decoding.
//

import Foundation

#if canImport(WalletCore)
import WalletCore
#endif

#if canImport(SwiftProtobuf)
import SwiftProtobuf
#endif

// Expose whether WalletCore is available so the UI can provide clearer guidance
#if canImport(WalletCore)
let WalletCoreAvailable = true
#else
let WalletCoreAvailable = false
#endif

// MARK: - Models

/// Minimal UTXO model required for signing.
struct UTXOModel: Identifiable, Hashable {
    /// A stable id composed from txid + vout.
    var id: String { "\(txid):\(vout)" }

    let txid: String         // hex, big-endian string
    let vout: Int
    let value: Int64         // amount in satoshis
    let scriptpubkey: String // hex (e.g. 0014xxxx for P2WPKH, 76a914xxxx88ac for P2PKH)
    let address: String?     // Optional: scriptpubkey_address (e.g. tb1q...)
}

// MARK: - Hex helpers

extension String {
    /// Convert hex string to Data.
    var hexData: Data? { Data(hexString: self) }
}

/// Local helper to convert hex strings to Data (e.g. "0014abcd...")
extension Data {
    init?(hexString: String) {
        var s = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.hasPrefix("0x") || s.hasPrefix("0X") { s.removeFirst(2) }
        // If odd length, left-pad with a zero nibble
        if s.count % 2 != 0 { s = "0" + s }
        let len = s.count
        var data = Data(capacity: len/2)
        var idx = s.startIndex
        while idx < s.endIndex {
            let next = s.index(idx, offsetBy: 2)
            guard next <= s.endIndex else { return nil }
            let byteStr = s[idx..<next]
            guard let b = UInt8(byteStr, radix: 16) else { return nil }
            data.append(b)
            idx = next
        }
        self = data
    }
}

// MARK: - Signer

/// Sign a Bitcoin Testnet P2WPKH transaction using Trust Wallet Core when available.
/// Falls back to a stubbed implementation on platforms where WalletCore is unavailable.
/// - Parameters:
///   - mnemonic: BIP39 mnemonic words.
///   - utxoList: UTXOs to spend.
///   - amountSats: Target send amount in sats (ignored when `useMaxAmount` is true).
///   - byteFee: Fee rate in sats/byte.
///   - toAddress: Recipient testnet address (tb1...).
///   - overrideChangeAddress: Optional change address; if nil, derived from the same key.
///   - useMaxAmount: If true, sweep max available (minus fee) to `toAddress`.
///   - derivationPath: BIP84 path, default m/84'/1'/0'/0/0.
/// - Returns: Hex-encoded raw transaction ready to broadcast, or nil on error.
#if canImport(WalletCore)
func signBTC_Testnet_P2WPKH(
    mnemonic: String,
    utxoList: [UTXOModel],
    amountSats: Int64,
    byteFee: Int64,
    toAddress: String,
    changeAddress overrideChangeAddress: String? = nil,
    useMaxAmount: Bool = false,
    derivationPath: String = "m/84'/1'/0'/0/0"
) -> String? {

    // 1) HD wallet & private key (BIP84 Testnet)
    guard let wallet = HDWallet(mnemonic: mnemonic, passphrase: "") else {
        print("Wallet creation failed"); return nil
    }
    // Derive private key from provided derivation path
    // Use Bitcoin coin type; testnet is handled by HRP/derivation, there is no CoinType.bitcoinTestnet
    let privateKey = wallet.getKey(coin: .bitcoin, derivationPath: derivationPath)

    // 2) Derive a Testnet bech32 address for change when none provided (only needed if not using max amount)
    let changeAddr: String
    if useMaxAmount {
        // When using max amount, no change address is needed (all funds go to recipient)
        changeAddr = ""
    } else {
        let pubKey = privateKey.getPublicKeySecp256k1(compressed: true)
        // Build a bech32 address with testnet HRP "tb"
        let derivedAddr = AnyAddress(publicKey: pubKey, coin: .bitcoin, hrp: "tb").description
        changeAddr = overrideChangeAddress ?? derivedAddr
    }

    // 3) Build signing input
    var input = BitcoinSigningInput.with {
        $0.hashType = BitcoinScript.hashTypeForCoin(coinType: .bitcoin) // SIGHASH_ALL
        $0.amount = useMaxAmount ? 0 : amountSats
        $0.byteFee = byteFee
        $0.toAddress = toAddress
        if !changeAddr.isEmpty {
            $0.changeAddress = changeAddr
        }
        if useMaxAmount { $0.useMaxAmount = true }
    }

    for u in utxoList {
        guard
            let script = u.scriptpubkey.hexData,
            let txidData = u.txid.hexData
        else { print("UTXO parse failed"); return nil }

        // Only native segwit P2WPKH UTXOs are supported by this demo signer
        // P2WPKH scriptPubKey format: 0014{20-byte-hash}
        if !(u.scriptpubkey.lowercased().hasPrefix("0014") && script.count == 22) {
            print("Unsupported scriptPubKey (expected P2WPKH 0014..): \(u.scriptpubkey)")
            return nil
        }

        var utxo = BitcoinUnspentTransaction()
        utxo.outPoint.hash = Data(txidData.reversed()) // txid must be little-endian in outpoint
        utxo.outPoint.index = UInt32(u.vout)
        utxo.outPoint.sequence = UInt32.max
        utxo.amount = u.value
        utxo.script = script
        input.utxo.append(utxo)
    }

    // 4) Add private key (single-sig)
    input.privateKey.append(privateKey.data)

    // 5) Sign (format is same for mainnet/testnet)
    let output: BitcoinSigningOutput = AnySigner.sign(input: input, coin: .bitcoin)

    if !output.errorMessage.isEmpty {
        print("sign error: \(output.errorMessage)")
        return nil
    }

    // 6) Return raw tx hex
    let signedTxHex = output.encoded.hexString
    if signedTxHex.isEmpty {
        print("empty signed tx")
        return nil
    }
    return signedTxHex
}

#else
/// Fallback stub for environments where WalletCore is not available (e.g., macOS CLI via SwiftPM).
/// This allows the project to build and provides actionable guidance at runtime.
func signBTC_Testnet_P2WPKH(
    mnemonic: String,
    utxoList: [UTXOModel],
    amountSats: Int64,
    byteFee: Int64,
    toAddress: String,
    changeAddress overrideChangeAddress: String? = nil,
    useMaxAmount: Bool = false,
    derivationPath: String = "m/84'/1'/0'/0/0"
) -> String? {
    fputs("WalletCore is not available on this platform/toolchain.\n", stderr)
    fputs("Reason: Trust Wallet Core's Swift package targets iOS via a binary xcframework and does not include a macOS slice.\n", stderr)
    fputs("Options:\n", stderr)
    fputs("  1) Build WalletCore from source with macOS and link as a local binaryTarget.\n", stderr)
    fputs("  2) Move this code into an iOS target where WalletCore is supported.\n", stderr)
    fputs("  3) Use another Bitcoin lib for macOS (e.g., BitcoinKit) for signing.\n", stderr)
    return nil
}
#endif

// MARK: - JSON helpers

/// Decode a minimal Esplora/Blockstream-style UTXO array
/// Only uses txid/vout/value/scriptpubkey and optional scriptpubkey_address
func parseUTXOsFromJSON(_ json: Data) -> [UTXOModel] {
    struct Raw: Decodable {
        let txid: String
        let vout: Int
        let value: Int64
        let scriptpubkey: String
        let scriptpubkey_address: String?
    }
    do {
        let raws = try JSONDecoder().decode([Raw].self, from: json)
        return raws.map { r in
            UTXOModel(
                txid: r.txid,
                vout: r.vout,
                value: r.value,
                scriptpubkey: r.scriptpubkey,
                address: r.scriptpubkey_address
            )
        }
    } catch {
        print("parseUTXOsFromJSON error: \(error)")
        return []
    }
}
