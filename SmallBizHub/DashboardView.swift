//
//  DashboardView.swift
//  SmallBizHub
//

import SwiftUI

struct DashboardView: View {
    @Environment(DataStore.self) var store
    @State private var topInsights: [AIInsight] = []

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 20) {
                    HStack(spacing: 12) {
                        MetricCard(title: "Today", value: store.dashboardSummary.todayRevenue,
                                   icon: "sun.max.fill", color: Color(hex: "#FF9500"))
                        MetricCard(title: "This Week", value: store.dashboardSummary.weekRevenue,
                                   icon: "calendar", color: Color(hex: "#4A90D9"))
                    }
                    HStack(spacing: 12) {
                        MetricCard(title: "This Month", value: store.dashboardSummary.monthRevenue,
                                   icon: "chart.bar.fill", color: Color(hex: "#34C759"))
                        MetricCard(title: "Inventory Value", value: store.dashboardSummary.totalInventoryValue,
                                   icon: "shippingbox.fill", color: Color(hex: "#AF52DE"))
                    }

                    TrendBanner(trend: store.dashboardSummary.salesTrend,
                                topItem: store.dashboardSummary.topSellingItem)

                    // AI Insights Preview
                    if !topInsights.isEmpty {
                        DashboardAISection(insights: topInsights)
                    }

                    if store.dashboardSummary.lowStockCount > 0 {
                        AlertBanner(count: store.dashboardSummary.lowStockCount,
                                    items: store.inventory.filter { $0.isLowStock })
                    }

                    RecentSalesSection(sales: Array(store.sales.prefix(5)))
                }
                .padding()
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("SmallBiz Hub")
            .onAppear {
                topInsights = Array(AIAnalyticsEngine.generateInsights(
                    sales: store.sales, inventory: store.inventory).prefix(3))
            }
        }
    }
}

// MARK: - Dashboard AI Section
struct DashboardAISection: View {
    let insights: [AIInsight]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: "brain.head.profile").foregroundColor(Color(hex: "#AF52DE"))
                Text("AI Insights").font(.headline)
                Spacer()
                Text("\(insights.count)").font(.caption).foregroundColor(.secondary)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(Color(.systemGray5)).cornerRadius(10)
            }

            ForEach(insights) { insight in
                DashboardInsightRow(insight: insight)
            }
        }
        .padding().background(Color(.systemBackground)).cornerRadius(16)
        .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
    }
}

struct DashboardInsightRow: View {
    let insight: AIInsight

    var iconColor: Color {
        switch insight.priority {
        case .critical: return .red
        case .high: return .orange
        case .medium: return Color(hex: "#4A90D9")
        case .low: return .green
        }
    }

    var iconName: String {
        switch insight.type {
        case .salesSpike: return "arrow.up.right.circle.fill"
        case .slowMover: return "tortoise.fill"
        case .restockAlert: return "exclamationmark.triangle.fill"
        case .pricingOpportunity: return "dollarsign.circle.fill"
        case .milestone: return "star.circle.fill"
        default: return "sparkles"
        }
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: iconName).foregroundColor(iconColor).font(.body)
            VStack(alignment: .leading, spacing: 2) {
                Text(insight.title).font(.subheadline).fontWeight(.medium).lineLimit(1)
                Text(insight.detail).font(.caption).foregroundColor(.secondary).lineLimit(2)
            }
            Spacer()
            if let pct = insight.percentChange {
                Text("\(pct >= 0 ? "+" : "")\(Int(pct))%")
                    .font(.caption).fontWeight(.bold)
                    .foregroundColor(pct >= 0 ? .green : .red)
            }
        }.padding(.vertical, 2)
    }
}

struct MetricCard: View {
    let title: String; let value: Double; let icon: String; let color: Color
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack { Image(systemName: icon).font(.title3).foregroundColor(color); Spacer() }
            Text(value, format: .currency(code: "USD")).font(.title2).fontWeight(.bold)
                .lineLimit(1).minimumScaleFactor(0.7)
            Text(title).font(.caption).foregroundColor(.secondary)
        }
        .padding().frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(.systemBackground)).cornerRadius(16)
        .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
    }
}

struct TrendBanner: View {
    let trend: Double; let topItem: String
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: trend >= 0 ? "arrow.up.right.circle.fill" : "arrow.down.right.circle.fill")
                    .font(.title2).foregroundColor(trend >= 0 ? .green : .red)
                VStack(alignment: .leading) {
                    Text("Weekly Trend").font(.subheadline).foregroundColor(.secondary)
                    Text("\(trend >= 0 ? "+" : "")\(trend, specifier: "%.1f")%")
                        .font(.title3).fontWeight(.semibold).foregroundColor(trend >= 0 ? .green : .red)
                }
                Spacer()
            }
            Divider()
            HStack {
                Image(systemName: "flame.fill").foregroundColor(.orange)
                Text("Top seller: \(topItem)").font(.subheadline)
            }
        }
        .padding().background(Color(.systemBackground)).cornerRadius(16)
        .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
    }
}

struct AlertBanner: View {
    let count: Int; let items: [InventoryItem]
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: "exclamationmark.triangle.fill").foregroundColor(.orange)
                Text("\(count) item\(count == 1 ? "" : "s") low on stock").font(.headline)
                Spacer()
            }
            ForEach(items.prefix(3)) { item in
                HStack {
                    Text(item.name).font(.subheadline); Spacer()
                    Text("\(item.quantity) left").font(.caption).foregroundColor(.red)
                        .padding(.horizontal, 8).padding(.vertical, 2)
                        .background(Color.red.opacity(0.1)).cornerRadius(8)
                }
            }
        }
        .padding().background(Color.orange.opacity(0.08)).cornerRadius(16)
    }
}

struct RecentSalesSection: View {
    let sales: [Sale]
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Recent Sales").font(.headline).padding(.horizontal, 4)
            if sales.isEmpty {
                Text("No sales recorded yet. Add your first sale!")
                    .font(.subheadline).foregroundColor(.secondary).padding()
            } else {
                ForEach(sales) { sale in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(sale.itemName).font(.subheadline).fontWeight(.medium)
                            Text("\(sale.quantity)x @ \(sale.unitPrice, format: .currency(code: "USD"))")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        Spacer()
                        VStack(alignment: .trailing, spacing: 2) {
                            Text(sale.total, format: .currency(code: "USD"))
                                .font(.subheadline).fontWeight(.semibold)
                            Text(sale.date, style: .relative).font(.caption2).foregroundColor(.secondary)
                        }
                    }.padding(.vertical, 4)
                }
            }
        }
        .padding().background(Color(.systemBackground)).cornerRadius(16)
        .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
    }
}
