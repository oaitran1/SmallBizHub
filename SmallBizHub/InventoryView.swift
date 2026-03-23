//
//  InventoryView.swift
//  SmallBizHub
//

import SwiftUI

struct InventoryView: View {
    @Environment(DataStore.self) var store
    @State private var showingAddSheet = false
    @State private var searchText = ""
    @State private var sortOption: SortOption = .name
    @State private var showLowStockOnly = false

    enum SortOption: String, CaseIterable { case name = "Name", quantity = "Quantity", value = "Value" }

    var filteredInventory: [InventoryItem] {
        var items = store.inventory
        if showLowStockOnly { items = items.filter { $0.isLowStock } }
        if !searchText.isEmpty {
            items = items.filter { $0.name.localizedCaseInsensitiveContains(searchText) ||
                $0.sku.localizedCaseInsensitiveContains(searchText) }
        }
        switch sortOption {
        case .name: items.sort { $0.name.localizedCompare($1.name) == .orderedAscending }
        case .quantity: items.sort { $0.quantity < $1.quantity }
        case .value: items.sort { (Double($0.quantity) * $0.sellPrice) > (Double($1.quantity) * $1.sellPrice) }
        }
        return items
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                HStack(spacing: 16) {
                    InventoryStat(label: "Items", value: "\(store.inventory.count)")
                    InventoryStat(label: "Total Value",
                                  value: store.inventory.reduce(0) { $0 + Double($1.quantity) * $1.sellPrice }
                        .formatted(.currency(code: "USD")))
                    InventoryStat(label: "Low Stock",
                                  value: "\(store.inventory.filter { $0.isLowStock }.count)", isAlert: true)
                }.padding().background(Color(.systemBackground))

                HStack {
                    Picker("Sort", selection: $sortOption) {
                        ForEach(SortOption.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                    }.pickerStyle(.segmented)
                    Toggle(isOn: $showLowStockOnly) {
                        Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                    }.toggleStyle(.button).tint(showLowStockOnly ? .orange : .gray)
                }.padding(.horizontal).padding(.vertical, 8)

                List {
                    if filteredInventory.isEmpty {
                        ContentUnavailableView("No Inventory Items", systemImage: "shippingbox",
                                               description: Text("Tap + to add your first item"))
                    } else {
                        ForEach(filteredInventory) { item in
                            NavigationLink { InventoryDetailView(item: item) } label: {
                                InventoryRow(item: item)
                            }
                        }.onDelete { offsets in
                            let ids = offsets.map { filteredInventory[$0].id }
                            store.deleteInventoryItems(at: IndexSet(
                                store.inventory.indices.filter { ids.contains(store.inventory[$0].id) }))
                        }
                    }
                }.listStyle(.plain)
            }
            .searchable(text: $searchText, prompt: "Search by name or SKU")
            .navigationTitle("Inventory")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    if !store.inventory.isEmpty { EditButton() }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { showingAddSheet = true } label: {
                        Image(systemName: "plus.circle.fill").font(.title2)
                    }
                }
            }
            .sheet(isPresented: $showingAddSheet) { AddInventoryItemView() }
        }
    }
}

struct InventoryStat: View {
    let label: String; let value: String; var isAlert: Bool = false
    var body: some View {
        VStack(spacing: 4) {
            Text(value).font(.headline).fontWeight(.bold)
                .foregroundColor(isAlert ? .orange : .primary)
            Text(label).font(.caption2).foregroundColor(.secondary)
        }.frame(maxWidth: .infinity)
    }
}

struct InventoryRow: View {
    let item: InventoryItem
    var body: some View {
        HStack(spacing: 12) {
            RoundedRectangle(cornerRadius: 4)
                .fill(item.isLowStock ? Color.red : Color.green)
                .frame(width: 4, height: 40)
            VStack(alignment: .leading, spacing: 3) {
                Text(item.name).font(.body).fontWeight(.medium)
                HStack(spacing: 8) {
                    if !item.sku.isEmpty {
                        Text("SKU: \(item.sku)").font(.caption2).foregroundColor(.secondary)
                    }
                    Text(item.category).font(.caption2).padding(.horizontal, 5).padding(.vertical, 1)
                        .background(Color(.systemGray5)).cornerRadius(3)
                }
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text("\(item.quantity) units").font(.subheadline).fontWeight(.semibold)
                    .foregroundColor(item.isLowStock ? .red : .primary)
                Text(item.sellPrice, format: .currency(code: "USD"))
                    .font(.caption).foregroundColor(.secondary)
            }
        }.padding(.vertical, 4)
    }
}

