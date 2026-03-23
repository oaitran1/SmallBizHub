//
//  AIAnalyticsEngine.swift
//  SmallBizHub
//
//  On-device ML analytics: sales forecasting, anomaly detection,
//  demand prediction, velocity ranking, and actionable insights.
//

import Foundation

struct AIAnalyticsEngine {

    // MARK: - Generate All Insights
    static func generateInsights(sales: [Sale], inventory: [InventoryItem]) -> [AIInsight] {
        var insights: [AIInsight] = []
        insights.append(contentsOf: detectSalesSpikes(sales: sales))
        insights.append(contentsOf: detectSlowMovers(sales: sales, inventory: inventory))
        insights.append(contentsOf: restockAlerts(sales: sales, inventory: inventory))
        insights.append(contentsOf: pricingOpportunities(sales: sales, inventory: inventory))
        insights.append(contentsOf: detectAnomalies(sales: sales))
        insights.append(contentsOf: milestoneInsights(sales: sales))
        insights.append(contentsOf: seasonalInsights(sales: sales))
        return insights.sorted { $0.priority > $1.priority }
    }

    // MARK: - Sales Spikes
    static func detectSalesSpikes(sales: [Sale]) -> [AIInsight] {
        let calendar = Calendar.current
        let now = Date()
        guard let weekAgo = calendar.date(byAdding: .day, value: -7, to: now),
              let twoWeeksAgo = calendar.date(byAdding: .day, value: -14, to: now) else { return [] }

        let thisWeek = sales.filter { $0.date >= weekAgo }
        let lastWeek = sales.filter { $0.date >= twoWeeksAgo && $0.date < weekAgo }

        var thisWeekItems: [String: Int] = [:]
        for s in thisWeek { thisWeekItems[s.itemName, default: 0] += s.quantity }
        var lastWeekItems: [String: Int] = [:]
        for s in lastWeek { lastWeekItems[s.itemName, default: 0] += s.quantity }

        var insights: [AIInsight] = []
        for (item, qty) in thisWeekItems {
            let prev = lastWeekItems[item] ?? 0
            guard prev > 0 else { continue }
            let change = Double(qty - prev) / Double(prev) * 100
            if change >= 50 {
                insights.append(AIInsight(
                    type: .salesSpike, title: "\(item) is surging!",
                    detail: "Sales jumped \(Int(change))% this week (\(qty) units vs \(prev) last week). Consider increasing stock.",
                    priority: change >= 100 ? .high : .medium,
                    relatedItemName: item, actionLabel: "View in Inventory",
                    numericValue: Double(qty), percentChange: change))
            }
        }
        return insights
    }

    // MARK: - Slow Movers
    static func detectSlowMovers(sales: [Sale], inventory: [InventoryItem]) -> [AIInsight] {
        let calendar = Calendar.current
        guard let monthAgo = calendar.date(byAdding: .day, value: -30, to: Date()) else { return [] }
        let recentSales = sales.filter { $0.date >= monthAgo }

        var soldItems: Set<String> = []
        for s in recentSales { soldItems.insert(s.itemName.lowercased()) }

        var insights: [AIInsight] = []
        for item in inventory where item.quantity > 0 {
            if !soldItems.contains(item.name.lowercased()) {
                let value = Double(item.quantity) * item.sellPrice
                insights.append(AIInsight(
                    type: .slowMover, title: "\(item.name) hasn't sold in 30 days",
                    detail: "You have \(item.quantity) units ($\(String(format: "%.0f", value)) value) sitting idle. Consider a discount or promotion to move this stock.",
                    priority: value > 500 ? .high : .medium,
                    relatedItemName: item.name, actionLabel: "Adjust Pricing",
                    numericValue: value))
            }
        }
        return insights
    }

