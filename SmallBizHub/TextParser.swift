//
//  TextParser.swift
//  SmallBizHub
//

import Foundation

struct TextParser {

    static func parseToLineItems(_ text: String) -> [ParsedLineItem] {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        return lines.compactMap { parseLine($0) }
    }

    static func parseLine(_ line: String) -> ParsedLineItem? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }

        let skipPatterns = ["total", "subtotal", "tax", "change", "thank you",
                            "receipt", "date:", "time:", "cashier", "store #"]
        if skipPatterns.contains(where: { trimmed.lowercased().hasPrefix($0) }) { return nil }

        var description = trimmed
        var quantity: Int? = nil
        var price: Double? = nil

        // Extract price
        let priceRegex = try? NSRegularExpression(pattern: #"\$?\s*(\d+\.?\d{0,2})\s*$"#)
        if let match = priceRegex?.firstMatch(in: trimmed, range: NSRange(trimmed.startIndex..., in: trimmed)),
           let range = Range(match.range(at: 1), in: trimmed) {
            price = Double(trimmed[range])
            let fullRange = Range(match.range, in: trimmed)!
            description = String(trimmed[trimmed.startIndex..<fullRange.lowerBound])
                .trimmingCharacters(in: .whitespaces)
        }

        // Extract quantity
        let qtyPatterns: [(pattern: String, group: Int)] = [
            (#"^(\d+)\s*[xX]\s+"#, 1), (#"[xX]\s*(\d+)"#, 1),
            (#"[Qq]ty:?\s*(\d+)"#, 1), (#"^(\d+)\s+"#, 1),
        ]
        for (pattern, group) in qtyPatterns {
            let regex = try? NSRegularExpression(pattern: pattern)
            if let match = regex?.firstMatch(in: description, range: NSRange(description.startIndex..., in: description)),
               let range = Range(match.range(at: group), in: description) {
                quantity = Int(description[range])
                let fullRange = Range(match.range, in: description)!
                description = String(description[description.startIndex..<fullRange.lowerBound] +
                                     description[fullRange.upperBound...])
                    .trimmingCharacters(in: .whitespaces)
                break
            }
        }

        description = description.replacingOccurrences(of: "  ", with: " ")
            .trimmingCharacters(in: CharacterSet.whitespaces.union(CharacterSet(charactersIn: "-–—•")))
        guard !description.isEmpty else { return nil }
        return ParsedLineItem(description: description, quantity: quantity, price: price, isConfirmed: false)
    }

    // MARK: - Receipt Parsing
    static func parseReceipt(_ text: String) -> ReceiptParseResult {
        let lines = text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }

        var storeName: String? = nil
        var items: [ParsedLineItem] = []
        var subtotal: Double? = nil
        var tax: Double? = nil
        var total: Double? = nil
        var date: Date? = nil

        if let first = lines.first, !first.contains("$"), Double(first) == nil {
            storeName = first
        }

        for line in lines {
            let lower = line.lowercased()
            if date == nil { date = parseDate(from: line) }

            if lower.contains("subtotal") || lower.contains("sub total") {
                subtotal = extractPrice(from: line); continue
            }
            if lower.contains("tax") && !lower.contains("pre-tax") {
                tax = extractPrice(from: line); continue
            }
            if lower.hasPrefix("total") || lower.contains("amount due") || lower.contains("balance") {
                total = extractPrice(from: line); continue
            }

            let skipWords = ["thank", "receipt", "cashier", "store", "phone", "address",
                             "change", "card", "visa", "mastercard", "debit", "credit"]
            if skipWords.contains(where: { lower.contains($0) }) { continue }

            if let item = parseLine(line), item.price != nil { items.append(item) }
        }

        return ReceiptParseResult(storeName: storeName, items: items,
                                  subtotal: subtotal, tax: tax, total: total, date: date)
    }

    private static func extractPrice(from text: String) -> Double? {
        let regex = try? NSRegularExpression(pattern: #"\$?\s*(\d+\.?\d{0,2})"#)
        guard let match = regex?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range(at: 1), in: text) else { return nil }
        return Double(text[range])
    }

    private static func parseDate(from text: String) -> Date? {
        let patterns = ["MM/dd/yyyy", "MM-dd-yyyy", "MM/dd/yy", "yyyy-MM-dd",
                        "MMM dd, yyyy", "dd MMM yyyy"]
        let formatters = patterns.map { p -> DateFormatter in
            let f = DateFormatter(); f.dateFormat = p; return f
        }
        let regex = try? NSRegularExpression(pattern: #"\d{1,4}[-/]\d{1,2}[-/]\d{2,4}"#)
        guard let match = regex?.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let range = Range(match.range, in: text) else { return nil }
        let dateStr = String(text[range])
        for formatter in formatters { if let d = formatter.date(from: dateStr) { return d } }
        return nil
    }
}

struct ReceiptParseResult {
    var storeName: String?
    var items: [ParsedLineItem]
    var subtotal: Double?
    var tax: Double?
    var total: Double?
    var date: Date?
}
