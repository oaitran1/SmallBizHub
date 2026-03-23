//
//  InputHubView.swift
//  SmallBizHub
//

import SwiftUI

enum InputMethod: String, Identifiable {
    case camera, photo, receipt, barcode, voice, csvImport
    var id: String { rawValue }
}

struct InputHubView: View {
    @Environment(DataStore.self) var store
    @State private var selectedMethod: InputMethod? = nil

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    VStack(spacing: 6) {
                        Text("How would you like to add data?").font(.title3).fontWeight(.semibold)
                        Text("Pick a method below to get started")
                            .font(.subheadline).foregroundColor(.secondary)
                    }.padding(.top, 8)

                    VStack(spacing: 14) {
                        InputMethodCard(icon: "doc.text.viewfinder", title: "Scan Document",
                                        subtitle: "Photograph a paper sales log",
                                        color: Color(hex: "#4A90D9"), isLarge: true) {
                            selectedMethod = .camera
                        }

                        HStack(spacing: 14) {
                            InputMethodCard(icon: "receipt", title: "Receipt",
                                            subtitle: "Scan a store receipt",
                                            color: Color(hex: "#34C759")) { selectedMethod = .receipt }
                            InputMethodCard(icon: "barcode.viewfinder", title: "Barcode",
                                            subtitle: "Scan product codes",
                                            color: Color(hex: "#FF9500")) { selectedMethod = .barcode }
                        }

                        HStack(spacing: 14) {
                            InputMethodCard(icon: "mic.fill", title: "Voice",
                                            subtitle: "Speak your entries",
                                            color: Color(hex: "#AF52DE")) { selectedMethod = .voice }
                            InputMethodCard(icon: "tablecells", title: "Import",
                                            subtitle: "CSV or Excel file",
                                            color: Color(hex: "#FF2D55")) { selectedMethod = .csvImport }
                        }

                        InputMethodCard(icon: "photo.on.rectangle", title: "Choose from Photos",
                                        subtitle: "Pick an existing image of a sales log",
                                        color: Color(hex: "#5AC8FA"), isLarge: true) {
                            selectedMethod = .photo
                        }
                    }.padding(.horizontal)

                    NavigationLink {
                        AddSaleView()
                    } label: {
                        HStack {
                            Image(systemName: "plus.circle.fill").font(.title3)
                            Text("Quick Manual Entry").fontWeight(.medium)
                            Spacer()
                            Image(systemName: "chevron.right").font(.caption).foregroundColor(.secondary)
                        }
                        .padding().background(Color(.systemBackground)).cornerRadius(14)
                        .shadow(color: .black.opacity(0.04), radius: 6, y: 3)
                    }.foregroundColor(.primary).padding(.horizontal)

                    if !store.scannedLogs.isEmpty {
                        VStack(alignment: .leading, spacing: 10) {
                            Text("Recent Imports").font(.headline)
                            ForEach(store.scannedLogs.prefix(3)) { log in
                                HStack(spacing: 12) {
                                    Image(systemName: "doc.text.fill")
                                        .foregroundColor(Color(hex: "#4A90D9")).frame(width: 32)
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text("\(log.parsedItems.count) items detected").font(.subheadline)
                                        Text(log.dateScanned, style: .relative)
                                            .font(.caption).foregroundColor(.secondary)
                                    }
                                    Spacer()
                                    Text("\(log.parsedItems.filter(\.isConfirmed).count) saved")
                                        .font(.caption).padding(.horizontal, 8).padding(.vertical, 3)
                                        .background(Color.green.opacity(0.1))
                                        .foregroundColor(.green).cornerRadius(8)
                                }.padding(12).background(Color(.systemBackground)).cornerRadius(12)
                            }
                        }.padding(.horizontal)
                    }
                }.padding(.bottom, 20)
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Add Data")
            .fullScreenCover(item: $selectedMethod) { method in
                switch method {
                case .camera: ScannerFlowView(sourceType: .camera)
                case .photo: ScannerFlowView(sourceType: .photoLibrary)
                case .receipt: ReceiptScannerView()
                case .barcode: BarcodeScannerView()
                case .voice: VoiceInputView()
                case .csvImport: CSVImportView()
                }
            }
        }
    }
}

struct InputMethodCard: View {
    let icon: String; let title: String; let subtitle: String; let color: Color
    var isLarge: Bool = false; let action: () -> Void

    var body: some View {
        Button(action: action) {
            if isLarge {
                HStack(spacing: 16) {
                    ZStack {
                        RoundedRectangle(cornerRadius: 12).fill(color.opacity(0.15))
                            .frame(width: 52, height: 52)
                        Image(systemName: icon).font(.title2).foregroundColor(color)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(title).font(.headline).foregroundColor(.primary)
                        Text(subtitle).font(.caption).foregroundColor(.secondary)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption).foregroundColor(.secondary)
                }
                .padding().frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(.systemBackground)).cornerRadius(16)
                .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
            } else {
                VStack(spacing: 10) {
                    ZStack {
                        Circle().fill(color.opacity(0.15)).frame(width: 50, height: 50)
                        Image(systemName: icon).font(.title2).foregroundColor(color)
                    }
                    VStack(spacing: 2) {
                        Text(title).font(.subheadline).fontWeight(.semibold).foregroundColor(.primary)
                        Text(subtitle).font(.caption2).foregroundColor(.secondary).lineLimit(1)
                    }
                }
                .padding().frame(maxWidth: .infinity)
                .background(Color(.systemBackground)).cornerRadius(16)
                .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
            }
        }
    }
}
