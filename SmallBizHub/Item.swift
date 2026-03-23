//
//  Item.swift
//  SmallBizHub
//

import Foundation

// MARK: - Sale
struct Sale: Identifiable, Codable {
    let id: UUID
    var itemName: String
    var quantity: Int
    var unitPrice: Double
    var date: Date
    var category: String
    var notes: String

    var total: Double { Double(quantity) * unitPrice }

    init(id: UUID = UUID(), itemName: String, quantity: Int, unitPrice: Double,
         date: Date = Date(), category: String = "General", notes: String = "") {
        self.id = id; self.itemName = itemName; self.quantity = quantity
        self.unitPrice = unitPrice; self.date = date; self.category = category; self.notes = notes
    }
}

// MARK: - Inventory Item
struct InventoryItem: Identifiable, Codable {
    let id: UUID
    var name: String
    var sku: String
    var quantity: Int
    var costPrice: Double
    var sellPrice: Double
    var category: String
    var lowStockThreshold: Int
    var lastRestocked: Date

    var isLowStock: Bool { quantity <= lowStockThreshold }
    var profitMargin: Double {
        guard sellPrice > 0 else { return 0 }
        return ((sellPrice - costPrice) / sellPrice) * 100
    }

    init(id: UUID = UUID(), name: String, sku: String = "", quantity: Int,
         costPrice: Double, sellPrice: Double, category: String = "General",
         lowStockThreshold: Int = 5, lastRestocked: Date = Date()) {
        self.id = id; self.name = name; self.sku = sku; self.quantity = quantity
        self.costPrice = costPrice; self.sellPrice = sellPrice; self.category = category
        self.lowStockThreshold = lowStockThreshold; self.lastRestocked = lastRestocked
    }
}

// MARK: - Trend Data Point
struct TrendDataPoint: Identifiable, Codable {
    let id: UUID
    var date: Date
    var revenue: Double
    var unitsSold: Int
    var category: String

    init(id: UUID = UUID(), date: Date, revenue: Double, unitsSold: Int, category: String = "General") {
        self.id = id; self.date = date; self.revenue = revenue
        self.unitsSold = unitsSold; self.category = category
    }
}

// MARK: - Scanned Log Entry
struct ScannedLogEntry: Identifiable, Codable {
    let id: UUID
    var rawText: String
    var parsedItems: [ParsedLineItem]
    var dateScanned: Date
    var imageData: Data?

    init(id: UUID = UUID(), rawText: String, parsedItems: [ParsedLineItem] = [],
         dateScanned: Date = Date(), imageData: Data? = nil) {
        self.id = id; self.rawText = rawText; self.parsedItems = parsedItems
        self.dateScanned = dateScanned; self.imageData = imageData
    }
}

struct ParsedLineItem: Identifiable, Codable {
    let id: UUID
    var description: String
    var quantity: Int?
    var price: Double?
    var isConfirmed: Bool

    init(id: UUID = UUID(), description: String, quantity: Int? = nil,
         price: Double? = nil, isConfirmed: Bool = false) {
        self.id = id; self.description = description; self.quantity = quantity
        self.price = price; self.isConfirmed = isConfirmed
    }
}

// MARK: - Category
struct BusinessCategory: Identifiable, Codable, Hashable {
    let id: UUID
    var name: String
    var color: String

    init(id: UUID = UUID(), name: String, color: String = "#4A90D9") {
        self.id = id; self.name = name; self.color = color
    }
}

// MARK: - Dashboard Summary
struct DashboardSummary {
    var todayRevenue: Double
    var weekRevenue: Double
    var monthRevenue: Double
    var totalInventoryValue: Double
    var lowStockCount: Int
    var topSellingItem: String
    var salesTrend: Double
}

// MARK: - AI Insight
enum InsightType: String, Codable, CaseIterable {
    case salesSpike = "Sales Spike"
    case slowMover = "Slow Mover"
    case demandForecast = "Demand Forecast"
    case restockAlert = "Restock Alert"
    case pricingOpportunity = "Pricing Opportunity"
    case seasonalTrend = "Seasonal Trend"
    case marketTrend = "Market Trend"
    case anomaly = "Anomaly"
    case milestone = "Milestone"
}

enum InsightPriority: Int, Codable, Comparable {
    case low = 0, medium = 1, high = 2, critical = 3
    static func < (lhs: InsightPriority, rhs: InsightPriority) -> Bool { lhs.rawValue < rhs.rawValue }
}

struct AIInsight: Identifiable, Codable {
    let id: UUID
    var type: InsightType
    var title: String
    var detail: String
    var priority: InsightPriority
    var date: Date
    var relatedItemName: String?
    var actionLabel: String?
    var numericValue: Double?
    var percentChange: Double?

    init(id: UUID = UUID(), type: InsightType, title: String, detail: String,
         priority: InsightPriority = .medium, date: Date = Date(),
         relatedItemName: String? = nil, actionLabel: String? = nil,
         numericValue: Double? = nil, percentChange: Double? = nil) {
        self.id = id; self.type = type; self.title = title; self.detail = detail
        self.priority = priority; self.date = date; self.relatedItemName = relatedItemName
        self.actionLabel = actionLabel; self.numericValue = numericValue
        self.percentChange = percentChange
    }
}

// MARK: - Market Trend
struct MarketTrend: Identifiable, Codable {
    let id: UUID
    var name: String
    var category: String
    var trendScore: Double        // 0–100 popularity score
    var weeklyChange: Double      // percentage change
    var searchVolume: Int
    var region: String
    var date: Date

    init(id: UUID = UUID(), name: String, category: String, trendScore: Double,
         weeklyChange: Double, searchVolume: Int = 0, region: String = "US", date: Date = Date()) {
        self.id = id; self.name = name; self.category = category
        self.trendScore = trendScore; self.weeklyChange = weeklyChange
        self.searchVolume = searchVolume; self.region = region; self.date = date
    }
}

// MARK: - Demand Forecast
struct DemandForecast: Identifiable, Codable {
    let id: UUID
    var itemName: String
    var currentRate: Double       // units per day
    var predictedRate: Double     // predicted units per day
    var confidence: Double        // 0–1
    var daysUntilStockout: Int?
    var suggestedReorderQty: Int?

    init(id: UUID = UUID(), itemName: String, currentRate: Double, predictedRate: Double,
         confidence: Double, daysUntilStockout: Int? = nil, suggestedReorderQty: Int? = nil) {
        self.id = id; self.itemName = itemName; self.currentRate = currentRate
        self.predictedRate = predictedRate; self.confidence = confidence
        self.daysUntilStockout = daysUntilStockout; self.suggestedReorderQty = suggestedReorderQty
    }
}

// MARK: - Sales Velocity
struct SalesVelocity: Identifiable {
    let id = UUID()
    var itemName: String
    var unitsPerDay: Double
    var revenuePerDay: Double
    var trend: Double             // positive = accelerating, negative = decelerating
    var rank: Int
}
