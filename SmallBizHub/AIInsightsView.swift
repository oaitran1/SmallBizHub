//
//  AIInsightsView.swift
//  SmallBizHub
//
//  Full AI Insights tab: smart insights, demand forecasts,
//  sales velocity, market trends, and market alignment.
//

import SwiftUI
import Charts

struct AIInsightsView: View {
    @Environment(DataStore.self) var store
    @State private var marketService = MarketIntelligenceService()
    @State private var selectedSection: AISection = .insights
    @State private var insights: [AIInsight] = []
    @State private var hasLoaded = false

    enum AISection: String, CaseIterable {
        case insights = "Smart Insights"
        case forecast = "Forecasts"
        case velocity = "Velocity"
        case market = "Market"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Section", selection: $selectedSection) {
                    ForEach(AISection.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).padding()

                ScrollView {
                    VStack(spacing: 16) {
                        switch selectedSection {
                        case .insights:
                            SmartInsightsSection(insights: insights)
                        case .forecast:
                            DemandForecastSection(
                                forecasts: AIAnalyticsEngine.demandForecasts(
                                    sales: store.sales, inventory: store.inventory))
                        case .velocity:
                            SalesVelocitySection(
                                velocities: AIAnalyticsEngine.salesVelocity(sales: store.sales))
                        case .market:
                            MarketTrendsSection(
                                service: marketService,
                                userCategories: store.revenueByCategory(last: 30))
                        }
                    }.padding()
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("AI Insights")
            .onAppear {
                if !hasLoaded {
                    insights = AIAnalyticsEngine.generateInsights(
                        sales: store.sales, inventory: store.inventory)
                    marketService.fetchTrends()
                    hasLoaded = true
                }
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        insights = AIAnalyticsEngine.generateInsights(
                            sales: store.sales, inventory: store.inventory)
                        marketService.fetchTrends()
                    } label: {
                        Image(systemName: "arrow.clockwise.circle.fill").font(.title3)
                    }
                }
            }
        }
    }
}

// MARK: - Smart Insights Section
struct SmartInsightsSection: View {
    let insights: [AIInsight]

    var body: some View {
        if insights.isEmpty {
            VStack(spacing: 16) {
                Image(systemName: "brain.head.profile")
                    .font(.system(size: 48)).foregroundColor(.secondary)
                Text("Not Enough Data Yet").font(.title3).fontWeight(.semibold)
                Text("Add more sales and inventory items to unlock AI-powered insights. The engine needs at least a week of data to start finding patterns.")
                    .font(.subheadline).foregroundColor(.secondary)
                    .multilineTextAlignment(.center)
            }.padding(.vertical, 40)
        } else {
            ForEach(insights) { insight in
                InsightCard(insight: insight)
            }
        }
    }
}

struct InsightCard: View {
    let insight: AIInsight

    var iconName: String {
        switch insight.type {
        case .salesSpike: return "arrow.up.right.circle.fill"
        case .slowMover: return "tortoise.fill"
        case .demandForecast: return "chart.line.uptrend.xyaxis.circle.fill"
        case .restockAlert: return "exclamationmark.triangle.fill"
        case .pricingOpportunity: return "dollarsign.circle.fill"
        case .seasonalTrend: return "calendar.circle.fill"
        case .marketTrend: return "globe.americas.fill"
        case .anomaly: return "waveform.path.ecg"
        case .milestone: return "star.circle.fill"
        }
    }

    var iconColor: Color {
        switch insight.priority {
        case .critical: return .red
        case .high: return .orange
        case .medium: return Color(hex: "#4A90D9")
        case .low: return .green
        }
    }

    var priorityLabel: String {
        switch insight.priority {
        case .critical: return "URGENT"
        case .high: return "HIGH"
        case .medium: return "INSIGHT"
        case .low: return "INFO"
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 10) {
                Image(systemName: iconName).font(.title2).foregroundColor(iconColor)
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(priorityLabel).font(.caption2).fontWeight(.bold)
                            .foregroundColor(iconColor)
                            .padding(.horizontal, 6).padding(.vertical, 2)
                            .background(iconColor.opacity(0.12)).cornerRadius(4)
                        Text(insight.type.rawValue).font(.caption2).foregroundColor(.secondary)
                    }
                    Text(insight.title).font(.headline)
                }
                Spacer()
                if let pct = insight.percentChange {
                    Text("\(pct >= 0 ? "+" : "")\(Int(pct))%")
                        .font(.subheadline).fontWeight(.bold)
                        .foregroundColor(pct >= 0 ? .green : .red)
                }
            }
            Text(insight.detail).font(.subheadline).foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let action = insight.actionLabel {
                HStack {
                    Spacer()
                    Text(action).font(.caption).fontWeight(.semibold)
                        .foregroundColor(Color(hex: "#4A90D9"))
                }
            }
        }
        .padding().background(Color(.systemBackground)).cornerRadius(16)
        .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
    }
}

