//
//  ScannerFlowView.swift
//  SmallBizHub
//

import SwiftUI
#if os(iOS)
import UIKit
import VisionKit
import Vision
#endif

enum ScannerSourceType { case camera, photoLibrary }

struct ScannerFlowView: View {
    @Environment(DataStore.self) var store
    @Environment(\.dismiss) var dismiss

    let sourceType: ScannerSourceType
    @State private var recognizedText = ""
    @State private var parsedItems: [ParsedLineItem] = []
    @State private var phase: ScanPhase = .capture
    @State private var selectedCategory = "General"

    enum ScanPhase { case capture, review, done }

    var body: some View {
        NavigationStack {
            Group {
                switch phase {
                case .capture:
                    #if os(iOS)
                    if sourceType == .camera {
                        DocumentScannerWrapper { text in handleRecognizedText(text) }
                    } else {
                        PhotoPickerWrapper { text in handleRecognizedText(text) }
                    }
                    #else
                    Text("Camera scanning is only available on iOS.")
                        .foregroundColor(.secondary).padding()
                    #endif

                case .review:
                    reviewView

                case .done:
                    VStack(spacing: 16) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 60)).foregroundColor(.green)
                        Text("Items Saved!").font(.title2).fontWeight(.bold)
                        Text("\(parsedItems.filter(\.isConfirmed).count) items added to your sales.")
                            .foregroundColor(.secondary)
                        Button("Done") { dismiss() }
                            .font(.headline).foregroundColor(.white).padding()
                            .frame(maxWidth: .infinity)
                            .background(Color(hex: "#4A90D9")).cornerRadius(14).padding(.horizontal)
                    }
                }
            }
            .navigationTitle(phase == .capture ? "Scan" : "Review Items")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            }
        }
    }

    private var reviewView: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 12) {
                    Picker("Category", selection: $selectedCategory) {
                        ForEach(store.categories) { cat in Text(cat.name).tag(cat.name) }
                    }.pickerStyle(.menu).padding(.horizontal)

                    if parsedItems.isEmpty {
                        Text("No items could be parsed from the scan.")
                            .foregroundColor(.secondary).padding()
                    } else {
                        ForEach($parsedItems) { $item in
                            ParsedItemRow(item: $item)
                        }
                    }
                }.padding(.vertical)
            }

            Button {
                let log = ScannedLogEntry(rawText: recognizedText, parsedItems: parsedItems)
                store.addScannedLog(log)
                store.convertScannedItemsToSales(from: log, category: selectedCategory)
                withAnimation { phase = .done }
            } label: {
                HStack {
                    Image(systemName: "checkmark.circle.fill")
                    Text("Save \(parsedItems.filter(\.isConfirmed).count) Items")
                }
                .font(.headline).foregroundColor(.white).frame(maxWidth: .infinity).padding()
                .background(Color(hex: "#34C759")).cornerRadius(14)
            }
            .padding()
            .disabled(parsedItems.filter(\.isConfirmed).isEmpty)
        }
    }

    private func handleRecognizedText(_ text: String) {
        recognizedText = text
        parsedItems = TextParser.parseToLineItems(text)
        for i in parsedItems.indices { parsedItems[i].isConfirmed = true }
        withAnimation { phase = .review }
    }
}

struct ParsedItemRow: View {
    @Binding var item: ParsedLineItem

