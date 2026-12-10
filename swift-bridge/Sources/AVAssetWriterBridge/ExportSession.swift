import AVAssetWriterObjCBridge
import AVFoundation
import CoreMedia
import CoreVideo
import Dispatch
import Foundation
import UniformTypeIdentifiers

private func exportAsset(from pathPtr: UnsafePointer<AVWString>) -> AVURLAsset {
    AVURLAsset(url: URL(fileURLWithPath: String(abi: pathPtr)))
}

@_cdecl("av_export_session_all_presets_payload")
public func av_export_session_all_presets_payload() -> UnsafeMutablePointer<AVWOwnedPayload>? {
    do {
        let presets = try AVAssetExportSession.allExportPresets().map { preset in
            guard let encoded = encodeExportPreset(preset) else {
                throw BridgeError.message("unknown AVAssetExportSession preset returned by the runtime: \(preset)")
            }
            return encoded
        }
        return makePayload(presets)
    } catch {
        return nil
    }
}

@_cdecl("av_export_session_compatible_presets_payload")
public func av_export_session_compatible_presets_payload(
    _ pathPtr: UnsafePointer<AVWString>
) -> UnsafeMutablePointer<AVWOwnedPayload>? {
    do {
        let presets = try AVAssetExportSession.exportPresets(compatibleWith: exportAsset(from: pathPtr)).map { preset in
            guard let encoded = encodeExportPreset(preset) else {
                throw BridgeError.message("unknown compatible export preset returned by the runtime: \(preset)")
            }
            return encoded
        }
        return makePayload(presets)
    } catch {
        return nil
    }
}

@_cdecl("av_export_session_determine_compatibility")
public func av_export_session_determine_compatibility(
    _ pathPtr: UnsafePointer<AVWString>,
    _ presetPtr: UnsafePointer<AVWString>,
    _ outputFileTypePtr: UnsafePointer<AVWString>?,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let presetRaw = String(abi: presetPtr)
    guard let preset = decodeExportPreset(presetRaw) else {
        outErrorMessage?.pointee = makePayload("unknown export preset '\(presetRaw)'")
        return AVW_INVALID_ARGUMENT
    }
    let outputFileType: AVFileType?
    if let outputFileTypePtr {
        let fileTypeRaw = String(abi: outputFileTypePtr)
        guard let decoded = decodeFileType(fileTypeRaw) else {
            outErrorMessage?.pointee = makePayload("unknown output file type '\(fileTypeRaw)'")
            return AVW_INVALID_ARGUMENT
        }
        outputFileType = decoded
    } else {
        outputFileType = nil
    }
    final class BoolBox: @unchecked Sendable {
        let lock = NSLock()
        var value = false
    }
    let semaphore = DispatchSemaphore(value: 0)
    let box = BoolBox()
    AVAssetExportSession.determineCompatibility(
        ofExportPreset: preset,
        with: exportAsset(from: pathPtr),
        outputFileType: outputFileType
    ) { isCompatible in
        box.lock.lock()
        box.value = isCompatible
        box.lock.unlock()
        semaphore.signal()
    }
    semaphore.wait()
    box.lock.lock()
    let compatible = box.value
    box.lock.unlock()
    return compatible ? 1 : 0
}

@_cdecl("av_export_session_create")
public func av_export_session_create(
    _ pathPtr: UnsafePointer<AVWString>,
    _ presetPtr: UnsafePointer<AVWString>,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> UnsafeMutableRawPointer? {
    let presetRaw = String(abi: presetPtr)
    guard let preset = decodeExportPreset(presetRaw) else {
        outErrorMessage?.pointee = makePayload("unknown export preset '\(presetRaw)'")
        return nil
    }
    guard let session = AVAssetExportSession(asset: exportAsset(from: pathPtr), presetName: preset) else {
        outErrorMessage?.pointee = makePayload("failed to create AVAssetExportSession for preset '\(presetRaw)'")
        return nil
    }
    return Unmanaged.passRetained(session).toOpaque()
}

@_cdecl("av_export_session_release")
public func av_export_session_release(_ sessionPtr: UnsafeMutableRawPointer?) {
    guard let sessionPtr else { return }
    Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).release()
}

