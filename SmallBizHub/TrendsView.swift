//
//  TrendsView.swift
//  SmallBizHub
//

import SwiftUI
import Charts

struct TrendsView: View {
    @Environment(DataStore.self) var store
    @State private var timeRange: TimeRange = .month
    @State private var selectedTab: TrendTab = .revenue

    enum TimeRange: String, CaseIterable {
        case week = "7 Days", month = "30 Days", quarter = "90 Days"
        var days: Int { switch self { case .week: return 7; case .month: return 30; case .quarter: return 90 } }
    }
    enum TrendTab: String, CaseIterable {
        case revenue = "Revenue", categories = "Categories", predictions = "Predictions"
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                Picker("Range", selection: $timeRange) {
                    ForEach(TimeRange.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).padding()

                Picker("View", selection: $selectedTab) {
                    ForEach(TrendTab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
                }.pickerStyle(.segmented).padding(.horizontal)

                ScrollView {
                    VStack(spacing: 20) {
                        switch selectedTab {
                        case .revenue:
                            RevenueChartView(data: store.revenueByDay(last: timeRange.days))
                        case .categories:
                            CategoryBreakdownView(data: store.revenueByCategory(last: timeRange.days))
                        case .predictions:
                            PredictionsView(data: store.revenueByDay(last: timeRange.days), store: store)
                        }
                    }.padding()
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Trends")
        }
    }
}

struct RevenueChartView: View {
    let data: [TrendDataPoint]
    var totalRevenue: Double { data.reduce(0) { $0 + $1.revenue } }
    var avgDaily: Double { data.isEmpty ? 0 : totalRevenue / Double(data.count) }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Total Revenue").font(.subheadline).foregroundColor(.secondary)
                    Text(totalRevenue, format: .currency(code: "USD")).font(.title).fontWeight(.bold)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 4) {
                    Text("Daily Avg").font(.subheadline).foregroundColor(.secondary)
                    Text(avgDaily, format: .currency(code: "USD")).font(.title3).fontWeight(.semibold)
                        .foregroundColor(Color(hex: "#4A90D9"))
                }
            }

            Chart(data) { point in
                AreaMark(x: .value("Date", point.date, unit: .day),
                         y: .value("Revenue", point.revenue))
                    .foregroundStyle(LinearGradient(
                        colors: [Color(hex: "#4A90D9").opacity(0.3), Color(hex: "#4A90D9").opacity(0.05)],
                        startPoint: .top, endPoint: .bottom))
                LineMark(x: .value("Date", point.date, unit: .day),
                         y: .value("Revenue", point.revenue))
                    .foregroundStyle(Color(hex: "#4A90D9")).lineStyle(StrokeStyle(lineWidth: 2))
            }.frame(height: 220)

            Text("\(data.reduce(0) { $0 + $1.unitsSold }) total units sold")
                .font(.subheadline).foregroundColor(.secondary)
        }
        .padding().background(Color(.systemBackground)).cornerRadius(16)
        .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
    }
}

struct CategoryBreakdownView: View {
    let data: [(category: String, revenue: Double)]
    var total: Double { data.reduce(0) { $0 + $1.revenue } }
    let colors: [Color] = [Color(hex: "#4A90D9"), Color(hex: "#FF9500"), Color(hex: "#34C759"),
                           Color(hex: "#AF52DE"), Color(hex: "#FF2D55"), Color(hex: "#5AC8FA")]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Text("Revenue by Category").font(.headline)
            if data.isEmpty {
                Text("No sales data for this period").foregroundColor(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center).padding(.vertical, 40)
            } else {
                ForEach(Array(data.enumerated()), id: \.element.category) { index, item in
                    VStack(spacing: 6) {
                        HStack {
                            Circle().fill(colors[index % colors.count]).frame(width: 10, height: 10)
                            Text(item.category).font(.subheadline); Spacer()
                            Text(item.revenue, format: .currency(code: "USD"))
                                .font(.subheadline).fontWeight(.medium)
                            Text("(\(total > 0 ? Int(item.revenue / total * 100) : 0)%)")
                                .font(.caption).foregroundColor(.secondary)
                        }
                        GeometryReader { geo in
                            RoundedRectangle(cornerRadius: 4)
                                .fill(colors[index % colors.count].opacity(0.2))
                                .frame(width: geo.size.width)
                                .overlay(alignment: .leading) {
                                    RoundedRectangle(cornerRadius: 4)
                                        .fill(colors[index % colors.count])
                                        .frame(width: total > 0 ? geo.size.width * (item.revenue / total) : 0)
                                }
                        }.frame(height: 8)
                    }
                }
            }
        }
        .padding().background(Color(.systemBackground)).cornerRadius(16)
        .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
    }
}

struct PredictionsView: View {
    let data: [TrendDataPoint]
    let store: DataStore

    var predictedNextWeekRevenue: Double {
        guard data.count >= 7 else { return 0 }
        let recent = data.suffix(7).reduce(0) { $0 + $1.revenue }
        let prev = data.dropLast(7).suffix(7).reduce(0) { $0 + $1.revenue }
        guard prev > 0 else { return recent }
        return recent * (1 + (recent - prev) / prev)
    }

    var body: some View {
        VStack(spacing: 16) {
            VStack(alignment: .leading, spacing: 12) {
                HStack { Image(systemName: "sparkles").foregroundColor(Color(hex: "#AF52DE"))
                    Text("Revenue Prediction").font(.headline) }
                Text("Predicted Next Week").font(.subheadline).foregroundColor(.secondary)
                Text(predictedNextWeekRevenue, format: .currency(code: "USD"))
                    .font(.title).fontWeight(.bold).foregroundColor(Color(hex: "#AF52DE"))
                Text("Based on your recent sales trend.").font(.caption).foregroundColor(.secondary)
            }
            .padding().frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemBackground)).cornerRadius(16)
            .shadow(color: .black.opacity(0.04), radius: 8, y: 4)

            VStack(alignment: .leading, spacing: 12) {
                HStack { Image(systemName: "lightbulb.fill").foregroundColor(.yellow)
                    Text("Inventory Insights").font(.headline) }
                let lowStock = store.inventory.filter { $0.isLowStock }
                let highMargin = store.inventory.sorted { $0.profitMargin > $1.profitMargin }.prefix(3)
                if !lowStock.isEmpty {
                    Text("Restock Soon").font(.subheadline).fontWeight(.medium)
                    ForEach(lowStock.prefix(3)) { item in
                        Text("  \(item.name) — \(item.quantity) left")
                            .font(.caption).foregroundColor(.red)
                    }
                }
                if !highMargin.isEmpty {
                    Text("Highest Margin Items").font(.subheadline).fontWeight(.medium)
                    ForEach(Array(highMargin)) { item in
                        Text("  \(item.name) — \(item.profitMargin, specifier: "%.0f")% margin")
                            .font(.caption).foregroundColor(.green)
                    }
                }
                if lowStock.isEmpty && highMargin.isEmpty {
                    Text("Add inventory and sales to see insights.")
                        .font(.subheadline).foregroundColor(.secondary)
                }
            }
            .padding().frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(.systemBackground)).cornerRadius(16)
            .shadow(color: .black.opacity(0.04), radius: 8, y: 4)
        }
    }
}
