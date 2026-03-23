//
//  CSVImportView.swift
//  SmallBizHub
//

import SwiftUI
import UniformTypeIdentifiers

struct CSVImportView: View {
    @Environment(DataStore.self) var store
    @Environment(\.dismiss) var dismiss

    @State private var step: ImportStep = .selectFile
    @State private var csvRows: [[String]] = []
    @State private var headers: [String] = []
    @State private var nameColumn = 0
    @State private var quantityColumn = 1
    @State private var priceColumn = 2
    @State private var selectedCategory = "General"
    @State private var importType: ImportType = .sales
    @State private var previewItems: [ParsedLineItem] = []
    @State private var showFilePicker = false
    @State private var errorMessage = ""

    enum ImportStep { case selectFile, mapColumns, review, done }
    enum ImportType: String, CaseIterable { case sales = "Sales", inventory = "Inventory" }

    var body: some View {
        NavigationStack {
            VStack {
                // Step indicator
                HStack(spacing: 4) {
                    ForEach(0..<4) { i in
                        Capsule().fill(stepIndex >= i ? Color(hex: "#4A90D9") : Color(.systemGray4))
                            .frame(height: 4)
                    }
                }.padding(.horizontal).padding(.top)

                switch step {
                case .selectFile: selectFileView
                case .mapColumns: mapColumnsView
                case .review: reviewView
                case .done: doneView
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Import CSV").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private var stepIndex: Int {
        switch step { case .selectFile: return 0; case .mapColumns: return 1
        case .review: return 2; case .done: return 3 }
    }

    // MARK: - Step 1
    private var selectFileView: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "doc.text").font(.system(size: 60)).foregroundColor(Color(hex: "#4A90D9"))
            Text("Select a CSV File").font(.title2).fontWeight(.bold)
            Text("Choose a CSV file from your device to import sales or inventory data.")
                .font(.subheadline).foregroundColor(.secondary).multilineTextAlignment(.center)
                .padding(.horizontal, 40)

            Picker("Import as", selection: $importType) {
                ForEach(ImportType.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented).padding(.horizontal, 40)

            Button { showFilePicker = true } label: {
                HStack { Image(systemName: "folder.fill"); Text("Choose File") }
                    .font(.headline).foregroundColor(.white).padding()
                    .frame(maxWidth: .infinity)
                    .background(Color(hex: "#4A90D9")).cornerRadius(14)
            }.padding(.horizontal, 40)

            if !errorMessage.isEmpty {
                Text(errorMessage).font(.caption).foregroundColor(.red).padding(.horizontal)
            }
            Spacer()
        }
        #if os(iOS)
        .sheet(isPresented: $showFilePicker) { DocumentPickerView { url in loadCSV(from: url) } }
        #endif
    }

    // MARK: - Step 2
    private var mapColumnsView: some View {
        ScrollView {
            VStack(spacing: 16) {
                Text("Map Your Columns").font(.title3).fontWeight(.bold)
                Text("Tell us which columns contain which data.")
                    .font(.subheadline).foregroundColor(.secondary)

                if !headers.isEmpty {
                    VStack(spacing: 12) {
                        ColumnPicker(label: "Item Name", selection: $nameColumn, options: headers)
                        ColumnPicker(label: "Quantity", selection: $quantityColumn, options: headers)
                        ColumnPicker(label: "Price", selection: $priceColumn, options: headers)
                    }
                }

                Picker("Category", selection: $selectedCategory) {
                    ForEach(store.categories) { cat in Text(cat.name).tag(cat.name) }
                }.pickerStyle(.menu)

                if csvRows.count > 1 {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Preview").font(.headline)
                        ForEach(Array(csvRows.prefix(4).dropFirst().enumerated()), id: \.offset) { _, row in
                            HStack {
                                Text(safeGet(row, nameColumn)).font(.subheadline)
                                Spacer()
                                Text("x\(safeGet(row, quantityColumn))")
                                    .font(.caption).foregroundColor(.secondary)
                                Text("$\(safeGet(row, priceColumn))")
                                    .font(.subheadline).fontWeight(.medium)
                            }.padding(8).background(Color(.systemBackground)).cornerRadius(8)
                        }
                    }
                }

                Button {
                    buildPreviewItems()
                    withAnimation { step = .review }
                } label: {
                    Text("Continue").font(.headline).foregroundColor(.white)
                        .frame(maxWidth: .infinity).padding()
                        .background(Color(hex: "#4A90D9")).cornerRadius(14)
                }
            }.padding()
        }
    }

