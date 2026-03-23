//
//  SalesView.swift
//  SmallBizHub
//

import SwiftUI

struct SalesView: View {
    @Environment(DataStore.self) var store
    @State private var showingAddSheet = false
    @State private var searchText = ""
    @State private var selectedCategory = "All"

    var filteredSales: [Sale] {
        var result = store.sales
        if selectedCategory != "All" { result = result.filter { $0.category == selectedCategory } }
        if !searchText.isEmpty { result = result.filter { $0.itemName.localizedCaseInsensitiveContains(searchText) } }
        return result
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(["All"] + store.categories.map(\.name), id: \.self) { cat in
                            ChipButton(title: cat, isSelected: selectedCategory == cat) {
                                withAnimation { selectedCategory = cat }
                            }
                        }
                    }.padding(.horizontal).padding(.vertical, 8)
                }

                List {
                    if filteredSales.isEmpty {
                        ContentUnavailableView("No Sales Yet", systemImage: "cart",
                                               description: Text("Tap + to record your first sale"))
                    } else {
                        ForEach(filteredSales) { sale in SaleRow(sale: sale) }
                            .onDelete { offsets in
                                let ids = offsets.map { filteredSales[$0].id }
                                store.deleteSales(at: IndexSet(
                                    store.sales.indices.filter { ids.contains(store.sales[$0].id) }))
                            }
                    }
                }.listStyle(.plain)
            }
            .searchable(text: $searchText, prompt: "Search sales")
            .navigationTitle("Sales")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !store.sales.isEmpty { EditButton() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { showingAddSheet = true } label: {
                        Image(systemName: "plus.circle.fill").font(.title2)
                    }
                }
            }
            .sheet(isPresented: $showingAddSheet) { AddSaleView() }
        }
    }
}

struct SaleRow: View {
    let sale: Sale
    var body: some View {
        HStack(spacing: 12) {
            Circle().fill(Color(hex: "#4A90D9").opacity(0.15)).frame(width: 44, height: 44)
                .overlay(Image(systemName: "bag.fill").foregroundColor(Color(hex: "#4A90D9")))
            VStack(alignment: .leading, spacing: 3) {
                Text(sale.itemName).font(.body).fontWeight(.medium)
                HStack(spacing: 6) {
                    Text(sale.category).font(.caption2).padding(.horizontal, 6).padding(.vertical, 2)
                        .background(Color(hex: "#4A90D9").opacity(0.1)).cornerRadius(4)
                    Text("Qty: \(sale.quantity)").font(.caption).foregroundColor(.secondary)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(sale.total, format: .currency(code: "USD")).font(.body).fontWeight(.semibold)
                Text(sale.date, format: .dateTime.month(.abbreviated).day())
                    .font(.caption2).foregroundColor(.secondary)
            }
        }.padding(.vertical, 4)
    }
}

struct AddSaleView: View {
    @Environment(DataStore.self) var store
    @Environment(\.dismiss) var dismiss
    @State private var itemName = ""
    @State private var quantity = 1
    @State private var unitPrice = ""
    @State private var category = "General"
    @State private var notes = ""
    @State private var date = Date()

    var isValid: Bool {
        !itemName.trimmingCharacters(in: .whitespaces).isEmpty && Double(unitPrice) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Item Details") {
                    TextField("Item name", text: $itemName)
                        .textInputAutocapitalization(.words)
                    HStack { Text("Quantity"); Spacer()
                        Stepper("\(quantity)", value: $quantity, in: 1...9999) }
                    HStack { Text("Unit Price"); Spacer()
                        TextField("0.00", text: $unitPrice)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing).frame(maxWidth: 120) }
                }
                Section("Category") {
                    Picker("Category", selection: $category) {
                        ForEach(store.categories) { cat in Text(cat.name).tag(cat.name) }
                    }.pickerStyle(.menu)
                }
                Section("Date") {
                    DatePicker("Sale date", selection: $date, displayedComponents: .date)
                }
                Section("Notes (optional)") {
                    TextField("Any notes", text: $notes, axis: .vertical).lineLimit(3)
                }
                if let price = Double(unitPrice) {
                    Section {
                        HStack {
                            Text("Total").font(.headline); Spacer()
                            Text(Double(quantity) * price, format: .currency(code: "USD"))
                                .font(.title2).fontWeight(.bold).foregroundColor(Color(hex: "#34C759"))
                        }
                    }
                }
            }
            .navigationTitle("New Sale").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.addSale(Sale(itemName: itemName.trimmingCharacters(in: .whitespaces),
                                           quantity: quantity, unitPrice: Double(unitPrice) ?? 0,
                                           date: date, category: category, notes: notes))
                        dismiss()
                    }.disabled(!isValid).fontWeight(.semibold)
                }
            }
        }
    }
}

struct ChipButton: View {
    let title: String; let isSelected: Bool; let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.caption).fontWeight(isSelected ? .semibold : .regular)
                .padding(.horizontal, 14).padding(.vertical, 7)
                .background(isSelected ? Color(hex: "#4A90D9") : Color(.systemGray6))
                .foregroundColor(isSelected ? .white : .primary).cornerRadius(20)
        }
    }
}
