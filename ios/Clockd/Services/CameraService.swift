@preconcurrency import AVFoundation
import Foundation
import Observation
import UIKit

private struct UncheckedSendableBox<Value>: @unchecked Sendable {
    let value: Value
}

struct CapturedDualPhoto: Sendable {
    let backJPEGData: Data
    let frontJPEGData: Data?
    let takenAt: Date
}

enum CameraServiceError: LocalizedError {
    case permissionDenied
    case configurationFailed
    case captureFailed

    var errorDescription: String? {
        switch self {
        case .permissionDenied:
            return "Camera access is required to capture workout start and finish photos."
        case .configurationFailed:
            return "Unable to configure the camera session."
        case .captureFailed:
            return "Failed to capture photo."
        }
    }
}

@MainActor
@Observable
final class CameraService: NSObject {
    var isMultiCamActive = false
    var isRunning = false
    var errorMessage: String?

    private(set) var captureSession: AVCaptureSession?
    private var backOutput: AVCapturePhotoOutput?
    private var frontOutput: AVCapturePhotoOutput?

    private var backContinuation: CheckedContinuation<Data, Error>?
    private var frontContinuation: CheckedContinuation<Data, Error>?

    var isSimulatorMock: Bool {
        #if targetEnvironment(simulator)
        return true
        #else
        return false
        #endif
    }

    func prepareSession() async {
        errorMessage = nil
        if isSimulatorMock {
            isRunning = true
            isMultiCamActive = false
            return
        }

        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .notDetermined {
            let granted = await AVCaptureDevice.requestAccess(for: .video)
            if !granted {
                errorMessage = CameraServiceError.permissionDenied.localizedDescription
                return
            }
        } else if status != .authorized {
            errorMessage = CameraServiceError.permissionDenied.localizedDescription
            return
        }

        configureSession()
    }

