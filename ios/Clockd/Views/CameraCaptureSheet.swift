import AVFoundation
import SwiftUI

struct CameraCaptureSheet: View {
    @Environment(\.dismiss) private var dismiss

    let camera: CameraService
    let momentLabel: String
    let onCaptured: (CapturedDualPhoto) -> Void

    @State private var isCapturing = false
    @State private var previewPhoto: CapturedDualPhoto?

    var body: some View {
        NavigationStack {
            ZStack {
                ClockdTheme.obsidian.ignoresSafeArea()

                VStack(spacing: 16) {
                    ZStack {
                        if let previewPhoto, let uiImage = UIImage(data: previewPhoto.backJPEGData) {
                            Image(uiImage: uiImage)
                                .resizable()
                                .scaledToFill()
                                .frame(maxWidth: .infinity)
                                .frame(height: 440)
                                .clipped()

                            if let frontData = previewPhoto.frontJPEGData,
                               let frontImage = UIImage(data: frontData)
                            {
                                VStack {
                                    HStack {
                                        Image(uiImage: frontImage)
                                            .resizable()
                                            .scaledToFill()
                                            .frame(width: 100, height: 132)
                                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                            .overlay(
                                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                                    .stroke(ClockdTheme.amber, lineWidth: 2)
                                            )
                                            .padding(14)
                                        Spacer()
                                    }
                                    Spacer()
                                }
                            }
                        } else if camera.isSimulatorMock {
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(ClockdTheme.surface)
                                .frame(height: 440)
                                .overlay(
                                    VStack(spacing: 10) {
                                        Image(systemName: "camera.viewfinder")
                                            .font(.system(size: 44))
                                            .foregroundStyle(ClockdTheme.amber)
                                        Text("Simulator Mock Camera")
                                            .font(.headline)
                                            .foregroundStyle(ClockdTheme.textPrimary)
                                        Text("Tap Shutter to capture a \(momentLabel.lowercased()) check-in photo.")
                                            .font(.caption)
                                            .foregroundStyle(ClockdTheme.textSecondary)
                                    }
                                )
                        } else if let session = camera.captureSession {
                            CameraPreviewRepresentable(session: session)
                                .frame(height: 440)
                        } else {
                            RoundedRectangle(cornerRadius: 24, style: .continuous)
                                .fill(ClockdTheme.surface)
                                .frame(height: 440)
                                .overlay(
                                    ProgressView().tint(ClockdTheme.amber)
                                )
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .stroke(ClockdTheme.hairline, lineWidth: 1)
                    )
                    .padding(.horizontal)

                    if let error = camera.errorMessage {
                        Text(error)
                            .font(.footnote)
                            .foregroundStyle(ClockdTheme.danger)
                            .padding(.horizontal)
                    }

                    if camera.isMultiCamActive {
                        Text("Dual-camera capture active (back + front)")
                            .font(.caption.monospaced())
                            .foregroundStyle(ClockdTheme.amber)
                    }

                    Spacer()

                    if let previewPhoto {
                        HStack(spacing: 12) {
                            Button {
                                self.previewPhoto = nil
                            } label: {
                                Text("Retake")
                                    .fontWeight(.medium)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 50)
                                    .background(ClockdTheme.surface)
                                    .foregroundStyle(ClockdTheme.textPrimary)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }

                            Button {
                                camera.stopSession()
                                onCaptured(previewPhoto)
                                dismiss()
                            } label: {
                                Text("Use \(momentLabel) Photo")
                                    .fontWeight(.semibold)
                                    .frame(maxWidth: .infinity)
                                    .frame(height: 50)
                                    .background(ClockdTheme.amber)
                                    .foregroundStyle(ClockdTheme.obsidian)
                                    .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            }
                        }
                        .padding(.horizontal)
                    } else {
                        Button {
                            Task {
                                isCapturing = true
                                defer { isCapturing = false }
                                if let captured = try? await camera.captureDualPhoto(label: momentLabel) {
                                    previewPhoto = captured
                                }
                            }
                        } label: {
                            ZStack {
                                Circle()
                                    .stroke(ClockdTheme.amber.opacity(0.6), lineWidth: 3)
                                    .frame(width: 74, height: 74)
                                Circle()
                                    .fill(ClockdTheme.amber)
                                    .frame(width: 60, height: 60)
                                if isCapturing {
                                    ProgressView().tint(ClockdTheme.obsidian)
                                }
                            }
                        }
                        .disabled(isCapturing)
                    }
                }
                .padding(.vertical)
            }
            .navigationTitle("\(momentLabel) Check-In")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") {
                        camera.stopSession()
                        dismiss()
                    }
                }
            }
        }
        .task {
            await camera.prepareSession()
        }
        .onDisappear {
            camera.stopSession()
        }
    }
}

private struct CameraPreviewRepresentable: UIViewRepresentable {
    let session: AVCaptureSession

    final class PreviewUIView: UIView {
        override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
        var previewLayer: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    }

    func makeUIView(context: Context) -> PreviewUIView {
        let view = PreviewUIView()
        view.previewLayer.session = session
        view.previewLayer.videoGravity = .resizeAspectFill
        return view
    }

    func updateUIView(_ uiView: PreviewUIView, context: Context) {
        uiView.previewLayer.session = session
    }
}
