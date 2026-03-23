//
//  BarcodeScannerView.swift
//  SmallBizHub
//

import SwiftUI
#if os(iOS)
import UIKit
import AVFoundation
#endif

struct BarcodeScannerView: View {
    @Environment(DataStore.self) var store
    @Environment(\.dismiss) var dismiss

    @State private var scannedCode = ""
    @State private var scannedType = ""
    @State private var isScanning = true
    @State private var matchedItem: InventoryItem? = nil
    @State private var showingAddNew = false

    var body: some View {
        NavigationStack {
            ZStack {
                if isScanning {
                    #if os(iOS)
                    BarcodeCameraView(onCodeScanned: handleScannedCode).ignoresSafeArea()
                    #else
                    Color.black.ignoresSafeArea()
                    Text("Barcode scanning requires an iOS device.")
                        .foregroundColor(.white).padding()
                    #endif
                    VStack {
                        Spacer()
                        RoundedRectangle(cornerRadius: 16)
                            .strokeBorder(Color.white.opacity(0.8), lineWidth: 3)
                            .frame(width: 280, height: 160)
                            .background(Color.white.opacity(0.05)).cornerRadius(16)
                        Text("Point camera at a barcode or QR code")
                            .font(.subheadline).foregroundColor(.white).padding(.top, 12)
                        Spacer(); Spacer().frame(height: 20)
                    }
                } else {
                    ScrollView {
                        VStack(spacing: 20) {
                            VStack(spacing: 12) {
                                Image(systemName: "barcode.viewfinder")
                                    .font(.system(size: 50)).foregroundColor(Color(hex: "#FF9500"))
                                Text(scannedCode).font(.system(.title3, design: .monospaced)).fontWeight(.medium)
                                Text(scannedType).font(.caption).foregroundColor(.secondary)
                                    .padding(.horizontal, 10).padding(.vertical, 4)
                                    .background(Color(.systemGray5)).cornerRadius(8)
                            }.padding().frame(maxWidth: .infinity)
                                .background(Color(.systemBackground)).cornerRadius(16)

                            if let item = matchedItem {
                                VStack(alignment: .leading, spacing: 12) {
                                    HStack {
                                        Image(systemName: "checkmark.circle.fill").foregroundColor(.green)
                                        Text("Found in Inventory").font(.headline)
                                    }
                                    LabeledContent("Name", value: item.name)
                                    LabeledContent("In Stock", value: "\(item.quantity) units")
                                    LabeledContent("Sell Price",
                                                   value: item.sellPrice.formatted(.currency(code: "USD")))
                                    Button { quickSell(item) } label: {
                                        HStack { Image(systemName: "cart.fill.badge.plus")
                                            Text("Quick Sell (1 unit)") }
                                            .font(.headline).foregroundColor(.white)
                                            .frame(maxWidth: .infinity).padding()
                                            .background(Color(hex: "#34C759")).cornerRadius(14)
                                    }
                                }.padding().background(Color(.systemBackground)).cornerRadius(16)
                            } else {
                                VStack(spacing: 12) {
                                    HStack {
                                        Image(systemName: "questionmark.circle").foregroundColor(.orange)
                                        Text("Not in Inventory").font(.headline)
                                    }
                                    Text("This barcode doesn't match any items.")
                                        .font(.subheadline).foregroundColor(.secondary)
                                    Button { showingAddNew = true } label: {
                                        HStack { Image(systemName: "plus.circle.fill")
                                            Text("Add New Item with This Code") }
                                            .font(.headline).foregroundColor(.white)
                                            .frame(maxWidth: .infinity).padding()
                                            .background(Color(hex: "#FF9500")).cornerRadius(14)
                                    }
                                }.padding().background(Color(.systemBackground)).cornerRadius(16)
                            }

                            Button { resetScan() } label: {
                                HStack { Image(systemName: "barcode.viewfinder"); Text("Scan Another") }
                                    .font(.headline).foregroundColor(Color(hex: "#4A90D9"))
                                    .frame(maxWidth: .infinity).padding()
                                    .background(Color(hex: "#4A90D9").opacity(0.1)).cornerRadius(14)
                            }
                        }.padding()
                    }.background(Color(.systemGroupedBackground))
                }
            }
            .navigationTitle("Barcode Scanner").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close") { dismiss() }
                        .foregroundColor(isScanning ? .white : .accentColor)
                }
            }
            .sheet(isPresented: $showingAddNew) { AddInventoryWithSKUView(sku: scannedCode) }
        }
    }

    private func handleScannedCode(code: String, type: String) {
        scannedCode = code; scannedType = type
        matchedItem = store.inventory.first { $0.sku.lowercased() == code.lowercased() }
        withAnimation { isScanning = false }
    }

    private func quickSell(_ item: InventoryItem) {
        store.addSale(Sale(itemName: item.name, quantity: 1, unitPrice: item.sellPrice,
                           category: item.category, notes: "Barcode: \(scannedCode)"))
        resetScan()
    }

    private func resetScan() {
        scannedCode = ""; scannedType = ""; matchedItem = nil
        withAnimation { isScanning = true }
    }
}