    private func configureSession() {
        if AVCaptureMultiCamSession.isMultiCamSupported {
            let multiSession = AVCaptureMultiCamSession()
            multiSession.beginConfiguration()

            guard
                let backDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
                let backInput = try? AVCaptureDeviceInput(device: backDevice),
                multiSession.canAddInput(backInput)
            else {
                multiSession.commitConfiguration()
                configureSingleBackSession()
                return
            }
            multiSession.addInputWithNoConnections(backInput)

            let backPhoto = AVCapturePhotoOutput()
            guard multiSession.canAddOutput(backPhoto) else {
                multiSession.commitConfiguration()
                configureSingleBackSession()
                return
            }
            multiSession.addOutputWithNoConnections(backPhoto)
            if let backPort = backInput.ports(for: .video, sourceDeviceType: backDevice.deviceType, sourceDevicePosition: .back).first {
                let conn = AVCaptureConnection(inputPorts: [backPort], output: backPhoto)
                if multiSession.canAddConnection(conn) {
                    multiSession.addConnection(conn)
                }
            }

            if let frontDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front),
               let frontInput = try? AVCaptureDeviceInput(device: frontDevice),
               multiSession.canAddInput(frontInput)
            {
                multiSession.addInputWithNoConnections(frontInput)
                let frontPhoto = AVCapturePhotoOutput()
                if multiSession.canAddOutput(frontPhoto) {
                    multiSession.addOutputWithNoConnections(frontPhoto)
                    if let frontPort = frontInput.ports(for: .video, sourceDeviceType: frontDevice.deviceType, sourceDevicePosition: .front).first {
                        let conn = AVCaptureConnection(inputPorts: [frontPort], output: frontPhoto)
                        if multiSession.canAddConnection(conn) {
                            multiSession.addConnection(conn)
                        }
                    }
                    self.frontOutput = frontPhoto
                    self.isMultiCamActive = true
                }
            }

            multiSession.commitConfiguration()
            self.backOutput = backPhoto
            self.captureSession = multiSession
            let sessionBox = UncheckedSendableBox(value: multiSession)
            Task.detached(priority: .userInitiated) {
                sessionBox.value.startRunning()
            }
            isRunning = true
        } else {
            configureSingleBackSession()
        }
    }

    private func configureSingleBackSession() {
        let session = AVCaptureSession()
        session.beginConfiguration()
        session.sessionPreset = .photo

        guard
            let backDevice = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back),
            let backInput = try? AVCaptureDeviceInput(device: backDevice),
            session.canAddInput(backInput)
        else {
            session.commitConfiguration()
            errorMessage = CameraServiceError.configurationFailed.localizedDescription
            return
        }
        session.addInput(backInput)

        let backPhoto = AVCapturePhotoOutput()
        guard session.canAddOutput(backPhoto) else {
            session.commitConfiguration()
            errorMessage = CameraServiceError.configurationFailed.localizedDescription
            return
        }
        session.addOutput(backPhoto)
        session.commitConfiguration()

        self.backOutput = backPhoto
        self.frontOutput = nil
        self.isMultiCamActive = false
        self.captureSession = session
        let sessionBox = UncheckedSendableBox(value: session)
        Task.detached(priority: .userInitiated) {
            sessionBox.value.startRunning()
        }
        isRunning = true
    }

    func stopSession() {
        let session = captureSession
        captureSession = nil
        isRunning = false
        if let session {
            let sessionBox = UncheckedSendableBox(value: session)
            Task.detached {
                sessionBox.value.stopRunning()
            }
        }
    }

    func captureDualPhoto(label: String) async throws -> CapturedDualPhoto {
        let now = Date()
        if isSimulatorMock {
            let backData = Self.makeMockJPEG(title: "CLOCKD \(label.uppercased())", subtitle: "SIMULATOR BACK CAM")
            return CapturedDualPhoto(backJPEGData: backData, frontJPEGData: nil, takenAt: now)
        }

        guard let backOutput else {
            throw CameraServiceError.configurationFailed
        }

        let rawBack = try await captureSingle(output: backOutput, isFront: false)
        let compressedBack = Self.compressJPEG(data: rawBack, maxLongEdge: 1600, quality: 0.8) ?? rawBack

        var compressedFront: Data?
        if let frontOutput {
            if let rawFront = try? await captureSingle(output: frontOutput, isFront: true) {
                compressedFront = Self.compressJPEG(data: rawFront, maxLongEdge: 1600, quality: 0.8) ?? rawFront
            }
        }

        return CapturedDualPhoto(
            backJPEGData: compressedBack,
            frontJPEGData: compressedFront,
            takenAt: now
        )
    }

    private func captureSingle(output: AVCapturePhotoOutput, isFront: Bool) async throws -> Data {
        try await withCheckedThrowingContinuation { continuation in
            if isFront {
                self.frontContinuation = continuation
            } else {
                self.backContinuation = continuation
            }
            let settings = AVCapturePhotoSettings()
            output.capturePhoto(with: settings, delegate: self)
        }
    }

    static func compressJPEG(data: Data, maxLongEdge: CGFloat = 1600, quality: CGFloat = 0.8) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let size = image.size
        let longEdge = max(size.width, size.height)
        let scale = min(1.0, maxLongEdge / max(1.0, longEdge))
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)

        let renderer = UIGraphicsImageRenderer(size: targetSize)
        let resized = renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
        return resized.jpegData(compressionQuality: quality)
    }

    private static func makeMockJPEG(title: String, subtitle: String) -> Data {
        let size = CGSize(width: 900, height: 1200)
        let renderer = UIGraphicsImageRenderer(size: size)
        let image = renderer.image { ctx in
            UIColor(red: 14 / 255, green: 14 / 255, blue: 16 / 255, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))

            UIColor(red: 242 / 255, green: 201 / 255, blue: 76 / 255, alpha: 0.16).setFill()
            ctx.cgContext.fillEllipse(in: CGRect(x: 220, y: 320, width: 460, height: 460))

            let titleAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.systemFont(ofSize: 42, weight: .bold),
                .foregroundColor: UIColor(red: 245 / 255, green: 245 / 255, blue: 245 / 255, alpha: 1),
            ]
            let subAttr: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 22, weight: .medium),
                .foregroundColor: UIColor(red: 242 / 255, green: 201 / 255, blue: 76 / 255, alpha: 1),
            ]
            (title as NSString).draw(at: CGPoint(x: 90, y: 540), withAttributes: titleAttr)
            (subtitle as NSString).draw(at: CGPoint(x: 90, y: 605), withAttributes: subAttr)
        }
        return image.jpegData(compressionQuality: 0.8) ?? Data()
    }
}

extension CameraService: AVCapturePhotoCaptureDelegate {
    nonisolated func photoOutput(
        _ output: AVCapturePhotoOutput,
        didFinishProcessingPhoto photo: AVCapturePhoto,
        error: Error?
    ) {
        let data = photo.fileDataRepresentation()
        let outputID = ObjectIdentifier(output)
        Task { @MainActor in
            let isFront = (self.frontOutput.map(ObjectIdentifier.init) == outputID)
            let cont = isFront ? self.frontContinuation : self.backContinuation
            if isFront {
                self.frontContinuation = nil
            } else {
                self.backContinuation = nil
            }
            if let error {
                cont?.resume(throwing: error)
            } else if let data {
                cont?.resume(returning: data)
            } else {
                cont?.resume(throwing: CameraServiceError.captureFailed)
            }
        }
    }
}
