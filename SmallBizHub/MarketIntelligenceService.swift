//
//  MarketIntelligenceService.swift
//  SmallBizHub
//
//  Market intelligence — trending products & categories from external sources.
//  Currently uses curated demo data. Swap in real API calls (Google Trends,
//  Amazon Product Advertising API, etc.) when you're ready to ship.
//

import Foundation
import Observation

@Observable
class MarketIntelligenceService {

    var trends: [MarketTrend] = []
    var lastUpdated: Date? = nil
    var isLoading = false

    // MARK: - Fetch Trends
    // In production, replace this with real API calls.
    func fetchTrends() {
        isLoading = true
        // Simulate network delay for realistic UX
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.8) { [self] in
            trends = Self.generateCurrentTrends()
            lastUpdated = Date()
            isLoading = false
        }
    }

    // MARK: - Compare user's sales to market
    func marketAlignment(userCategories: [(category: String, revenue: Double)]) -> [MarketAlignmentItem] {
        var results: [MarketAlignmentItem] = []
        let trendMap = Dictionary(grouping: trends, by: { $0.category })

        for (cat, revenue) in userCategories {
            let matchingTrends = trendMap[cat] ?? []
            let avgTrendScore = matchingTrends.isEmpty ? 0 : matchingTrends.reduce(0) { $0 + $1.trendScore } / Double(matchingTrends.count)
            let topProduct = matchingTrends.max(by: { $0.trendScore < $1.trendScore })

            results.append(MarketAlignmentItem(
                category: cat, userRevenue: revenue,
                marketTrendScore: avgTrendScore,
                alignment: alignmentLevel(userRevenue: revenue, trendScore: avgTrendScore),
                topMarketProduct: topProduct?.name,
                recommendation: generateRecommendation(category: cat, trendScore: avgTrendScore, revenue: revenue)
            ))
        }
        return results.sorted { $0.marketTrendScore > $1.marketTrendScore }
    }

    private func alignmentLevel(userRevenue: Double, trendScore: Double) -> String {
        if trendScore >= 70 && userRevenue > 0 { return "Well Aligned" }
        if trendScore >= 70 && userRevenue == 0 { return "Opportunity" }
        if trendScore < 30 && userRevenue > 0 { return "Niche Play" }
        return "Moderate"
    }

    private func generateRecommendation(category: String, trendScore: Double, revenue: Double) -> String {
        if trendScore >= 80 && revenue == 0 {
            return "\(category) is trending nationally. Consider adding products in this space."
        } else if trendScore >= 70 && revenue > 0 {
            return "You're riding a hot market. Consider expanding your \(category) lineup."
        } else if trendScore < 30 && revenue > 0 {
            return "\(category) is cooling off in the broader market. Focus on your loyal customers."
        } else if trendScore >= 50 {
            return "\(category) has steady market demand. Good category to maintain."
        }
        return "Monitor this category for shifts in demand."
    }

    // MARK: - Demo Data Generator
    // Produces realistic trending products. In production, this comes from APIs.
    private static func generateCurrentTrends() -> [MarketTrend] {
        let month = Calendar.current.component(.month, from: Date())

        var base: [(String, String, Double, Double, Int)] = [
            // (name, category, trendScore, weeklyChange, searchVolume)
            ("Wireless Earbuds", "Electronics", 92, 12.5, 185000),
            ("Phone Cases", "Electronics", 78, 5.2, 142000),
            ("Portable Chargers", "Electronics", 71, -2.1, 98000),
            ("Smart Watches", "Electronics", 85, 8.7, 167000),

            ("Protein Bars", "Food & Beverage", 88, 15.3, 122000),
            ("Energy Drinks", "Food & Beverage", 82, 6.8, 210000),
            ("Organic Snacks", "Food & Beverage", 75, 11.2, 89000),
            ("Cold Brew Coffee", "Food & Beverage", 69, 3.4, 76000),

            ("Graphic Tees", "Clothing", 74, 4.1, 134000),
            ("Athletic Wear", "Clothing", 86, 9.6, 178000),
            ("Sustainable Fashion", "Clothing", 79, 18.2, 67000),

            ("Skincare Sets", "Health & Beauty", 91, 14.8, 156000),
            ("Hair Accessories", "Health & Beauty", 68, 2.3, 94000),
            ("Sunscreen", "Health & Beauty", 62, -1.5, 71000),

            ("Candles", "General", 73, 7.6, 88000),
            ("Stickers & Decals", "General", 81, 22.4, 62000),
            ("Custom Mugs", "General", 66, 1.9, 54000),

            ("Tutoring", "Services", 77, 13.1, 45000),
            ("Pet Grooming", "Services", 72, 5.8, 38000),
            ("Cleaning Services", "Services", 64, 2.2, 51000),
        ]

        // Seasonal adjustments
        switch month {
        case 11, 12: // Holiday season
            base.append(("Gift Baskets", "General", 95, 35.0, 220000))
            base.append(("Holiday Decorations", "General", 93, 42.0, 195000))
            for i in base.indices { base[i].2 = min(100, base[i].2 + 5) }
        case 6, 7, 8: // Summer
            base.append(("Sunglasses", "Clothing", 90, 25.0, 160000))
            base.append(("Ice Cream", "Food & Beverage", 94, 30.0, 180000))
            if let idx = base.firstIndex(where: { $0.0 == "Sunscreen" }) {
                base[idx].2 = 89; base[idx].3 = 28.0
            }
        case 1, 2: // New year / fitness
            base.append(("Fitness Equipment", "General", 91, 28.0, 175000))
            if let idx = base.firstIndex(where: { $0.0 == "Athletic Wear" }) {
                base[idx].2 = 94; base[idx].3 = 20.0
            }
        default: break
        }

        // Add slight randomness for realism
        return base.map { item in
            let jitter = Double.random(in: -3...3)
            return MarketTrend(
                name: item.0, category: item.1,
                trendScore: max(0, min(100, item.2 + jitter)),
                weeklyChange: item.3 + Double.random(in: -1...1),
                searchVolume: item.4 + Int.random(in: -5000...5000))
        }.sorted { $0.trendScore > $1.trendScore }
    }
}

// MARK: - Market Alignment Model
struct MarketAlignmentItem: Identifiable {
    let id = UUID()
    var category: String
    var userRevenue: Double
    var marketTrendScore: Double
    var alignment: String
    var topMarketProduct: String?
    var recommendation: String
}