    // MARK: - Step 3
    private var reviewView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 8) {
                    Text("\(previewItems.count) items ready to import").font(.headline).padding(.top)
                    ForEach($previewItems) { $item in ParsedItemRow(item: $item) }
                }
            }
            Button {
                performImport()
                withAnimation { step = .done }
            } label: {
                HStack { Image(systemName: "square.and.arrow.down.fill")
                    Text("Import \(previewItems.filter(\.isConfirmed).count) Items") }
                    .font(.headline).foregroundColor(.white).frame(maxWidth: .infinity).padding()
                    .background(Color(hex: "#34C759")).cornerRadius(14)
            }.padding().disabled(previewItems.filter(\.isConfirmed).isEmpty)
        }
    }

    // MARK: - Step 4
    private var doneView: some View {
        VStack(spacing: 16) {
            Spacer()
            Image(systemName: "checkmark.circle.fill").font(.system(size: 60)).foregroundColor(.green)
            Text("Import Complete!").font(.title2).fontWeight(.bold)
            Text("\(previewItems.filter(\.isConfirmed).count) items imported as \(importType.rawValue.lowercased()).")
                .foregroundColor(.secondary)
            Button("Done") { dismiss() }
                .font(.headline).foregroundColor(.white).padding()
                .frame(maxWidth: .infinity)
                .background(Color(hex: "#4A90D9")).cornerRadius(14).padding(.horizontal)
            Spacer()
        }
    }

    // MARK: - Helpers
    private func loadCSV(from url: URL) {
        guard url.startAccessingSecurityScopedResource() else {
            errorMessage = "Cannot access this file."; return
        }
        defer { url.stopAccessingSecurityScopedResource() }
        do {
            let content = try String(contentsOf: url, encoding: .utf8)
            let rows = content.components(separatedBy: .newlines)
                .map { $0.components(separatedBy: ",").map { $0.trimmingCharacters(in: .whitespaces) } }
                .filter { !$0.allSatisfy { $0.isEmpty } }
            guard rows.count >= 2 else {
                errorMessage = "File needs at least a header row and one data row."; return
            }
            csvRows = rows; headers = rows.first ?? []
            nameColumn = 0; quantityColumn = min(1, headers.count - 1)
            priceColumn = min(2, headers.count - 1); errorMessage = ""
            withAnimation { step = .mapColumns }
        } catch { errorMessage = "Could not read file: \(error.localizedDescription)" }
    }

    private func safeGet(_ row: [String], _ index: Int) -> String {
        index < row.count ? row[index] : "—"
    }

    private func buildPreviewItems() {
        previewItems = csvRows.dropFirst().compactMap { row in
            let name = safeGet(row, nameColumn)
            guard !name.isEmpty, name != "—" else { return nil }
            let qty = Int(safeGet(row, quantityColumn))
            let price = Double(safeGet(row, priceColumn).replacingOccurrences(of: "$", with: ""))
            return ParsedLineItem(description: name, quantity: qty, price: price, isConfirmed: true)
        }
    }

    private func performImport() {
        for item in previewItems where item.isConfirmed {
            if importType == .sales {
                store.addSale(Sale(itemName: item.description, quantity: item.quantity ?? 1,
                                   unitPrice: item.price ?? 0, category: selectedCategory))
            } else {
                store.addInventoryItem(InventoryItem(
                    name: item.description, quantity: item.quantity ?? 0,
                    costPrice: 0, sellPrice: item.price ?? 0, category: selectedCategory))
            }
        }
    }
}

struct ColumnPicker: View {
    let label: String; @Binding var selection: Int; let options: [String]
    var body: some View {
        HStack {
            Text(label).font(.subheadline); Spacer()
            Picker(label, selection: $selection) {
                ForEach(Array(options.enumerated()), id: \.offset) { index, name in
                    Text(name).tag(index)
                }
            }.pickerStyle(.menu).labelsHidden()
        }.padding(12).background(Color(.systemBackground)).cornerRadius(12)
    }
}

// MARK: - iOS Document Picker
#if os(iOS)
struct DocumentPickerView: UIViewControllerRepresentable {
    let onPick: (URL) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(onPick: onPick) }
    func makeUIViewController(context: Context) -> UIDocumentPickerViewController {
        let types = [UTType.commaSeparatedText, UTType.plainText, UTType.tabSeparatedText].compactMap { $0 }
        let picker = UIDocumentPickerViewController(forOpeningContentTypes: types)
        picker.delegate = context.coordinator; return picker
    }
    func updateUIViewController(_ vc: UIDocumentPickerViewController, context: Context) {}

    class Coordinator: NSObject, UIDocumentPickerDelegate {
        let onPick: (URL) -> Void
        init(onPick: @escaping (URL) -> Void) { self.onPick = onPick }
        func documentPicker(_ c: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
            guard let url = urls.first else { return }; onPick(url)
        }
    }
}
#endif
