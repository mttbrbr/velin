import AVFoundation
import CoreVideo
import Flutter
import Foundation
import UIKit

public final class VelinNativePlugin: NSObject, FlutterPlugin, NativeApi,
    FlutterTexture, AVCaptureVideoDataOutputSampleBufferDelegate,
    AVCapturePhotoCaptureDelegate, UIDocumentPickerDelegate {
  private let captureQueue = DispatchQueue(label: "app.velin.camera")
  private let imageQueue = DispatchQueue(label: "app.velin.images", qos: .userInitiated)
  private let analysisQueue = DispatchQueue(label: "app.velin.analysis", qos: .userInitiated)
  private let frameLock = NSLock()
  private let workLock = NSLock()
  private var imageBusy = false
  private var frame: CVPixelBuffer?
  private var detection: NativeDetection?
  private var lastAnalysis = 0.0
  private var analysisBusy = false
  private var analysisEpoch = 0
  private let session = AVCaptureSession()
  private let photoOutput = AVCapturePhotoOutput()
  private var device: AVCaptureDevice?
  private var camera: NativeCamera?
  private var textureId: Int64 = -1
  private weak var textures: FlutterTextureRegistry?
  private var pendingPhoto: CheckedContinuation<NativeImage, Error>?
  private var pendingOpen: CheckedContinuation<NativeCamera, Error>?
  private var openingSessionId = ""
  private var pendingDestination: URL?
  private var pendingSave: CheckedContinuation<Bool, Error>?

  init(textures: FlutterTextureRegistry) { self.textures = textures; super.init() }

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = VelinNativePlugin(textures: registrar.textures())
    NativeApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
    registrar.publish(instance)
  }

  private func failure(_ code: String) -> PigeonError {
    PigeonError(code: code, message: nil, details: nil)
  }
  func engineVersion() throws -> String { "velin-core/1;opencv/4.14.0" }

  func openCamera() async throws -> NativeCamera {
    let allowed: Bool
    switch AVCaptureDevice.authorizationStatus(for: .video) {
    case .authorized: allowed = true
    case .notDetermined: allowed = await AVCaptureDevice.requestAccess(for: .video)
    case .restricted: throw failure("permissionRestricted")
    default: allowed = false
    }
    guard allowed else { throw failure("permissionDenied") }
    return try await withCheckedThrowingContinuation { completion in
      captureQueue.async {
        do {
          if let camera = self.camera { completion.resume(returning: camera); return }
          guard self.pendingOpen == nil else { throw self.failure("resourceLimit") }
          guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
          else { throw self.failure("cameraUnavailable") }
          self.session.beginConfiguration()
          self.session.sessionPreset = .photo
          do {
            let input = try AVCaptureDeviceInput(device: device)
            guard self.session.canAddInput(input), self.session.canAddOutput(self.photoOutput)
            else { throw self.failure("cameraUnavailable") }
            self.session.addInput(input)
            self.session.addOutput(self.photoOutput)
            self.photoOutput.maxPhotoQualityPrioritization = .quality
            let dimensions = device.activeFormat.supportedMaxPhotoDimensions
            let eligible = dimensions.filter { Int64($0.width)*Int64($0.height) <= 16_000_000 }
            if let selected = eligible.max(by: { Int64($0.width)*Int64($0.height) < Int64($1.width)*Int64($1.height) }) {
              self.photoOutput.maxPhotoDimensions = selected
            }
            let video = AVCaptureVideoDataOutput()
            video.alwaysDiscardsLateVideoFrames = true
            video.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String:
              kCVPixelFormatType_420YpCbCr8BiPlanarFullRange]
            video.setSampleBufferDelegate(self, queue: self.captureQueue)
            guard self.session.canAddOutput(video) else { throw self.failure("cameraUnavailable") }
            self.session.addOutput(video)
            if let connection = video.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
              connection.videoRotationAngle = 90
            }
            if let connection = self.photoOutput.connection(with: .video), connection.isVideoRotationAngleSupported(90) {
              connection.videoRotationAngle = 90
            }
          } catch {
            self.session.inputs.forEach { self.session.removeInput($0) }
            self.session.outputs.forEach { self.session.removeOutput($0) }
            self.session.commitConfiguration()
            throw error
          }
          self.session.commitConfiguration()
          self.device = device
          DispatchQueue.main.sync { self.textureId = self.textures?.register(self) ?? -1 }
          self.openingSessionId = UUID().uuidString
          self.pendingOpen = completion
          self.frameLock.lock(); self.analysisEpoch += 1; self.frameLock.unlock()
          self.session.startRunning()
          self.captureQueue.asyncAfter(deadline: .now() + 10) {
            if let pending = self.pendingOpen {
              self.pendingOpen = nil
              pending.resume(throwing: self.failure("cameraUnavailable"))
              self.session.stopRunning()
              self.session.beginConfiguration()
              self.session.inputs.forEach { self.session.removeInput($0) }
              self.session.outputs.forEach { self.session.removeOutput($0) }
              self.session.commitConfiguration()
              DispatchQueue.main.sync {
                if self.textureId >= 0 { self.textures?.unregisterTexture(self.textureId) }
                self.textureId = -1
              }
            }
          }
        } catch { completion.resume(throwing: error) }
      }
    }
  }

  func closeCamera() async throws {
    await withCheckedContinuation { completion in
      captureQueue.async {
        self.session.stopRunning()
        self.session.beginConfiguration()
        self.session.inputs.forEach { self.session.removeInput($0) }
        self.session.outputs.forEach { self.session.removeOutput($0) }
        self.session.commitConfiguration()
        DispatchQueue.main.sync {
          if self.textureId >= 0 { self.textures?.unregisterTexture(self.textureId) }
          self.textureId = -1
        }
        self.camera = nil
        self.device = nil
        if let pending = self.pendingOpen {
          pending.resume(throwing: self.failure("interrupted")); self.pendingOpen = nil
        }
        self.frameLock.lock()
        self.frame = nil; self.detection = nil; self.analysisEpoch += 1
        self.frameLock.unlock()
        if let pending = self.pendingPhoto {
          pending.resume(throwing: self.failure("interrupted"))
          self.pendingPhoto = nil; self.pendingDestination = nil
        }
        completion.resume()
      }
    }
  }

  public func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
    frameLock.lock(); defer { frameLock.unlock() }
    return frame.map { Unmanaged.passRetained($0) }
  }
  public func captureOutput(_ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
      from connection: AVCaptureConnection) {
    guard let buffer = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
    guard textureId >= 0 else { return }
    if let completion = pendingOpen {
      let result = NativeCamera(textureId: textureId,
        width: Int64(CVPixelBufferGetWidth(buffer)), height: Int64(CVPixelBufferGetHeight(buffer)),
        rotation: 0, sessionId: openingSessionId)
      camera = result; pendingOpen = nil; completion.resume(returning: result)
    }
    frameLock.lock(); frame = buffer; frameLock.unlock()
    let texture = textureId
    DispatchQueue.main.async {
      if self.textureId == texture { self.textures?.textureFrameAvailable(texture) }
    }
    let now = ProcessInfo.processInfo.systemUptime
    workLock.lock(); let busy = imageBusy; workLock.unlock()
    if now-lastAnalysis >= 0.125 && !busy {
      frameLock.lock()
      if analysisBusy { frameLock.unlock(); return }
      analysisBusy = true
      let epoch = analysisEpoch
      frameLock.unlock()
      lastAnalysis = now
      analysisQueue.async {
        let result = VLImageEngine.detectBuffer(buffer)
        let next = result.map { NativeDetection(corners: ($0["corners"] as! [NSNumber]).map(\.doubleValue),
            score: ($0["score"] as! NSNumber).doubleValue) }
        self.frameLock.lock()
        if self.analysisEpoch == epoch { self.detection = next }
        self.analysisBusy = false
        self.frameLock.unlock()
      }
    }
  }
  func latestDetection() throws -> NativeDetection? {
    frameLock.lock(); defer { frameLock.unlock() }; return detection
  }
  func focus(x: Double, y: Double) async throws {
    guard x.isFinite, y.isFinite, (0...1).contains(x), (0...1).contains(y)
    else { throw failure("invalidGeometry") }
    try await withCheckedThrowingContinuation { (completion: CheckedContinuation<Void, Error>) in
      captureQueue.async {
        do {
          guard let device = self.device else { throw self.failure("cameraUnavailable") }
          try device.lockForConfiguration()
          defer { device.unlockForConfiguration() }
          // Back camera, portrait video coordinates -> device point of interest.
          let point = CGPoint(x: y, y: 1-x)
          if device.isFocusPointOfInterestSupported {
            device.focusPointOfInterest = point
            if device.isFocusModeSupported(.autoFocus) { device.focusMode = .autoFocus }
          }
          if device.isExposurePointOfInterestSupported {
            device.exposurePointOfInterest = point
            if device.isExposureModeSupported(.continuousAutoExposure) { device.exposureMode = .continuousAutoExposure }
          }
          completion.resume()
        } catch { completion.resume(throwing: error) }
      }
    }
  }
  func setTorch(enabled: Bool) async throws {
    try await withCheckedThrowingContinuation { (completion: CheckedContinuation<Void, Error>) in
      captureQueue.async {
        do {
          guard let device = self.device, device.hasTorch else { throw self.failure("unsupported") }
          try device.lockForConfiguration(); defer { device.unlockForConfiguration() }
          device.torchMode = enabled ? .on : .off
          completion.resume()
        } catch { completion.resume(throwing: error) }
      }
    }
  }
  private func owned(_ path: String) throws -> URL {
    let url = URL(fileURLWithPath: path).standardizedFileURL.resolvingSymlinksInPath()
    let roots = [FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0],
                 FileManager.default.temporaryDirectory,
                 FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]]
    guard roots.contains(where: { url.path.hasPrefix($0.standardizedFileURL.resolvingSymlinksInPath().path + "/") })
    else { throw failure("storage") }
    return url
  }
  func capture(destination: String) async throws -> NativeImage {
    let target = try owned(destination)
    return try await withCheckedThrowingContinuation { completion in
      captureQueue.async {
        guard self.camera != nil else { completion.resume(throwing: self.failure("cameraUnavailable")); return }
        guard self.pendingPhoto == nil else { completion.resume(throwing: self.failure("resourceLimit")); return }
        guard !FileManager.default.fileExists(atPath: target.path) else {
          completion.resume(throwing: self.failure("storage")); return
        }
        self.pendingPhoto = completion; self.pendingDestination = target
        let settings = AVCapturePhotoSettings(format: [AVVideoCodecKey: AVVideoCodecType.jpeg])
        settings.maxPhotoDimensions = self.photoOutput.maxPhotoDimensions
        settings.photoQualityPrioritization = .quality
        self.photoOutput.capturePhoto(with: settings, delegate: self)
      }
    }
  }
  public func photoOutput(_ output: AVCapturePhotoOutput, didFinishProcessingPhoto photo: AVCapturePhoto,
      error: Error?) {
    captureQueue.async {
      guard let completion = self.pendingPhoto, let target = self.pendingDestination else { return }
      self.pendingPhoto = nil; self.pendingDestination = nil
      self.imageQueue.async {
        do {
          if let error { throw error }
          guard let data = photo.fileDataRepresentation() else { throw self.failure("processing") }
          try data.write(to: target, options: [.atomic, .completeFileProtection])
          let handle = try FileHandle(forWritingTo: target)
          try handle.synchronize()
          try handle.close()
          var protected = target
          var values = URLResourceValues(); values.isExcludedFromBackup = true
          try protected.setResourceValues(values)
          let result = try VLImageEngine.inspect(target.path)
          completion.resume(returning: try self.image(result))
        } catch { completion.resume(throwing: error) }
      }
    }
  }
  public func photoOutput(_ output: AVCapturePhotoOutput,
      didFinishCaptureFor resolvedSettings: AVCaptureResolvedPhotoSettings, error: Error?) {
    guard let error else { return }
    captureQueue.async {
      if let completion = self.pendingPhoto {
        self.pendingPhoto = nil; self.pendingDestination = nil
        completion.resume(throwing: error)
      }
    }
  }
  private func image(_ raw: [AnyHashable: Any]?) throws -> NativeImage {
    guard let value = raw else { throw failure("processing") }
    return NativeImage(path: value["path"] as! String,
      width: (value["width"] as! NSNumber).int64Value,
      height: (value["height"] as! NSNumber).int64Value)
  }
  private func acquireWork() throws {
    workLock.lock()
    defer { workLock.unlock() }
    if imageBusy { throw failure("resourceLimit") }
    imageBusy = true
  }
  private func releaseWork() {
    workLock.lock(); imageBusy = false; workLock.unlock()
  }
  private func work<T>(_ operation: @escaping () throws -> T) async throws -> T {
    try acquireWork()
    defer { releaseWork() }
    return try await withCheckedThrowingContinuation { completion in
      imageQueue.async {
        do { completion.resume(returning: try operation()) }
        catch { completion.resume(throwing: error) }
      }
    }
  }
  func inspect(path: String) async throws -> NativeImage {
    let url = try owned(path)
    return try await work { try self.image(try VLImageEngine.inspect(url.path)) }
  }
  func detect(path: String) async throws -> NativeDetection? {
    let url = try owned(path)
    return try await work {
      let result = try VLImageEngine.detect(url.path)
      return result.map { NativeDetection(corners: ($0["corners"] as! [NSNumber]).map(\.doubleValue),
        score: ($0["score"] as! NSNumber).doubleValue) }
    }
  }
  func render(request: NativeRenderRequest) async throws -> NativeImage {
    let source = try owned(request.source), target = try owned(request.destination)
    try VLImageEngine.createJob(request.jobId)
    defer { try? VLImageEngine.releaseJob(request.jobId) }
    return try await work {
      let result = try VLImageEngine.render(source.path, destination: target.path,
        corners: request.corners.map { NSNumber(value: $0) }, rotation: Int(request.quarterTurns),
        preset: Int(request.preset), shadow: request.shadowStrength, scale: request.scale,
        quality: Int(request.quality), maxPixels: Int(request.maxPixels), job: request.jobId)
      var url = target
      var values = URLResourceValues(); values.isExcludedFromBackup = true
      try url.setResourceValues(values)
      return try self.image(result)
    }
  }
  func cancel(jobId: String) throws { try VLImageEngine.cancelJob(jobId) }
  func excludeFromBackup(directory: String) async throws {
    var url = try owned(directory)
    try await work {
      var values = URLResourceValues(); values.isExcludedFromBackup = true
      try url.setResourceValues(values)
    }
  }

  @MainActor
  func saveDocument(path: String) async throws -> Bool {
    let url = try owned(path)
    guard FileManager.default.fileExists(atPath: url.path) else { throw failure("storage") }
    guard pendingSave == nil else { throw failure("resourceLimit") }
    guard var presenter = UIApplication.shared.connectedScenes
      .compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController }).first
    else { throw failure("interrupted") }
    while let next = presenter.presentedViewController { presenter = next }
    // asCopy leaves the private export untouched; the picker writes the user's copy.
    let picker = UIDocumentPickerViewController(forExporting: [url], asCopy: true)
    picker.delegate = self
    return try await withCheckedThrowingContinuation { completion in
      pendingSave = completion
      presenter.present(picker, animated: true)
    }
  }
  public func documentPicker(_ controller: UIDocumentPickerViewController,
      didPickDocumentsAt urls: [URL]) {
    pendingSave?.resume(returning: true); pendingSave = nil
  }
  public func documentPickerWasCancelled(_ controller: UIDocumentPickerViewController) {
    pendingSave?.resume(returning: false); pendingSave = nil
  }
}
