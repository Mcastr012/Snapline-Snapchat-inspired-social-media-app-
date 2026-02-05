import SwiftUI
import AVFoundation

struct CameraScreen: View {
    @EnvironmentObject var appState: AppState
    @StateObject private var camera = CameraService()
    @StateObject private var locationManager = LocationManager()
    @State private var isUploading = false
    @State private var statusText: String? = nil
    var onStorySent: (() -> Void)? = nil

    var body: some View {
        ZStack {
            CameraPreview(session: camera.session)
                .ignoresSafeArea()
                .onAppear {
                    requestAndStart()
                    locationManager.requestWhenInUse()
                }
                .onDisappear { camera.stop() }

            LinearGradient(
                colors: [Color.black.opacity(0.35), .clear, Color.black.opacity(0.45)],
                startPoint: .top,
                endPoint: .bottom
            )
            .ignoresSafeArea()

            if let image = camera.capturedImage {
                previewOverlay(image: image)
            } else {
                liveCameraOverlay
            }
        }
        .toolbar(camera.capturedImage == nil ? .visible : .hidden, for: .tabBar)
    }

    private var liveCameraOverlay: some View {
        VStack {
            HStack {
                Text("Camera")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .background(Color.black.opacity(0.4))
                    .clipShape(Capsule())
                Spacer()
            }
            .padding(.top, 16)
            .padding(.horizontal)

            Spacer()

            if let statusText {
                Text(statusText)
                    .padding(8)
                    .background(.black.opacity(0.6))
                    .foregroundStyle(.white)
                    .clipShape(Capsule())
                    .padding(.bottom, 8)
            }

            HStack {
                Button(action: { camera.switchCamera() }) {
                    Image(systemName: "arrow.triangle.2.circlepath.camera")
                        .font(.title2)
                        .foregroundStyle(.white)
                        .padding(12)
                        .background(Color.black.opacity(0.35))
                        .clipShape(Circle())
                }

                Spacer()

                Button(action: { camera.capturePhoto() }) {
                    ZStack {
                        Circle()
                            .fill(.white)
                            .frame(width: 68, height: 68)
                        Circle()
                            .stroke(Theme.accent, lineWidth: 4)
                            .frame(width: 78, height: 78)
                            .shadow(color: Theme.accent.opacity(0.35), radius: 8, x: 0, y: 4)
                    }
                }

                Spacer()

                Color.clear
                    .frame(width: 52, height: 52)
            }
            .padding(.horizontal, 28)
            .padding(.bottom, 20)
        }
    }

    private func previewOverlay(image: UIImage) -> some View {
        GeometryReader { proxy in
            ZStack {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .ignoresSafeArea()
                    .allowsHitTesting(false)

                LinearGradient(
                    colors: [Color.black.opacity(0.4), .clear, Color.black.opacity(0.6)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)

                VStack {
                    HStack {
                        Button {
                            camera.capturedImage = nil
                        } label: {
                            Label("Retake", systemImage: "arrow.counterclockwise")
                                .font(.headline)
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.white)

                        Spacer()

                        Button {
                            camera.capturedImage = nil
                        } label: {
                            Image(systemName: "xmark")
                                .font(.headline)
                                .padding(8)
                                .background(Color.black.opacity(0.4))
                                .clipShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(.white)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 20)
                    .padding(.top, proxy.safeAreaInsets.top + 40)

                    Spacer()

                    if isUploading {
                        ProgressView("Uploading...")
                            .foregroundStyle(.white)
                            .padding(.bottom, 24)
                    } else {
                        Button {
                            onStorySent?()
                            Task { await uploadStory(image) }
                        } label: {
                            Text("Send to Story")
                                .font(.headline)
                                .padding(.horizontal, 28)
                                .padding(.vertical, 12)
                        }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.bottom, 40)
                    }
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .ignoresSafeArea()
    }

    private func requestAndStart() {
        let status = AVCaptureDevice.authorizationStatus(for: .video)
        if status == .authorized {
            camera.start()
        } else if status == .notDetermined {
            AVCaptureDevice.requestAccess(for: .video) { granted in
                if granted {
                    DispatchQueue.main.async { camera.start() }
                }
            }
        }
    }

    private func uploadStory(_ image: UIImage) async {
        isUploading = true
        let coord = locationManager.coordinate
        do {
            _ = try await appState.api.uploadStory(
                image: image,
                caption: nil,
                latitude: coord?.latitude,
                longitude: coord?.longitude
            )
            statusText = "Story uploaded"
            camera.capturedImage = nil
        } catch {
            statusText = "Upload failed"
        }
        isUploading = false
    }
}