// MARK: - Demand Forecast Section
struct DemandForecastSection: View {
    let forecasts: [DemandForecast]

    var body: some View {
        if forecasts.isEmpty {
            EmptyAIView(icon: "chart.line.uptrend.xyaxis", title: "No Forecasts Yet",
                        message: "Add inventory items and record sales to generate demand forecasts.")
        } else {
            ForEach(forecasts) { forecast in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(forecast.itemName).font(.headline)
                        Spacer()
                        ConfidenceBadge(confidence: forecast.confidence)
                    }

                    HStack(spacing: 20) {
                        ForecastStat(label: "Current", value: String(format: "%.1f", forecast.currentRate), unit: "/day")
                        ForecastStat(label: "Predicted", value: String(format: "%.1f", forecast.predictedRate), unit: "/day")
                        if let days = forecast.daysUntilStockout {
                            ForecastStat(label: "Stockout In",
                                         value: "\(days)",
                                         unit: days == 1 ? "day" : "days",
                                         isAlert: days <= 7)
                        }
                    }

                    // Visual bar
                    if forecast.predictedRate > 0 || forecast.currentRate > 0 {
                        let maxRate = max(forecast.predictedRate, forecast.currentRate)
                        VStack(spacing: 6) {
                            ForecastBar(label: "Now", value: forecast.currentRate, max: maxRate, color: Color(hex: "#4A90D9"))
                            ForecastBar(label: "Predicted", value: forecast.predictedRate, max: maxRate,
                                        color: forecast.predictedRate > forecast.currentRate ? .green : .orange)
                        }
                    }

                    if let reorder = forecast.suggestedReorderQty, reorder > 0 {
                        HStack {
                            Image(systemName: "shippingbox.fill").foregroundColor(.orange).font(.caption)
                            Text("Suggested reorder: \(reorder) units (2-week supply)")
                                .font(.caption).foregroundColor(.secondary)
                        }
                    }
                }
                .padding().background(Color(.systemBackground)).cornerRadius(16)
                .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
            }
        }
    }
}

struct ForecastStat: View {
    let label: String; let value: String; let unit: String; var isAlert: Bool = false
    var body: some View {
        VStack(spacing: 2) {
            Text(value).font(.title3).fontWeight(.bold)
                .foregroundColor(isAlert ? .red : .primary)
            Text("\(unit)").font(.caption2).foregroundColor(.secondary)
            Text(label).font(.caption2).foregroundColor(.secondary)
        }.frame(maxWidth: .infinity)
    }
}

struct ForecastBar: View {
    let label: String; let value: Double; let max: Double; let color: Color
    var body: some View {
        HStack(spacing: 8) {
            Text(label).font(.caption2).frame(width: 55, alignment: .trailing).foregroundColor(.secondary)
            GeometryReader { geo in
                RoundedRectangle(cornerRadius: 4).fill(color.opacity(0.15)).frame(width: geo.size.width)
                    .overlay(alignment: .leading) {
                        RoundedRectangle(cornerRadius: 4).fill(color)
                            .frame(width: max > 0 ? geo.size.width * (value / max) : 0)
                    }
            }.frame(height: 10)
            Text(String(format: "%.1f", value)).font(.caption2).fontWeight(.medium).frame(width: 30)
        }
    }
}

struct ConfidenceBadge: View {
    let confidence: Double
    var label: String { confidence >= 0.7 ? "High" : confidence >= 0.4 ? "Medium" : "Low" }
    var color: Color { confidence >= 0.7 ? .green : confidence >= 0.4 ? .orange : .red }
    var body: some View {
        Text("\(label) confidence")
            .font(.caption2).fontWeight(.medium).foregroundColor(color)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(color.opacity(0.12)).cornerRadius(8)
    }
}

// MARK: - Sales Velocity Section
struct SalesVelocitySection: View {
    let velocities: [SalesVelocity]