    // MARK: - Restock Alerts (Predictive)
    static func restockAlerts(sales: [Sale], inventory: [InventoryItem]) -> [AIInsight] {
        let forecasts = demandForecasts(sales: sales, inventory: inventory)
        var insights: [AIInsight] = []

        for forecast in forecasts {
            if let days = forecast.daysUntilStockout, days <= 14 {
                let priority: InsightPriority = days <= 3 ? .critical : days <= 7 ? .high : .medium
                insights.append(AIInsight(
                    type: .restockAlert,
                    title: days <= 3 ? "\(forecast.itemName) will run out in \(days) days!" : "Restock \(forecast.itemName) soon",
                    detail: "Selling ~\(String(format: "%.1f", forecast.currentRate)) units/day. At this rate, you'll be out of stock in \(days) days. Suggested reorder: \(forecast.suggestedReorderQty ?? 0) units.",
                    priority: priority,
                    relatedItemName: forecast.itemName, actionLabel: "Restock Now",
                    numericValue: Double(days)))
            }
        }
        return insights
    }

    // MARK: - Pricing Opportunities
    static func pricingOpportunities(sales: [Sale], inventory: [InventoryItem]) -> [AIInsight] {
        let calendar = Calendar.current
        guard let twoWeeksAgo = calendar.date(byAdding: .day, value: -14, to: Date()) else { return [] }
        let recentSales = sales.filter { $0.date >= twoWeeksAgo }

        var itemRevenue: [String: Double] = [:]
        var itemQty: [String: Int] = [:]
        for s in recentSales {
            itemRevenue[s.itemName, default: 0] += s.total
            itemQty[s.itemName, default: 0] += s.quantity
        }

        var insights: [AIInsight] = []
        for item in inventory {
            guard let qty = itemQty[item.name], qty > 0 else { continue }
            // High demand + high margin = opportunity to optimize
            let dailyRate = Double(qty) / 14.0
            if dailyRate >= 2.0 && item.profitMargin < 20 {
                insights.append(AIInsight(
                    type: .pricingOpportunity,
                    title: "\(item.name) — low margin, high demand",
                    detail: "Selling \(String(format: "%.1f", dailyRate)) units/day but only \(String(format: "%.0f", item.profitMargin))% margin. A small price increase could boost profits without hurting volume.",
                    priority: .medium, relatedItemName: item.name,
                    actionLabel: "Review Pricing", percentChange: item.profitMargin))
            }
            // Very high margin items selling well — call them out as stars
            if dailyRate >= 1.0 && item.profitMargin >= 50 {
                insights.append(AIInsight(
                    type: .pricingOpportunity,
                    title: "\(item.name) is a star performer",
                    detail: "\(String(format: "%.0f", item.profitMargin))% margin with \(String(format: "%.1f", dailyRate)) daily sales. This is one of your most profitable items — consider featuring it prominently.",
                    priority: .medium, relatedItemName: item.name,
                    numericValue: item.profitMargin))
            }
        }
        return insights
    }

    // MARK: - Anomaly Detection
    static func detectAnomalies(sales: [Sale]) -> [AIInsight] {
        let calendar = Calendar.current
        guard let monthAgo = calendar.date(byAdding: .day, value: -30, to: Date()) else { return [] }
        let recentSales = sales.filter { $0.date >= monthAgo }
        guard recentSales.count >= 7 else { return [] }

        // Calculate daily revenue
        var dailyRevenue: [String: Double] = [:]
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        for s in recentSales { dailyRevenue[formatter.string(from: s.date), default: 0] += s.total }

        let values = Array(dailyRevenue.values)
        guard values.count >= 7 else { return [] }
        let mean = values.reduce(0, +) / Double(values.count)
        let variance = values.reduce(0) { $0 + ($1 - mean) * ($1 - mean) } / Double(values.count)
        let stdDev = sqrt(variance)
        guard stdDev > 0 else { return [] }

        var insights: [AIInsight] = []

        // Check if today or yesterday had an anomalous value
        let today = formatter.string(from: Date())
        let yesterday = formatter.string(from: calendar.date(byAdding: .day, value: -1, to: Date()) ?? Date())

        for day in [today, yesterday] {
            if let rev = dailyRevenue[day] {
                let zScore = (rev - mean) / stdDev
                if zScore > 2.0 {
                    insights.append(AIInsight(
                        type: .anomaly, title: "Unusually high revenue day!",
                        detail: "$\(String(format: "%.0f", rev)) vs your $\(String(format: "%.0f", mean)) daily average. That's \(String(format: "%.1f", zScore))x above normal. Great day!",
                        priority: .medium, numericValue: rev, percentChange: ((rev - mean) / mean) * 100))
                } else if zScore < -1.5 {
                    insights.append(AIInsight(
                        type: .anomaly, title: "Revenue dip detected",
                        detail: "$\(String(format: "%.0f", rev)) is well below your $\(String(format: "%.0f", mean)) daily average. Check if anything disrupted sales.",
                        priority: .low, numericValue: rev, percentChange: ((rev - mean) / mean) * 100))
                }
            }
        }
        return insights
    }

