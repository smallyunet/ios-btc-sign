//
//  ContentView.swift
//  id-wallet-test
//
//  Created by smallyu on 9/26/25.
//

import SwiftUI

struct ContentView: View {
    @State private var mnemonic: String = ""
    @State private var toAddress: String = ""
    @State private var changeAddress: String = ""
    @State private var feeRate: String = "5" // sats/byte
    @State private var derivationPath: String = "m/84'/1'/0'/0/0"
    @State private var utxoJSON: String = ""
    @State private var resultHex: String = ""
    @State private var errorMsg: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("BTC Sign Demo")) {
                    Text("Fill the fields below and tap Sign.")
                }
                Section(header: Text("Inputs")) {
                    TextField("Mnemonic (BIP39)", text: $mnemonic, axis: .vertical)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                    TextField("Recipient (tb1q...)", text: $toAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                    TextField("Change Address (optional)", text: $changeAddress)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                    TextField("Fee rate (sats/byte)", text: $feeRate)
                        .keyboardType(.numberPad)
                    TextField("Derivation Path", text: $derivationPath)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled(true)
                }

                Section(header: Text("UTXOs JSON")) {
                    TextEditor(text: $utxoJSON)
                        .frame(minHeight: 120)
                        .font(.system(.footnote, design: .monospaced))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(Color.secondary.opacity(0.3))
                        )
                    Button("Paste sample") {
                        utxoJSON = """
                        [{"txid":"aa29e9a8fcf797267b1a0ce94f9ecfd50dfcc4cd0ee011633005901b7be76dfd","vout":1,"value":111928,"scriptpubkey":"001487ea29a42cd28b46911f149cc1998a3eeb75a0f9","scriptpubkey_address":"tb1qsl4znfpv6295dyglzjwvrxv28m4htg8etxpssc"}]
                        """
                    }
                }

                Section {
                    Button("Sign (Testnet P2WPKH)") { sign() }
                        .buttonStyle(.borderedProminent)
                }

                if !resultHex.isEmpty {
                    Section(header: Text("Signed TX (hex)")) {
                        Text(resultHex)
                            .font(.system(.footnote, design: .monospaced))
                            .textSelection(.enabled)
                    }
                }
                if !errorMsg.isEmpty {
                    Section(header: Text("Error")) {
                        Text(errorMsg)
                            .foregroundColor(.red)
                            .font(.footnote)
                    }
                }
            }
            .navigationTitle("BTC Sign Demo")
            .onAppear { print("ContentView appeared") }
        }
    }

    private func sign() {
        errorMsg = ""
        resultHex = ""
        guard let fee = Int64(feeRate) else { errorMsg = "Invalid fee rate"; return }

        // Basic validations to reduce common mistakes
        guard derivationPath.hasPrefix("m/") else {
            errorMsg = "Derivation path should start with m/... (e.g., m/84'/1'/0'/0/0)"
            return
        }
        guard toAddress.lowercased().hasPrefix("tb1") else {
            errorMsg = "Recipient must be a Testnet bech32 (tb1...) address"
            return
        }

        // Parse UTXOs
        let data = utxoJSON.data(using: .utf8) ?? Data()
        let utxos = parseUTXOsFromJSON(data)
        guard !mnemonic.isEmpty, !toAddress.isEmpty else {
            errorMsg = "Mnemonic and Recipient are required"
            return
        }
        guard !utxos.isEmpty else {
            errorMsg = "No UTXOs parsed from JSON"
            return
        }

        // Sum amount for sweep (useMaxAmount)
        let total = utxos.reduce(0) { $0 + $1.value }

        if let hex = signBTC_Testnet_P2WPKH(
            mnemonic: mnemonic,
            utxoList: utxos,
            amountSats: total,
            byteFee: fee,
            toAddress: toAddress,
            changeAddress: changeAddress.isEmpty ? nil : changeAddress,
            useMaxAmount: true,
            derivationPath: derivationPath
        ) {
            resultHex = hex
        } else {
            if !WalletCoreAvailable {
                errorMsg = "WalletCore not linked in this build. Open the iOS target and add Trust Wallet Core via Swift Package Manager."
            } else {
                errorMsg = "Signing failed (see console for details). Ensure UTXOs are P2WPKH (scriptpubkey starts with 0014...) and addresses are testnet."
            }
        }
    }
}

#Preview {
    ContentView()
}