@_cdecl("av_export_session_info_payload")
public func av_export_session_info_payload(
    _ sessionPtr: UnsafeMutableRawPointer
) -> UnsafeMutablePointer<AVWOwnedPayload>? {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    do {
        return makePayload(exportSessionInfoPayload(from: session))
    } catch {
        return nil
    }
}

@_cdecl("av_export_session_set_output_file_type")
public func av_export_session_set_output_file_type(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ outputFileTypePtr: UnsafePointer<AVWString>?,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    if let outputFileTypePtr {
        let raw = String(abi: outputFileTypePtr)
        guard let fileType = decodeFileType(raw) else {
            outErrorMessage?.pointee = makePayload("unknown output file type '\(raw)'")
            return AVW_INVALID_ARGUMENT
        }
        guard session.supportedFileTypes.contains(fileType) else {
            outErrorMessage?.pointee = makePayload("output file type '\(raw)' is not supported by this export session")
            return AVW_INVALID_ARGUMENT
        }
        session.outputFileType = fileType
    } else {
        session.outputFileType = nil
    }
    return AVW_OK
}

@_cdecl("av_export_session_set_output_path")
public func av_export_session_set_output_path(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ outputPathPtr: UnsafePointer<AVWString>?,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    session.outputURL = outputPathPtr.map { URL(fileURLWithPath: String(abi: $0)) }
    _ = outErrorMessage
    return AVW_OK
}

@_cdecl("av_export_session_set_should_optimize_for_network_use")
public func av_export_session_set_should_optimize_for_network_use(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ enabled: Bool,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    session.shouldOptimizeForNetworkUse = enabled
    _ = outErrorMessage
    return AVW_OK
}

@_cdecl("av_export_session_set_allows_parallelized_export")
public func av_export_session_set_allows_parallelized_export(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ enabled: Bool,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    guard #available(macOS 14.0, *) else {
        outErrorMessage?.pointee = makePayload("parallelized export requires macOS 14+")
        return AVW_INVALID_STATE
    }
    session.allowsParallelizedExport = enabled
    return AVW_OK
}

@_cdecl("av_export_session_export")
public func av_export_session_export(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    guard session.outputURL != nil else {
        outErrorMessage?.pointee = makePayload("export session outputURL must be set before export")
        return AVW_INVALID_STATE
    }
    guard session.outputFileType != nil else {
        outErrorMessage?.pointee = makePayload("export session outputFileType must be set before export")
        return AVW_INVALID_STATE
    }
    let semaphore = DispatchSemaphore(value: 0)
    session.exportAsynchronously {
        semaphore.signal()
    }
    semaphore.wait()
    switch session.status {
    case .completed:
        return AVW_OK
    case .failed:
        outErrorMessage?.pointee = makePayload(session.error?.localizedDescription ?? "export session failed")
        return AVW_FINISH_FAILED
    case .cancelled:
        outErrorMessage?.pointee = makePayload("export session cancelled")
        return AVW_FINISH_FAILED
    default:
        outErrorMessage?.pointee = makePayload("export session finished in unexpected state \(session.status.rawValue)")
        return AVW_INVALID_STATE
    }
}

@_cdecl("av_export_session_cancel")
public func av_export_session_cancel(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    session.cancelExport()
    _ = outErrorMessage
    return AVW_OK
}

@_cdecl("av_export_session_compatible_file_types_payload")
public func av_export_session_compatible_file_types_payload(
    _ sessionPtr: UnsafeMutableRawPointer
) -> UnsafeMutablePointer<AVWOwnedPayload>? {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    final class StringsBox: @unchecked Sendable {
        let lock = NSLock()
        var values: [String] = []
    }
    let semaphore = DispatchSemaphore(value: 0)
    let box = StringsBox()
    session.determineCompatibleFileTypes { fileTypes in
        let encoded = fileTypes.compactMap(encodeFileType)
        box.lock.lock()
        box.values = encoded
        box.lock.unlock()
        semaphore.signal()
    }
    semaphore.wait()
    box.lock.lock()
    let compatibleFileTypes = box.values
    box.lock.unlock()
    do {
        return makePayload(compatibleFileTypes)
    } catch {
        return nil
    }
}