    // MARK: - Milestone Insights
    static func milestoneInsights(sales: [Sale]) -> [AIInsight] {
        var insights: [AIInsight] = []
        let totalRevenue = sales.reduce(0) { $0 + $1.total }
        let milestones: [(Double, String)] = [
            (100, "First $100!"), (500, "$500 revenue!"), (1000, "$1K milestone!"),
            (5000, "$5K milestone!"), (10000, "$10K milestone!"), (50000, "$50K revenue!"),
            (100000, "Six figures! $100K!")
        ]
        for (amount, label) in milestones {
            if totalRevenue >= amount && totalRevenue < amount * 2 {
                insights.append(AIInsight(
                    type: .milestone, title: label,
                    detail: "You've reached $\(String(format: "%.0f", totalRevenue)) in total revenue. Keep up the momentum!",
                    priority: .low, numericValue: totalRevenue))
                break
            }
        }

        let totalSales = sales.count
        if totalSales == 10 || totalSales == 50 || totalSales == 100 || totalSales == 500 {
            insights.append(AIInsight(
                type: .milestone, title: "\(totalSales) sales recorded!",
                detail: "You've logged \(totalSales) transactions. Your data is getting richer for better predictions.",
                priority: .low, numericValue: Double(totalSales)))
        }
        return insights
    }

    // MARK: - Seasonal Insights
    static func seasonalInsights(sales: [Sale]) -> [AIInsight] {
        guard sales.count >= 14 else { return [] }
        let calendar = Calendar.current
        var insights: [AIInsight] = []

        // Weekend vs weekday comparison
        let now = Date()
        guard let monthAgo = calendar.date(byAdding: .day, value: -30, to: now) else { return [] }
        let recentSales = sales.filter { $0.date >= monthAgo }

        var weekdayRevenue: Double = 0; var weekdayDays: Set<Int> = []
        var weekendRevenue: Double = 0; var weekendDays: Set<Int> = []

        for sale in recentSales {
            let weekday = calendar.component(.weekday, from: sale.date)
            let dayOfYear = calendar.ordinality(of: .day, in: .year, for: sale.date) ?? 0
            if weekday == 1 || weekday == 7 {
                weekendRevenue += sale.total; weekendDays.insert(dayOfYear)
            } else {
                weekdayRevenue += sale.total; weekdayDays.insert(dayOfYear)
            }
        }

        let avgWeekday = weekdayDays.isEmpty ? 0 : weekdayRevenue / Double(weekdayDays.count)
        let avgWeekend = weekendDays.isEmpty ? 0 : weekendRevenue / Double(weekendDays.count)

        if avgWeekend > 0 && avgWeekday > 0 {
            if avgWeekend > avgWeekday * 1.3 {
                insights.append(AIInsight(
                    type: .seasonalTrend, title: "Weekends are your peak!",
                    detail: "Weekend avg: $\(String(format: "%.0f", avgWeekend))/day vs weekday avg: $\(String(format: "%.0f", avgWeekday))/day. Consider weekend promotions to maximize this trend.",
                    priority: .low, percentChange: ((avgWeekend - avgWeekday) / avgWeekday) * 100))
            } else if avgWeekday > avgWeekend * 1.3 {
                insights.append(AIInsight(
                    type: .seasonalTrend, title: "Weekdays drive your sales",
                    detail: "Weekday avg: $\(String(format: "%.0f", avgWeekday))/day vs weekend avg: $\(String(format: "%.0f", avgWeekend))/day. Your business peaks on work days.",
                    priority: .low, percentChange: ((avgWeekday - avgWeekend) / avgWeekend) * 100))
            }
        }
        return insights
    }

