//
//  VoiceInputView.swift
//  SmallBizHub
//

import SwiftUI
#if os(iOS)
import Speech
import AVFoundation
#endif

struct VoiceInputView: View {
    @Environment(DataStore.self) var store
    @Environment(\.dismiss) var dismiss

    @State private var isListening = false
    @State private var transcribedText = ""
    @State private var parsedSale: ParsedSaleFromVoice? = nil
    @State private var showError = false
    @State private var errorMessage = ""
    @State private var selectedCategory = "General"
    @State private var isSaved = false

    #if os(iOS)
    @State private var speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "en-US"))
    @State private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    @State private var recognitionTask: SFSpeechRecognitionTask?
    @State private var audioEngine = AVAudioEngine()
    #endif

    var body: some View {
        NavigationStack {
            VStack(spacing: 24) {
                if isSaved {
                    VStack(spacing: 16) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 60)).foregroundColor(.green)
                        Text("Sale Saved!").font(.title2).fontWeight(.bold)
                        Button("Done") { dismiss() }
                            .font(.headline).foregroundColor(.white).padding()
                            .frame(maxWidth: .infinity)
                            .background(Color(hex: "#4A90D9")).cornerRadius(14)
                    }.padding()
                } else {
                    Spacer()

                    Button { toggleListening() } label: {
                        ZStack {
                            Circle()
                                .fill(isListening ? Color.red.opacity(0.15) : Color(hex: "#AF52DE").opacity(0.15))
                                .frame(width: 120, height: 120)
                            if isListening {
                                Circle().stroke(Color.red, lineWidth: 3)
                                    .frame(width: 120, height: 120)
                                    .scaleEffect(1.1).opacity(0.5)
                            }
                            Image(systemName: isListening ? "stop.fill" : "mic.fill")
                                .font(.system(size: 40))
                                .foregroundColor(isListening ? .red : Color(hex: "#AF52DE"))
                        }
                    }

                    Text(isListening ? "Listening... Tap to stop" : "Tap to start speaking")
                        .font(.subheadline).foregroundColor(.secondary)

                    if !transcribedText.isEmpty {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("You said:").font(.caption).foregroundColor(.secondary)
                            Text(transcribedText).font(.body).padding()
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(Color(.systemGray6)).cornerRadius(12)
                        }.padding(.horizontal)
                    }

                    if let sale = parsedSale {
                        VStack(alignment: .leading, spacing: 12) {
                            Text("Parsed Sale").font(.headline)
                            HStack { Text("Item:").foregroundColor(.secondary)
                                TextField("Item name", text: Binding(
                                    get: { sale.itemName },
                                    set: { parsedSale?.itemName = $0 })) }
                            HStack { Text("Qty:").foregroundColor(.secondary)
                                TextField("1", value: Binding(
                                    get: { sale.quantity },
                                    set: { parsedSale?.quantity = $0 }),
                                    format: .number).keyboardType(.numberPad) }
                            HStack { Text("Price:").foregroundColor(.secondary)
                                TextField("0.00", value: Binding(
                                    get: { sale.unitPrice },
                                    set: { parsedSale?.unitPrice = $0 }),
                                    format: .currency(code: "USD")).keyboardType(.decimalPad) }
                            Picker("Category", selection: $selectedCategory) {
                                ForEach(store.categories) { cat in Text(cat.name).tag(cat.name) }
                            }.pickerStyle(.menu)
                        }
                        .padding().background(Color(.systemBackground)).cornerRadius(16)
                        .shadow(color: .black.opacity(0.04), radius: 8, y: 4).padding(.horizontal)

                        Button {
                            store.addSale(Sale(itemName: sale.itemName, quantity: sale.quantity,
                                               unitPrice: sale.unitPrice, category: selectedCategory))
                            withAnimation { isSaved = true }
                        } label: {
                            HStack { Image(systemName: "checkmark.circle.fill"); Text("Save Sale") }
                                .font(.headline).foregroundColor(.white)
                                .frame(maxWidth: .infinity).padding()
                                .background(Color(hex: "#34C759")).cornerRadius(14)
                        }.padding(.horizontal)
                        .disabled(sale.itemName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }

                    Spacer()
                }
            }
            .background(Color(.systemGroupedBackground))
            .navigationTitle("Voice Input").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { stopListening(); dismiss() }
                }
            }
            .alert("Error", isPresented: $showError) { Button("OK") {} } message: { Text(errorMessage) }
        }
    }

    private func toggleListening() {
        if isListening { stopListening() } else { startListening() }
    }

    private func startListening() {
        #if os(iOS)
        SFSpeechRecognizer.requestAuthorization { status in
            DispatchQueue.main.async {
                guard status == .authorized else {
                    errorMessage = "Speech recognition not authorized."; showError = true; return
                }
                do {
                    let request = SFSpeechAudioBufferRecognitionRequest()
                    request.shouldReportPartialResults = true
                    recognitionRequest = request

                    let audioSession = AVAudioSession.sharedInstance()
                    try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
                    try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

                    let inputNode = audioEngine.inputNode
                    let format = inputNode.outputFormat(forBus: 0)
                    inputNode.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
                        request.append(buffer)
                    }

                    audioEngine.prepare()
                    try audioEngine.start()
                    isListening = true

                    recognitionTask = speechRecognizer?.recognitionTask(with: request) { result, error in
                        if let result = result {
                            transcribedText = result.bestTranscription.formattedString
                            parsedSale = parseVoiceInput(transcribedText)
                        }
                        if error != nil || (result?.isFinal ?? false) { stopListening() }
                    }
                } catch {
                    errorMessage = "Could not start audio: \(error.localizedDescription)"
                    showError = true
                }
            }
        }
        #else
        errorMessage = "Voice input is only available on iOS."; showError = true
        #endif
    }

    private func stopListening() {
        #if os(iOS)
        audioEngine.stop(); audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio(); recognitionTask?.cancel()
        recognitionRequest = nil; recognitionTask = nil
        #endif
        isListening = false
    }

    private func parseVoiceInput(_ text: String) -> ParsedSaleFromVoice? {
        let lower = text.lowercased()
        var itemName = text; var quantity = 1; var price = 0.0

        let qtyRegex = try? NSRegularExpression(
            pattern: #"(?:sold\s+)?(\d+)\s+(.+?)(?:\s+(?:at|for|@)\s+|$)"#, options: .caseInsensitive)
        if let match = qtyRegex?.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)) {
            if let qRange = Range(match.range(at: 1), in: lower) { quantity = Int(lower[qRange]) ?? 1 }
            if let nRange = Range(match.range(at: 2), in: lower) { itemName = String(text[nRange]) }
        }

        let priceRegex = try? NSRegularExpression(
            pattern: #"(?:at|for|@)\s*\$?\s*(\d+\.?\d{0,2})"#, options: .caseInsensitive)
        if let match = priceRegex?.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)),
           let pRange = Range(match.range(at: 1), in: lower) {
            price = Double(lower[pRange]) ?? 0
        }

        itemName = itemName.trimmingCharacters(in: .whitespaces)
        let removeWords = ["sold", "i sold", "we sold", "at", "for", "each", "dollars", "dollar", "bucks"]
        for word in removeWords {
            itemName = itemName.replacingOccurrences(of: word, with: "", options: .caseInsensitive)
        }
        itemName = itemName.trimmingCharacters(in: .whitespaces).capitalized
        guard !itemName.isEmpty else { return nil }
        return ParsedSaleFromVoice(itemName: itemName, quantity: quantity, unitPrice: price)
    }
}

struct ParsedSaleFromVoice {
    var itemName: String
    var quantity: Int
    var unitPrice: Double
}