    var body: some View {
        HStack(spacing: 12) {
            Button { item.isConfirmed.toggle() } label: {
                Image(systemName: item.isConfirmed ? "checkmark.circle.fill" : "circle")
                    .foregroundColor(item.isConfirmed ? .green : .gray).font(.title3)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(item.description).font(.subheadline).fontWeight(.medium)
                    .strikethrough(!item.isConfirmed)
                    .foregroundColor(item.isConfirmed ? .primary : .secondary)
                HStack(spacing: 12) {
                    HStack(spacing: 4) {
                        Text("Qty:").font(.caption).foregroundColor(.secondary)
                        TextField("1", value: $item.quantity, format: .number)
                            .keyboardType(.numberPad).font(.subheadline).frame(width: 44)
                    }
                    HStack(spacing: 4) {
                        Text("$").font(.caption).foregroundColor(.secondary)
                        TextField("0.00", value: $item.price, format: .number)
                            .keyboardType(.decimalPad).font(.subheadline).frame(width: 70)
                    }
                }
            }
            Spacer()
            if let q = item.quantity, let p = item.price {
                Text((Double(q) * p).formatted(.currency(code: "USD")))
                    .font(.subheadline).fontWeight(.semibold)
            }
        }
        .padding(12).background(Color(.systemBackground)).cornerRadius(12).padding(.horizontal)
    }
}

// MARK: - iOS-only wrappers
#if os(iOS)
struct DocumentScannerWrapper: UIViewControllerRepresentable {
    let onTextRecognized: (String) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(onTextRecognized: onTextRecognized) }
    func makeUIViewController(context: Context) -> VNDocumentCameraViewController {
        let vc = VNDocumentCameraViewController(); vc.delegate = context.coordinator; return vc
    }
    func updateUIViewController(_ vc: VNDocumentCameraViewController, context: Context) {}

    class Coordinator: NSObject, VNDocumentCameraViewControllerDelegate {
        let onTextRecognized: (String) -> Void
        init(onTextRecognized: @escaping (String) -> Void) { self.onTextRecognized = onTextRecognized }

        func documentCameraViewController(_ controller: VNDocumentCameraViewController,
                                          didFinishWith scan: VNDocumentCameraScan) {
            var fullText = ""
            for i in 0..<scan.pageCount {
                let image = scan.imageOfPage(at: i)
                guard let cgImage = image.cgImage else { continue }
                let request = VNRecognizeTextRequest { req, _ in
                    guard let obs = req.results as? [VNRecognizedTextObservation] else { return }
                    for o in obs { if let top = o.topCandidates(1).first { fullText += top.string + "\n" } }
                }
                request.recognitionLevel = .accurate
                try? VNImageRequestHandler(cgImage: cgImage).perform([request])
            }
            DispatchQueue.main.async { self.onTextRecognized(fullText) }
        }
        func documentCameraViewControllerDidCancel(_ c: VNDocumentCameraViewController) {
            c.dismiss(animated: true)
        }
        func documentCameraViewController(_ c: VNDocumentCameraViewController, didFailWithError e: Error) {
            c.dismiss(animated: true)
        }
    }
}

struct PhotoPickerWrapper: UIViewControllerRepresentable {
    let onTextRecognized: (String) -> Void
    func makeCoordinator() -> Coordinator { Coordinator(onTextRecognized: onTextRecognized) }
    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = .photoLibrary; picker.delegate = context.coordinator; return picker
    }
    func updateUIViewController(_ vc: UIImagePickerController, context: Context) {}

    class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onTextRecognized: (String) -> Void
        init(onTextRecognized: @escaping (String) -> Void) { self.onTextRecognized = onTextRecognized }

        func imagePickerController(_ picker: UIImagePickerController,
                                   didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            guard let image = info[.originalImage] as? UIImage, let cgImage = image.cgImage else {
                picker.dismiss(animated: true); return
            }
            var fullText = ""
            let request = VNRecognizeTextRequest { req, _ in
                guard let obs = req.results as? [VNRecognizedTextObservation] else { return }
                for o in obs { if let top = o.topCandidates(1).first { fullText += top.string + "\n" } }
            }
            request.recognitionLevel = .accurate
            try? VNImageRequestHandler(cgImage: cgImage).perform([request])
            DispatchQueue.main.async { self.onTextRecognized(fullText) }
        }
        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) {
            picker.dismiss(animated: true)
        }
    }
}
#endif