    // MARK: - Demand Forecasts
    static func demandForecasts(sales: [Sale], inventory: [InventoryItem]) -> [DemandForecast] {
        let calendar = Calendar.current
        guard let twoWeeksAgo = calendar.date(byAdding: .day, value: -14, to: Date()),
              let oneWeekAgo = calendar.date(byAdding: .day, value: -7, to: Date()) else { return [] }

        let week1Sales = sales.filter { $0.date >= twoWeeksAgo && $0.date < oneWeekAgo }
        let week2Sales = sales.filter { $0.date >= oneWeekAgo }

        var forecasts: [DemandForecast] = []
        for item in inventory {
            let w1 = week1Sales.filter { $0.itemName.lowercased() == item.name.lowercased() }
                .reduce(0) { $0 + $1.quantity }
            let w2 = week2Sales.filter { $0.itemName.lowercased() == item.name.lowercased() }
                .reduce(0) { $0 + $1.quantity }

            let currentRate = Double(w2) / 7.0
            let prevRate = Double(w1) / 7.0

            // Simple exponential smoothing for prediction
            let alpha = 0.7  // weight toward recent data
            let predictedRate = alpha * currentRate + (1 - alpha) * prevRate
            let confidence = min(1.0, Double(w1 + w2) / 20.0)  // more data = more confidence

            var daysUntilStockout: Int? = nil
            if predictedRate > 0 {
                daysUntilStockout = Int(Double(item.quantity) / predictedRate)
            }

            let suggestedReorder = predictedRate > 0 ? Int(ceil(predictedRate * 14)) : nil  // 2 weeks supply

            if currentRate > 0 || item.quantity > 0 {
                forecasts.append(DemandForecast(
                    itemName: item.name, currentRate: currentRate, predictedRate: predictedRate,
                    confidence: confidence, daysUntilStockout: daysUntilStockout,
                    suggestedReorderQty: suggestedReorder))
            }
        }
        return forecasts.sorted { ($0.predictedRate) > ($1.predictedRate) }
    }

    // MARK: - Sales Velocity Rankings
    static func salesVelocity(sales: [Sale], days: Int = 14) -> [SalesVelocity] {
        let calendar = Calendar.current
        guard let cutoff = calendar.date(byAdding: .day, value: -days, to: Date()),
              let midpoint = calendar.date(byAdding: .day, value: -(days / 2), to: Date()) else { return [] }

        let recentSales = sales.filter { $0.date >= cutoff }
        let firstHalf = recentSales.filter { $0.date < midpoint }
        let secondHalf = recentSales.filter { $0.date >= midpoint }

        var itemUnits: [String: Int] = [:]
        var itemRevenue: [String: Double] = [:]
        for s in recentSales {
            itemUnits[s.itemName, default: 0] += s.quantity
            itemRevenue[s.itemName, default: 0] += s.total
        }

        var firstHalfUnits: [String: Int] = [:]
        var secondHalfUnits: [String: Int] = [:]
        for s in firstHalf { firstHalfUnits[s.itemName, default: 0] += s.quantity }
        for s in secondHalf { secondHalfUnits[s.itemName, default: 0] += s.quantity }

        let period = Double(days)
        var velocities: [SalesVelocity] = []
        for (item, units) in itemUnits {
            let unitsPerDay = Double(units) / period
            let revenuePerDay = (itemRevenue[item] ?? 0) / period
            let first = Double(firstHalfUnits[item] ?? 0)
            let second = Double(secondHalfUnits[item] ?? 0)
            let trend = first > 0 ? ((second - first) / first) * 100 : (second > 0 ? 100 : 0)
            velocities.append(SalesVelocity(
                itemName: item, unitsPerDay: unitsPerDay,
                revenuePerDay: revenuePerDay, trend: trend, rank: 0))
        }

        velocities.sort { $0.revenuePerDay > $1.revenuePerDay }
        for i in velocities.indices { velocities[i].rank = i + 1 }
        return velocities
    }
}