struct AddInventoryWithSKUView: View {
    @Environment(DataStore.self) var store
    @Environment(\.dismiss) var dismiss
    let sku: String
    @State private var name = ""
    @State private var quantity = "1"
    @State private var costPrice = ""
    @State private var sellPrice = ""
    @State private var category = "General"

    var body: some View {
        NavigationStack {
            Form {
                Section("Item Info") {
                    TextField("Item name", text: $name).textInputAutocapitalization(.words)
                    LabeledContent("SKU / Barcode", value: sku)
                }
                Section("Stock & Pricing") {
                    HStack { Text("Quantity"); Spacer()
                        TextField("1", text: $quantity).keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing).frame(maxWidth: 100) }
                    HStack { Text("Cost Price"); Spacer()
                        TextField("0.00", text: $costPrice).keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing).frame(maxWidth: 120) }
                    HStack { Text("Sell Price"); Spacer()
                        TextField("0.00", text: $sellPrice).keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing).frame(maxWidth: 120) }
                }
                Section("Category") {
                    Picker("Category", selection: $category) {
                        ForEach(store.categories) { cat in Text(cat.name).tag(cat.name) }
                    }
                }
            }
            .navigationTitle("New Item").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.addInventoryItem(InventoryItem(
                            name: name, sku: sku, quantity: Int(quantity) ?? 1,
                            costPrice: Double(costPrice) ?? 0,
                            sellPrice: Double(sellPrice) ?? 0, category: category))
                        dismiss()
                    }.disabled(name.trimmingCharacters(in: .whitespaces).isEmpty).fontWeight(.semibold)
                }
            }
        }
    }
}

// MARK: - Camera (iOS only)
#if os(iOS)
struct BarcodeCameraView: UIViewControllerRepresentable {
    let onCodeScanned: (String, String) -> Void
    func makeUIViewController(context: Context) -> BarcodeCameraVC {
        let vc = BarcodeCameraVC(); vc.onCodeScanned = onCodeScanned; return vc
    }
    func updateUIViewController(_ vc: BarcodeCameraVC, context: Context) {}
}

class BarcodeCameraVC: UIViewController, AVCaptureMetadataOutputObjectsDelegate {
    var captureSession: AVCaptureSession?
    var previewLayer: AVCaptureVideoPreviewLayer?
    var onCodeScanned: ((String, String) -> Void)?
    private var hasScanned = false

    override func viewDidLoad() { super.viewDidLoad(); view.backgroundColor = .black; setupCamera() }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); previewLayer?.frame = view.bounds }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated); hasScanned = false
        DispatchQueue.global(qos: .userInitiated).async { self.captureSession?.startRunning() }
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated); captureSession?.stopRunning()
    }

    private func setupCamera() {
        let session = AVCaptureSession()
        guard let device = AVCaptureDevice.default(for: .video),
              let input = try? AVCaptureDeviceInput(device: device) else { return }
        if session.canAddInput(input) { session.addInput(input) }
        let output = AVCaptureMetadataOutput()
        if session.canAddOutput(output) {
            session.addOutput(output); output.setMetadataObjectsDelegate(self, queue: .main)
            output.metadataObjectTypes = [.ean8, .ean13, .upce, .code128, .code39, .code93,
                                          .qr, .pdf417, .aztec, .dataMatrix, .itf14]
        }
        let layer = AVCaptureVideoPreviewLayer(session: session)
        layer.videoGravity = .resizeAspectFill; layer.frame = view.bounds
        view.layer.addSublayer(layer)
        captureSession = session; previewLayer = layer
        DispatchQueue.global(qos: .userInitiated).async { session.startRunning() }
    }

    nonisolated func metadataOutput(_ output: AVCaptureMetadataOutput,
                                     didOutput objects: [AVMetadataObject],
                                     from connection: AVCaptureConnection) {
        MainActor.assumeIsolated {
            guard !hasScanned, let obj = objects.first as? AVMetadataMachineReadableCodeObject,
                  let value = obj.stringValue else { return }
            hasScanned = true
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
            let typeStr: String = {
                switch obj.type {
                case .ean13: return "EAN-13"; case .ean8: return "EAN-8"; case .upce: return "UPC-E"
                case .qr: return "QR Code"; case .code128: return "Code 128"; default: return "Barcode"
                }
            }()
            onCodeScanned?(value, typeStr)
        }
    }
}
#endif