    var body: some View {
        if velocities.isEmpty {
            EmptyAIView(icon: "gauge.with.dots.needle.67percent", title: "No Velocity Data",
                        message: "Record sales over a few days to see which products are selling fastest.")
        } else {
            VStack(alignment: .leading, spacing: 12) {
                Text("Product Velocity Rankings").font(.headline)
                Text("Last 14 days — ranked by revenue per day").font(.caption).foregroundColor(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            ForEach(velocities.prefix(10)) { item in
                HStack(spacing: 12) {
                    ZStack {
                        Circle().fill(item.rank <= 3 ? Color(hex: "#FFD700").opacity(0.2) : Color(.systemGray5))
                            .frame(width: 36, height: 36)
                        Text("#\(item.rank)").font(.caption).fontWeight(.bold)
                            .foregroundColor(item.rank <= 3 ? Color(hex: "#B8860B") : .secondary)
                    }
                    VStack(alignment: .leading, spacing: 3) {
                        Text(item.itemName).font(.subheadline).fontWeight(.medium)
                        HStack(spacing: 12) {
                            Label(String(format: "%.1f units/day", item.unitsPerDay),
                                  systemImage: "cube.fill").font(.caption2).foregroundColor(.secondary)
                            Label(String(format: "$%.0f/day", item.revenuePerDay),
                                  systemImage: "dollarsign.circle").font(.caption2).foregroundColor(.secondary)
                        }
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        HStack(spacing: 2) {
                            Image(systemName: item.trend >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.caption2)
                            Text("\(item.trend >= 0 ? "+" : "")\(Int(item.trend))%")
                                .font(.caption).fontWeight(.semibold)
                        }.foregroundColor(item.trend >= 0 ? .green : .red)
                        Text("trend").font(.caption2).foregroundColor(.secondary)
                    }
                }
                .padding().background(Color(.systemBackground)).cornerRadius(12)
                .shadow(color: .black.opacity(0.03), radius: 4, y: 2)
            }
        }
    }
}

// MARK: - Market Trends Section
struct MarketTrendsSection: View {
    var service: MarketIntelligenceService
    let userCategories: [(category: String, revenue: Double)]
    @State private var selectedMarketTab: MarketTab = .trending

    enum MarketTab: String, CaseIterable {
        case trending = "Trending Now"
        case alignment = "Your Fit"
    }

    var body: some View {
        VStack(spacing: 16) {
            Picker("Market View", selection: $selectedMarketTab) {
                ForEach(MarketTab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }.pickerStyle(.segmented)

            if service.isLoading {
                ProgressView("Fetching market intelligence...")
                    .padding(.vertical, 40)
            } else {
                switch selectedMarketTab {
                case .trending:
                    TrendingProductsView(trends: service.trends)
                case .alignment:
                    MarketAlignmentView(
                        alignments: service.marketAlignment(userCategories: userCategories))
                }
            }

            if let updated = service.lastUpdated {
                Text("Last updated: \(updated, style: .relative) ago")
                    .font(.caption2).foregroundColor(.secondary)
            }
        }
    }
}

struct TrendingProductsView: View {
    let trends: [MarketTrend]
    let colors: [Color] = [Color(hex: "#FF2D55"), Color(hex: "#FF9500"), Color(hex: "#4A90D9"),
                           Color(hex: "#34C759"), Color(hex: "#AF52DE"), Color(hex: "#5AC8FA")]

    var body: some View {
        if trends.isEmpty {
            EmptyAIView(icon: "globe", title: "No Market Data",
                        message: "Tap refresh to fetch the latest market trends.")
        } else {
            // Top 5 trending chart
            VStack(alignment: .leading, spacing: 12) {
                Text("Hot Right Now").font(.headline)
                Chart(Array(trends.prefix(8).enumerated()), id: \.element.id) { index, trend in
                    BarMark(
                        x: .value("Score", trend.trendScore),
                        y: .value("Product", trend.name)
                    )
                    .foregroundStyle(colors[index % colors.count])
                    .annotation(position: .trailing) {
                        Text(String(format: "%.0f", trend.trendScore))
                            .font(.caption2).foregroundColor(.secondary)
                    }
                }
                .chartYAxis { AxisMarks { _ in AxisValueLabel().font(.caption) } }
                .frame(height: CGFloat(min(trends.count, 8)) * 36)
            }
            .padding().background(Color(.systemBackground)).cornerRadius(16)
            .shadow(color: .black.opacity(0.04), radius: 8, y: 4)

            // Full list
            ForEach(Array(trends.prefix(15).enumerated()), id: \.element.id) { index, trend in
                HStack(spacing: 12) {
                    Text("\(index + 1)").font(.caption).fontWeight(.bold).foregroundColor(.secondary)
                        .frame(width: 22)
                    VStack(alignment: .leading, spacing: 3) {
                        Text(trend.name).font(.subheadline).fontWeight(.medium)
                        Text(trend.category).font(.caption2).foregroundColor(.secondary)
                            .padding(.horizontal, 6).padding(.vertical, 1)
                            .background(Color(.systemGray5)).cornerRadius(3)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 3) {
                        TrendScorePill(score: trend.trendScore)
                        HStack(spacing: 2) {
                            Image(systemName: trend.weeklyChange >= 0 ? "arrow.up.right" : "arrow.down.right")
                                .font(.system(size: 9))
                            Text("\(trend.weeklyChange >= 0 ? "+" : "")\(String(format: "%.1f", trend.weeklyChange))%")
                                .font(.caption2)
                        }.foregroundColor(trend.weeklyChange >= 0 ? .green : .red)
                    }
                }
                .padding(.vertical, 6).padding(.horizontal, 12)
                .background(Color(.systemBackground)).cornerRadius(10)
            }
        }
    }
}

struct TrendScorePill: View {
    let score: Double
    var color: Color { score >= 80 ? .red : score >= 60 ? .orange : Color(hex: "#4A90D9") }
    var label: String { score >= 80 ? "Hot" : score >= 60 ? "Warm" : "Steady" }
    var body: some View {
        HStack(spacing: 3) {
            if score >= 80 { Image(systemName: "flame.fill").font(.system(size: 9)) }
            Text("\(Int(score))").fontWeight(.bold)
        }
        .font(.caption2).foregroundColor(color)
        .padding(.horizontal, 8).padding(.vertical, 3)
        .background(color.opacity(0.12)).cornerRadius(8)
    }
}

struct MarketAlignmentView: View {
    let alignments: [MarketAlignmentItem]

    var body: some View {
        if alignments.isEmpty {
            EmptyAIView(icon: "arrow.triangle.merge", title: "No Alignment Data",
                        message: "Record sales in different categories to see how you compare to market trends.")
        } else {
            ForEach(alignments) { item in
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(item.category).font(.headline)
                        Spacer()
                        AlignmentBadge(alignment: item.alignment)
                    }

                    HStack(spacing: 20) {
                        VStack(spacing: 2) {
                            Text("Your Revenue").font(.caption2).foregroundColor(.secondary)
                            Text(item.userRevenue, format: .currency(code: "USD"))
                                .font(.subheadline).fontWeight(.semibold)
                        }
                        VStack(spacing: 2) {
                            Text("Market Score").font(.caption2).foregroundColor(.secondary)
                            Text("\(Int(item.marketTrendScore))/100")
                                .font(.subheadline).fontWeight(.semibold)
                                .foregroundColor(item.marketTrendScore >= 70 ? .green : .primary)
                        }
                        if let top = item.topMarketProduct {
                            VStack(spacing: 2) {
                                Text("Top Product").font(.caption2).foregroundColor(.secondary)
                                Text(top).font(.caption).fontWeight(.medium).lineLimit(1)
                            }
                        }
                    }

                    Text(item.recommendation).font(.caption).foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding().background(Color(.systemBackground)).cornerRadius(16)
                .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
            }
        }
    }
}

struct AlignmentBadge: View {
    let alignment: String
    var color: Color {
        switch alignment {
        case "Well Aligned": return .green
        case "Opportunity": return .orange
        case "Niche Play": return Color(hex: "#AF52DE")
        default: return Color(hex: "#4A90D9")
        }
    }
    var body: some View {
        Text(alignment).font(.caption2).fontWeight(.semibold).foregroundColor(color)
            .padding(.horizontal, 8).padding(.vertical, 3)
            .background(color.opacity(0.12)).cornerRadius(8)
    }
}

// MARK: - Empty State
struct EmptyAIView: View {
    let icon: String; let title: String; let message: String
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: icon).font(.system(size: 40)).foregroundColor(.secondary)
            Text(title).font(.title3).fontWeight(.semibold)
            Text(message).font(.subheadline).foregroundColor(.secondary)
                .multilineTextAlignment(.center)
        }.padding(.vertical, 40).frame(maxWidth: .infinity)
    }
}