@_cdecl("av_export_session_set_time_range")
public func av_export_session_set_time_range(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ startValue: Int64,
    _ startTimescale: Int32,
    _ startKind: Int32,
    _ durationValue: Int64,
    _ durationTimescale: Int32,
    _ durationKind: Int32,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    session.timeRange = CMTimeRange(
        start: cmTime(value: startValue, timescale: startTimescale, kind: startKind),
        duration: cmTime(value: durationValue, timescale: durationTimescale, kind: durationKind)
    )
    _ = outErrorMessage
    return AVW_OK
}

@_cdecl("av_export_session_set_file_length_limit")
public func av_export_session_set_file_length_limit(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ limit: Int64,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    session.fileLengthLimit = limit
    _ = outErrorMessage
    return AVW_OK
}

private final class ExportEstimate<Value: Sendable>: @unchecked Sendable {
    private let completion = DispatchSemaphore(value: 0)
    private var result: Result<Value, Error> = .failure(BridgeError.message("missing export estimate"))

    func complete(_ value: Value, error: Error?) {
        result = error.map { .failure($0) } ?? .success(value)
        completion.signal()
    }

    func wait() throws -> Value {
        completion.wait()
        return try result.get()
    }
}

@_cdecl("av_export_session_estimated_maximum_duration_payload")
public func av_export_session_estimated_maximum_duration_payload(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> UnsafeMutablePointer<AVWOwnedPayload>? {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    let estimate = ExportEstimate<CMTime>()
    session.estimateMaximumDuration { duration, error in
        estimate.complete(duration, error: error)
    }
    do {
        return makePayload(encodeTime(try estimate.wait()))
    } catch {
        outErrorMessage?.pointee = makePayload(error.localizedDescription)
        return nil
    }
}

@_cdecl("av_export_session_estimated_output_file_length")
public func av_export_session_estimated_output_file_length(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int64 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    let estimate = ExportEstimate<Int64>()
    session.estimateOutputFileLength { length, error in
        estimate.complete(length, error: error)
    }
    do {
        return try estimate.wait()
    } catch {
        outErrorMessage?.pointee = makePayload(error.localizedDescription)
        return Int64.min
    }
}

@_cdecl("av_export_session_set_metadata_payload")
public func av_export_session_set_metadata_payload(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ metadataPayload: UnsafePointer<AVWArray>,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    do {
        let payload = try readPayload(metadataPayload, as: [MetadataItemPayload].self)
        session.metadata = try payload.map(avMetadataItem)
        return AVW_OK
    } catch {
        outErrorMessage?.pointee = makePayload(error.localizedDescription)
        return AVW_INVALID_ARGUMENT
    }
}

@_cdecl("av_export_session_metadata")
public func av_export_session_metadata(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> UnsafeMutableRawPointer? {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    _ = outErrorMessage
    return retainedMetadataItemArray(session.metadata ?? [])
}

@_cdecl("av_export_session_set_metadata_items")
public func av_export_session_set_metadata_items(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ itemPointers: UnsafePointer<UnsafeMutableRawPointer?>?,
    _ itemCount: Int,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    do {
        session.metadata = try metadataItems(from: itemPointers, count: itemCount)
        return AVW_OK
    } catch {
        outErrorMessage?.pointee = makePayload(error.localizedDescription)
        return AVW_INVALID_ARGUMENT
    }
}

@_cdecl("av_export_session_metadata_item_filter")
public func av_export_session_metadata_item_filter(
    _ sessionPtr: UnsafeMutableRawPointer
) -> UnsafeMutableRawPointer? {
    guard #available(macOS 10.9, *) else {
        return nil
    }
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    guard let filter = session.metadataItemFilter else {
        return nil
    }
    return Unmanaged.passRetained(filter).toOpaque()
}

@_cdecl("av_export_session_set_metadata_item_filter")
public func av_export_session_set_metadata_item_filter(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ filterPtr: UnsafeMutableRawPointer?,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    guard #available(macOS 10.9, *) else {
        outErrorMessage?.pointee = makePayload("metadata filters require macOS 10.9+")
        return AVW_INVALID_STATE
    }
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    session.metadataItemFilter = filterPtr.map { Unmanaged<AVMetadataItemFilter>.fromOpaque($0).takeUnretainedValue() }
    return AVW_OK
}

