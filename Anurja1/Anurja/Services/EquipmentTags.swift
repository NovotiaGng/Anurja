import AnurjaKit
import CoreBluetooth
import CoreNFC
import Foundation
import HomeKit
import SwiftUI
import VisionKit

// MARK: - Equipment tags (spec 8.1)

/// NFC tags on gym equipment, read and written as an NDEF URI record, and
/// QR scanning with the camera.
@MainActor
final class EquipmentTags: EquipmentTagService {
    var canScanQR: Bool { DataScannerViewController.isSupported }
    var canReadNFC: Bool { NFCNDEFReaderSession.readingAvailable }
    var canWriteNFC: Bool { NFCNDEFReaderSession.readingAvailable }

    private var session: NFCTagSession?

    func readNFCTag() async throws -> String {
        try await run(NFCTagSession(writing: nil))
    }

    func writeNFCTag(_ payload: String) async throws {
        _ = try await run(NFCTagSession(writing: payload))
    }

    private func run(_ tagSession: NFCTagSession) async throws -> String {
        session = tagSession
        defer { session = nil }
        return try await tagSession.start()
    }
}

/// One NFC scan. Core NFC calls back on the main queue.
final class NFCTagSession: NSObject, NFCNDEFReaderSessionDelegate, @unchecked Sendable {
    private let payload: String?
    private var continuation: CheckedContinuation<String, Error>?
    private var session: NFCNDEFReaderSession?

    init(writing payload: String?) {
        self.payload = payload
    }

    func start() async throws -> String {
        try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            let session = NFCNDEFReaderSession(delegate: self, queue: .main, invalidateAfterFirstRead: false)
            session.alertMessage =
                payload == nil
                ? String(localized: "Hold the top of your iPhone near the tag on the machine.")
                : String(localized: "Hold the top of your iPhone near the tag to write it.")
            self.session = session
            session.begin()
        }
    }

    private func finish(_ result: Result<String, Error>) {
        continuation?.resume(with: result)
        continuation = nil
    }

    func readerSession(_ session: NFCNDEFReaderSession, didInvalidateWithError error: Error) {
        finish(.failure(error))
    }

    func readerSession(_ session: NFCNDEFReaderSession, didDetectNDEFs messages: [NFCNDEFMessage]) {}

    func readerSession(_ session: NFCNDEFReaderSession, didDetect tags: [NFCNDEFTag]) {
        guard let tag = tags.first else { return }
        session.connect(to: tag) { [self] error in
            if let error {
                session.invalidate(errorMessage: String(localized: "The tag did not respond. Try again."))
                finish(.failure(error))
                return
            }
            if let payload {
                guard let record = NFCNDEFPayload.wellKnownTypeURIPayload(string: payload) else {
                    session.invalidate(errorMessage: String(localized: "This code cannot be written to a tag."))
                    finish(.failure(CocoaError(.featureUnsupported)))
                    return
                }
                tag.writeNDEF(NFCNDEFMessage(records: [record])) { [self] error in
                    if let error {
                        session.invalidate(
                            errorMessage: String(localized: "The tag could not be written. It may be locked."))
                        finish(.failure(error))
                    } else {
                        session.alertMessage = String(localized: "Tag written.")
                        session.invalidate()
                        finish(.success(payload))
                    }
                }
            } else {
                tag.readNDEF { [self] message, error in
                    let text = message?.records.lazy.compactMap {
                        $0.wellKnownTypeURIPayload()?.absoluteString ?? $0.wellKnownTypeTextPayload().0
                    }.first
                    if let text {
                        session.invalidate()
                        finish(.success(text))
                    } else {
                        session.invalidate(errorMessage: String(localized: "This tag has no Anurja code."))
                        finish(.failure(error ?? CocoaError(.fileReadCorruptFile)))
                    }
                }
            }
        }
    }
}

/// The camera view that reads a machine's QR code.
struct QRScannerView: UIViewControllerRepresentable {
    let onCode: (String) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let scanner = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: [.qr])], qualityLevel: .balanced,
            recognizesMultipleItems: false, isHighFrameRateTrackingEnabled: false, isHighlightingEnabled: true)
        scanner.delegate = context.coordinator
        try? scanner.startScanning()
        return scanner
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (String) -> Void

        init(onCode: @escaping (String) -> Void) {
            self.onCode = onCode
        }

        func dataScanner(
            _ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]
        ) {
            for item in addedItems {
                if case .barcode(let barcode) = item, let value = barcode.payloadStringValue {
                    onCode(value)
                    return
                }
            }
        }
    }
}