struct AddInventoryItemView: View {
    @Environment(DataStore.self) var store
    @Environment(\.dismiss) var dismiss
    @State private var name = ""; @State private var sku = ""; @State private var quantity = ""
    @State private var costPrice = ""; @State private var sellPrice = ""; @State private var category = "General"
    @State private var lowStockThreshold = "5"

    var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty && Int(quantity) != nil &&
        Double(costPrice) != nil && Double(sellPrice) != nil
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Item Info") {
                    TextField("Item name", text: $name).textInputAutocapitalization(.words)
                    TextField("SKU (optional)", text: $sku).textInputAutocapitalization(.characters)
                }
                Section("Stock") {
                    HStack { Text("Quantity"); Spacer()
                        TextField("0", text: $quantity).keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing).frame(maxWidth: 100) }
                    HStack { Text("Low stock alert at"); Spacer()
                        TextField("5", text: $lowStockThreshold).keyboardType(.numberPad)
                            .multilineTextAlignment(.trailing).frame(maxWidth: 100) }
                }
                Section("Pricing") {
                    HStack { Text("Cost Price"); Spacer()
                        TextField("0.00", text: $costPrice).keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing).frame(maxWidth: 120) }
                    HStack { Text("Sell Price"); Spacer()
                        TextField("0.00", text: $sellPrice).keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing).frame(maxWidth: 120) }
                    if let cost = Double(costPrice), let sell = Double(sellPrice), sell > 0 {
                        HStack { Text("Margin").foregroundColor(.secondary); Spacer()
                            Text("\(((sell - cost) / sell * 100), specifier: "%.1f")%")
                                .foregroundColor(.green).fontWeight(.semibold) }
                    }
                }
                Section("Category") {
                    Picker("Category", selection: $category) {
                        ForEach(store.categories) { cat in Text(cat.name).tag(cat.name) }
                    }.pickerStyle(.menu)
                }
            }
            .navigationTitle("Add Item").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        store.addInventoryItem(InventoryItem(
                            name: name.trimmingCharacters(in: .whitespaces),
                            sku: sku.trimmingCharacters(in: .whitespaces),
                            quantity: Int(quantity) ?? 0, costPrice: Double(costPrice) ?? 0,
                            sellPrice: Double(sellPrice) ?? 0, category: category,
                            lowStockThreshold: Int(lowStockThreshold) ?? 5))
                        dismiss()
                    }.disabled(!isValid).fontWeight(.semibold)
                }
            }
        }
    }
}

struct InventoryDetailView: View {
    @Environment(DataStore.self) var store
    @Environment(\.dismiss) var dismiss
    let item: InventoryItem
    @State private var showDeleteConfirmation = false

    var body: some View {
        List {
            Section("Details") {
                LabeledContent("Name", value: item.name)
                if !item.sku.isEmpty { LabeledContent("SKU", value: item.sku) }
                LabeledContent("Category", value: item.category)
            }
            Section("Stock") {
                LabeledContent("Quantity", value: "\(item.quantity)")
                LabeledContent("Low Stock Threshold", value: "\(item.lowStockThreshold)")
                LabeledContent("Status") {
                    Text(item.isLowStock ? "Low Stock" : "In Stock")
                        .foregroundColor(item.isLowStock ? .red : .green).fontWeight(.medium)
                }
            }
            Section("Pricing") {
                LabeledContent("Cost", value: item.costPrice.formatted(.currency(code: "USD")))
                LabeledContent("Sell", value: item.sellPrice.formatted(.currency(code: "USD")))
                LabeledContent("Margin") {
                    Text("\(item.profitMargin, specifier: "%.1f")%")
                        .foregroundColor(.green).fontWeight(.semibold)
                }
                LabeledContent("Total Value") {
                    Text((Double(item.quantity) * item.sellPrice).formatted(.currency(code: "USD")))
                        .fontWeight(.semibold)
                }
            }
            Section {
                Button("Quick Restock (+10)") {
                    var updated = item; updated.quantity += 10; updated.lastRestocked = Date()
                    store.updateInventoryItem(updated)
                }
            }
            Section {
                Button(role: .destructive) {
                    showDeleteConfirmation = true
                } label: {
                    HStack {
                        Spacer()
                        Label("Delete Item", systemImage: "trash")
                        Spacer()
                    }
                }
            }
        }
        .navigationTitle(item.name).navigationBarTitleDisplayMode(.inline)
        .alert("Delete Item?", isPresented: $showDeleteConfirmation) {
            Button("Delete", role: .destructive) {
                if let idx = store.inventory.firstIndex(where: { $0.id == item.id }) {
                    store.deleteInventoryItems(at: IndexSet(integer: idx))
                    dismiss()
                }
            }
            Button("Cancel", role: .cancel) { }
        } message: {
            Text("Are you sure you want to delete \"\(item.name)\"? This cannot be undone.")
        }
    }
}