@_cdecl("av_export_session_audio_mix")
public func av_export_session_audio_mix(
    _ sessionPtr: UnsafeMutableRawPointer
) -> UnsafeMutableRawPointer? {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    guard let audioMix = session.audioMix else {
        return nil
    }
    return Unmanaged.passRetained(audioMix).toOpaque()
}

@_cdecl("av_export_session_set_audio_mix")
public func av_export_session_set_audio_mix(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ audioMixPtr: UnsafeMutableRawPointer?,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    if #available(macOS 13.0, *) {
        guard audioMixPtr == nil || !session.audioTrackGroupHandling.contains(.preserveAlternateTracks) else {
            outErrorMessage?.pointee = makePayload(
                "an audio mix cannot be combined with preserve-alternate-tracks audio track group handling"
            )
            return AVW_INVALID_STATE
        }
    }
    session.audioMix = audioMixPtr.map { Unmanaged<AVAudioMix>.fromOpaque($0).takeUnretainedValue() }
    return AVW_OK
}

@_cdecl("av_export_session_video_composition")
public func av_export_session_video_composition(
    _ sessionPtr: UnsafeMutableRawPointer
) -> UnsafeMutableRawPointer? {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    guard let composition = session.videoComposition else {
        return nil
    }
    return Unmanaged.passRetained(composition).toOpaque()
}

@_cdecl("av_export_session_set_video_composition")
public func av_export_session_set_video_composition(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ compositionPtr: UnsafeMutableRawPointer?,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    session.videoComposition = compositionPtr.map {
        Unmanaged<AVVideoComposition>.fromOpaque($0).takeUnretainedValue()
    }
    _ = outErrorMessage
    return AVW_OK
}

@_cdecl("av_export_session_custom_video_compositor")
public func av_export_session_custom_video_compositor(
    _ sessionPtr: UnsafeMutableRawPointer
) -> UnsafeMutableRawPointer? {
    guard #available(macOS 10.9, *) else {
        return nil
    }
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    guard let compositor = session.customVideoCompositor as? NSObject else {
        return nil
    }
    return Unmanaged.passRetained(compositor).toOpaque()
}

@_cdecl("av_export_session_set_can_perform_multiple_passes_over_source_media_data")
public func av_export_session_set_can_perform_multiple_passes_over_source_media_data(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ enabled: Bool,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    session.canPerformMultiplePassesOverSourceMediaData = enabled
    _ = outErrorMessage
    return AVW_OK
}

@_cdecl("av_export_session_set_directory_for_temporary_files")
public func av_export_session_set_directory_for_temporary_files(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ pathPtr: UnsafePointer<AVWString>?,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    session.directoryForTemporaryFiles = pathPtr.map { URL(fileURLWithPath: String(abi: $0)) }
    _ = outErrorMessage
    return AVW_OK
}

@_cdecl("av_export_session_set_audio_track_group_handling")
public func av_export_session_set_audio_track_group_handling(
    _ sessionPtr: UnsafeMutableRawPointer,
    _ handlingRaw: UInt64,
    _ outErrorMessage: UnsafeMutablePointer<UnsafeMutablePointer<AVWOwnedPayload>?>?
) -> Int32 {
    guard #available(macOS 13.0, *) else {
        outErrorMessage?.pointee = makePayload("audio track group handling requires macOS 13.0 or later")
        return AVW_INVALID_STATE
    }
    let session = Unmanaged<AVAssetExportSession>.fromOpaque(sessionPtr).takeUnretainedValue()
    guard let raw = UInt(exactly: handlingRaw) else {
        outErrorMessage?.pointee = makePayload("audio track group handling \(handlingRaw) is out of range")
        return AVW_INVALID_ARGUMENT
    }
    let handling = AVAssetTrackGroupOutputHandling(rawValue: raw)
    guard session.audioMix == nil || !handling.contains(.preserveAlternateTracks) else {
        outErrorMessage?.pointee = makePayload(
            "preserve-alternate-tracks audio track group handling cannot be combined with an audio mix"
        )
        return AVW_INVALID_STATE
    }
    session.audioTrackGroupHandling = handling
    return AVW_OK
}
