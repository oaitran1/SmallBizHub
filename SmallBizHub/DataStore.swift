//
//  DataStore.swift
//  SmallBizHub
//

import Foundation
import SwiftUI
import Observation

@Observable
class DataStore {

    var sales: [Sale] = []
    var inventory: [InventoryItem] = []
    var scannedLogs: [ScannedLogEntry] = []
    var categories: [BusinessCategory] = []

    private let salesURL: URL
    private let inventoryURL: URL
    private let scannedLogsURL: URL
    private let categoriesURL: URL

    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        let appDir = docs.appendingPathComponent("SmallBizHub", isDirectory: true)
        try? FileManager.default.createDirectory(at: appDir, withIntermediateDirectories: true)

        salesURL = appDir.appendingPathComponent("sales.json")
        inventoryURL = appDir.appendingPathComponent("inventory.json")
        scannedLogsURL = appDir.appendingPathComponent("scanned_logs.json")
        categoriesURL = appDir.appendingPathComponent("categories.json")

        encoder.dateEncodingStrategy = .iso8601
        decoder.dateDecodingStrategy = .iso8601

        loadAll()
    }

    // MARK: - Persistence
    func loadAll() {
        sales = load(from: salesURL) ?? []
        inventory = load(from: inventoryURL) ?? []
        scannedLogs = load(from: scannedLogsURL) ?? []
        categories = load(from: categoriesURL) ?? Self.defaultCategories
        if categories.isEmpty { categories = Self.defaultCategories; saveCategories() }
    }

    private func load<T: Decodable>(from url: URL) -> T? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(T.self, from: data)
    }

    private func save<T: Encodable>(_ items: T, to url: URL) {
        guard let data = try? encoder.encode(items) else { return }
        try? data.write(to: url, options: .atomic)
    }

    private func saveSales()      { save(sales, to: salesURL) }
    private func saveInventory()   { save(inventory, to: inventoryURL) }
    private func saveScannedLogs() { save(scannedLogs, to: scannedLogsURL) }
    private func saveCategories()  { save(categories, to: categoriesURL) }

    // MARK: - Sales CRUD
    func addSale(_ sale: Sale) {
        sales.insert(sale, at: 0); saveSales()
        if let idx = inventory.firstIndex(where: { $0.name.lowercased() == sale.itemName.lowercased() }) {
            inventory[idx].quantity = max(0, inventory[idx].quantity - sale.quantity); saveInventory()
        }
    }
    func deleteSales(at offsets: IndexSet) { sales.remove(atOffsets: offsets); saveSales() }
    func updateSale(_ sale: Sale) {
        if let idx = sales.firstIndex(where: { $0.id == sale.id }) { sales[idx] = sale; saveSales() }
    }

    // MARK: - Inventory CRUD
    func addInventoryItem(_ item: InventoryItem) { inventory.insert(item, at: 0); saveInventory() }
    func deleteInventoryItems(at offsets: IndexSet) { inventory.remove(atOffsets: offsets); saveInventory() }
    func updateInventoryItem(_ item: InventoryItem) {
        if let idx = inventory.firstIndex(where: { $0.id == item.id }) { inventory[idx] = item; saveInventory() }
    }

    // MARK: - Scanned Logs
    func addScannedLog(_ log: ScannedLogEntry) { scannedLogs.insert(log, at: 0); saveScannedLogs() }
    func deleteScannedLogs(at offsets: IndexSet) { scannedLogs.remove(atOffsets: offsets); saveScannedLogs() }

    // MARK: - Categories
    func addCategory(_ category: BusinessCategory) { categories.append(category); saveCategories() }
    func deleteCategories(at offsets: IndexSet) { categories.remove(atOffsets: offsets); saveCategories() }

    // MARK: - Dashboard
    var dashboardSummary: DashboardSummary {
        let now = Date(); let calendar = Calendar.current
        let todaySales = sales.filter { calendar.isDateInToday($0.date) }
        let weekStart = calendar.date(byAdding: .day, value: -7, to: now)!
        let weekSales = sales.filter { $0.date >= weekStart }
        let monthStart = calendar.date(byAdding: .month, value: -1, to: now)!
        let monthSales = sales.filter { $0.date >= monthStart }

        let todayRevenue = todaySales.reduce(0) { $0 + $1.total }
        let weekRevenue = weekSales.reduce(0) { $0 + $1.total }
        let monthRevenue = monthSales.reduce(0) { $0 + $1.total }
        let totalInventoryValue = inventory.reduce(0) { $0 + (Double($1.quantity) * $1.sellPrice) }
        let lowStockCount = inventory.filter { $0.isLowStock }.count

        var itemCounts: [String: Int] = [:]
        for sale in monthSales { itemCounts[sale.itemName, default: 0] += sale.quantity }
        let topSelling = itemCounts.max(by: { $0.value < $1.value })?.key ?? "—"

        let prevWeekStart = calendar.date(byAdding: .day, value: -14, to: now)!
        let prevWeekSales = sales.filter { $0.date >= prevWeekStart && $0.date < weekStart }
        let prevWeekRevenue = prevWeekSales.reduce(0) { $0 + $1.total }
        let trend: Double = prevWeekRevenue > 0 ? ((weekRevenue - prevWeekRevenue) / prevWeekRevenue) * 100 : 0

        return DashboardSummary(todayRevenue: todayRevenue, weekRevenue: weekRevenue, monthRevenue: monthRevenue,
                                totalInventoryValue: totalInventoryValue, lowStockCount: lowStockCount,
                                topSellingItem: topSelling, salesTrend: trend)
    }

    // MARK: - Trends
    func revenueByDay(last days: Int = 30) -> [TrendDataPoint] {
        let calendar = Calendar.current; let now = Date()
        var results: [TrendDataPoint] = []
        for offset in (0..<days).reversed() {
            guard let date = calendar.date(byAdding: .day, value: -offset, to: now) else { continue }
            let daySales = sales.filter { calendar.isDate($0.date, inSameDayAs: date) }
            let revenue = daySales.reduce(0) { $0 + $1.total }
            let units = daySales.reduce(0) { $0 + $1.quantity }
            results.append(TrendDataPoint(date: date, revenue: revenue, unitsSold: units))
        }
        return results
    }

    func revenueByCategory(last days: Int = 30) -> [(category: String, revenue: Double)] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date())!
        let recentSales = sales.filter { $0.date >= cutoff }
        var map: [String: Double] = [:]
        for sale in recentSales { map[sale.category, default: 0] += sale.total }
        return map.sorted { $0.value > $1.value }.map { (category: $0.key, revenue: $0.value) }
    }

    func convertScannedItemsToSales(from log: ScannedLogEntry, category: String = "General") {
        for item in log.parsedItems where item.isConfirmed {
            addSale(Sale(itemName: item.description, quantity: item.quantity ?? 1,
                         unitPrice: item.price ?? 0, category: category))
        }
    }

    static let defaultCategories: [BusinessCategory] = [
        BusinessCategory(name: "General", color: "#8E8E93"),
        BusinessCategory(name: "Food & Beverage", color: "#FF9500"),
        BusinessCategory(name: "Electronics", color: "#007AFF"),
        BusinessCategory(name: "Clothing", color: "#AF52DE"),
        BusinessCategory(name: "Services", color: "#34C759"),
        BusinessCategory(name: "Health & Beauty", color: "#FF2D55"),
    ]
}
