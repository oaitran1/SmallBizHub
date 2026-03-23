//
//  ReceiptScannerView.swift
//  SmallBizHub
//

import SwiftUI
#if os(iOS)
import UIKit
import VisionKit
import Vision
#endif

struct ReceiptScannerView: View {
    @Environment(DataStore.self) var store
    @Environment(\.dismiss) var dismiss

    @State private var phase: ReceiptPhase = .scan
    @State private var result: ReceiptParseResult? = nil
    @State private var parsedItems: [ParsedLineItem] = []
    @State private var selectedCategory = "General"

    enum ReceiptPhase { case scan, review, done }

    var body: some View {
        NavigationStack {
            Group {
                switch phase {
                case .scan:
                    #if os(iOS)
                    DocumentScannerWrapper { text in
                        let parsed = TextParser.parseReceipt(text)
                        result = parsed; parsedItems = parsed.items
                        for i in parsedItems.indices { parsedItems[i].isConfirmed = true }
                        withAnimation { phase = .review }
                    }
                    #else
                    Text("Receipt scanning is only available on iOS.")
                        .foregroundColor(.secondary).padding()
                    #endif

                case .review:
                    ScrollView {
                        VStack(spacing: 16) {
                            if let r = result {
                                VStack(alignment: .leading, spacing: 8) {
                                    if let name = r.storeName {
                                        HStack { Image(systemName: "building.2")
                                            Text(name).font(.headline) }
                                    }
                                    if let date = r.date {
                                        HStack { Image(systemName: "calendar")
                                            Text(date, style: .date).font(.subheadline) }
                                    }
                                    HStack(spacing: 20) {
                                        if let sub = r.subtotal {
                                            VStack { Text("Subtotal").font(.caption).foregroundColor(.secondary)
                                                Text(sub, format: .currency(code: "USD")).fontWeight(.medium) }
                                        }
                                        if let tax = r.tax {
                                            VStack { Text("Tax").font(.caption).foregroundColor(.secondary)
                                                Text(tax, format: .currency(code: "USD")).fontWeight(.medium) }
                                        }
                                        if let total = r.total {
                                            VStack { Text("Total").font(.caption).foregroundColor(.secondary)
                                                Text(total, format: .currency(code: "USD")).fontWeight(.bold) }
                                        }
                                    }
                                }
                                .padding().background(Color(.systemBackground)).cornerRadius(16)
                                .padding(.horizontal)
                            }

                            Picker("Category", selection: $selectedCategory) {
                                ForEach(store.categories) { cat in Text(cat.name).tag(cat.name) }
                            }.pickerStyle(.menu).padding(.horizontal)

                            ForEach($parsedItems) { $item in ParsedItemRow(item: $item) }
                        }.padding(.vertical)
                    }

                case .done:
                    VStack(spacing: 16) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 60)).foregroundColor(.green)
                        Text("Receipt Saved!").font(.title2).fontWeight(.bold)
                        Text("\(parsedItems.filter(\.isConfirmed).count) items added.")
                            .foregroundColor(.secondary)
                        Button("Done") { dismiss() }
                            .font(.headline).foregroundColor(.white).padding()
                            .frame(maxWidth: .infinity)
                            .background(Color(hex: "#4A90D9")).cornerRadius(14).padding(.horizontal)
                    }
                }
            }
            .navigationTitle("Receipt Scanner").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                if phase == .review {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            let log = ScannedLogEntry(rawText: "", parsedItems: parsedItems)
                            store.addScannedLog(log)
                            store.convertScannedItemsToSales(from: log, category: selectedCategory)
                            withAnimation { phase = .done }
                        }
                        .disabled(parsedItems.filter(\.isConfirmed).isEmpty).fontWeight(.semibold)
                    }
                }
            }
        }
    }
}
