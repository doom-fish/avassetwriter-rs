# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

## [0.15.1] - 2026-12-10

### Fixed

- Check `AVWOwnedPayload` and `T::Abi` pointer alignment before dereferencing in `binary::borrow_payload`.
- Replace the shared global `ISO8601DateFormatter` in `Metadata.swift` with per-call formatters.
- Synchronize export-session compatibility callback outputs with `NSLock`-guarded boxes and mark `kSuccessSentinel` `nonisolated(unsafe)`.

## [0.15.0] - 2026-12-09

### Changed

- Public Core Media and Core Video types use `apple-cf` 0.12.
- Require Rust 1.83 and `doom-fish-utils` 0.5.
- The encoding examples use `videotoolbox` 0.22.

### Fixed

- Metadata readers keep signed bytes as integers and recognize `CFBoolean` values as booleans. Integers outside the `i64` range return an error.

## [0.14.1] - 2026-12-02

### Fixed

- A binary in another package that uses this crate now starts on Apple silicon with the default deployment target. Before, it stopped at launch with `Library not loaded: @rpath/libswift_Concurrency.dylib`, because the rpaths of the build script apply only to the targets of this package. The Swift bridge now calls the completion-handler forms of the `AVAssetExportSession` duration and output file length estimate methods. It no longer uses the Swift concurrency library ([doom-fish/screencapturekit-rs#171](https://github.com/doom-fish/screencapturekit-rs/issues/171)).
- The build script no longer adds the `usr/lib/swift/macosx` directory of the Xcode toolchain as an rpath. That directory does not contain the Swift runtime libraries. The build script still searches it for the static Swift compatibility libraries ([doom-fish/screencapturekit-rs#171](https://github.com/doom-fish/screencapturekit-rs/issues/171)).
- The README tells how to build an `x86_64` binary for macOS 12.0. With the default `x86_64` target, macOS 10.12, the binary loads the Swift runtime through `@rpath` and stops at launch ([doom-fish/screencapturekit-rs#171](https://github.com/doom-fish/screencapturekit-rs/issues/171)).

## [0.14.0] - 2026-10-27

### Changed

- Replace all text transport with a shared C ABI for Rust and Swift.
- Give strings and arrays a pointer and a length, with explicit payload ownership.
- Replace the general-purpose settings value type with the native `PropertyValue` enum.
- Remove the serialization dependencies and traits.
- Update the coverage exclusions for the new storage and resumable-export APIs in the current SDK.

## [0.13.3] - 2026-10-26

### Fixed

- Build the Swift bridge with the default SwiftPM build engine and use its reported product directory.

## [0.13.2] - 2026-10-23

### Fixed

- The Swift bridge now supports macOS 12.0. HEVC 8K presets return an error before macOS 12.1.
- The audio track group handling setter returns an error before macOS 13.0.

## [0.13.1] - 2026-10-23

### Fixed

- `avassetwriter` and `avplayer` exported six C functions with the same names, for example `av_asset_release`. When a program linked the two crates, the linker kept only one copy. Thus one crate called the bridge code of the other crate. The bridge now exports these six functions with the prefix `avw_`. The functions in the `ffi` module keep their Rust names.

## [0.13.0] - 2026-09-24

### Security

- `Writer::create` and `ExportSession::export` ran `FileManager.removeItem`
  on the output path before writing and ignored its errors. That call removes
  directories recursively, so passing a folder deleted it, and an old file was
  gone even when writer creation then failed; the export path did this
  without any documentation. Nothing is removed any more: an existing output
  fails with `AVWriterError::OutputExists`, and only an explicit
  `OutputPolicy::ReplaceFile` replaces an existing regular file (never a
  directory, a symlink, or the export's own source).

### Fixed

- Misuse that AVFoundation answers with an Objective-C exception aborted the
  process: `start_session` twice, appending a sample whose media type doesn't
  match its input, a presentation time with a timescale of 0 or less, setters
  after writing starts, and the other documented throw conditions reachable
  from the safe API (input, group and adaptor creation, track associations,
  language codes, caption groups, regions and conformers, audio-mix volume
  times, `flush_segment` without a segment delegate, an export audio mix
  combined with alternate-track handling). These now return
  `AVWriterError::InvalidState` or `InvalidArgument`; values only AVFoundation
  can judge are checked inside an Objective-C `@try`.
- `start_session` reported `startWriting` failures as `WriterCreateFailed`
  instead of the documented `StartFailed`.
- `end_session` before the session starts or after it ended, and appends
  outside the session, return `InvalidState`.
- `append_audio_pcm` checks the byte count against the frame count,
  `add_audio_input_pcm` rejects sample rates that aren't positive and finite,
  and `add_video_input_pixel_buffer` rejects non-positive dimensions.
- `MetadataItem::with_lazy_value_loader` accepted a closure that isn't `Sync`,
  although copies of the lazy item share the loader and AVFoundation can call
  it from its own threads.
- Docs: README and COVERAGE say that `AVAssetReader` is not wrapped, and both
  coverage audits explain that their 100% is a declaration-level count over
  the writer/export headers.

### Changed

- **BREAKING:** every time is `apple_cf::cm::CMTime` and every range
  `CMTimeRange` (re-exported from the prelude) instead of `(i64, i32)` tuples
  and the crate's own `Time` / `TimeRange`. Times that must be numeric with a
  positive timescale are rejected with `InvalidArgument`.
- **BREAKING:** `Writer::create` and exports fail with
  `AVWriterError::OutputExists` when the output path exists instead of
  deleting it.
- **BREAKING:** `Writer::set_optimize_for_network_use` and
  `Writer::set_movie_fragment_interval_seconds` return `Result`.
- **BREAKING:** `Writer::add_caption_input` no longer accepts
  `MediaType::Subtitle`; AVFoundation's caption adaptor rejects subtitle
  inputs.
- **BREAKING:** `MetadataItem::with_lazy_value_loader` requires a
  `Send + Sync` closure.
- The Swift package has a second, Objective-C target
  (`AVAssetWriterObjCBridge`) that catches AVFoundation exceptions.
- In-family requirements are `apple-cf >=0.11, <0.12` and
  `doom-fish-utils >=0.4.1, <0.5` (tests use `videotoolbox >=0.21, <0.22`),
  and `rust-version` is 1.82 (was 1.76).

### Added

- `OutputPolicy`, `Writer::create_with_policy` and
  `ExportSession::{output_policy, set_output_policy}`.
- `AVWriterError::OutputExists`.

### Removed

- **BREAKING:** `avassetwriter::Time` and `avassetwriter::TimeRange`; use
  `CMTime` and `CMTimeRange`.

## [0.12.0] - 2026-09-07

### Added

- Retained `VideoCompositionRequest` handlers with direct source
  `CVPixelBuffer` / `CMSampleBuffer` access, render-context output allocation,
  asynchronous completion, and exactly-once frame/error/cancel operations.
- Explicit writer input-callback and segmented-output callback removal APIs.
- Metadata identity regression coverage and an export smoke path that performs
  frame processing from Rust.
- **Audio support** — `Writer::add_audio_input_pcm(sample_rate, channels, bits_per_sample)`
  configures an audio track and `Writer::append_audio_pcm` muxes interleaved
  little-endian signed-integer PCM bytes. AVAssetWriter transcodes to AAC at
  128 kbps internally for `.mp4` / `.m4v` containers.
- Smoke test `02_write_av_mp4` verifies the full pipeline:
  IOSurface → H.264 video + 48 kHz stereo PCM sine → AAC-muxed `.mp4`.
  ffprobe confirms two streams: H.264 High @ 640×480 / 2.0s and AAC LC stereo / 2.0s.

### Changed (breaking)

- Serialized complete writer/input/adaptor operations behind a reentrant native
  gate while retaining `Writer: Send + Sync`.
- Metadata clones, builders, filters, groups, writer/export round trips, and
  value requests now preserve retained native/lazy item identity. Native
  property builders use copy-on-write and authoritative loaded values.
- Composition request diagnostics now use versioned wire keys and copy/ack
  transfer. Failed transfer or parsing no longer discards the latest snapshot.
- Raised in-family requirements to `videotoolbox >=0.20, <0.21`,
  `apple-cf >=0.10, <0.11`, and `doom-fish-utils >=0.4, <0.5`, and migrated
  this crate to the current retained raw constructors.
- README quick-start example now demonstrates video + audio together.

### Fixed

- Deferred readiness, multipass, segmented-output, and async-stream userdata
  release until native removal and all active callback invocations complete,
  including teardown initiated from inside the callback.
- Corrected `sourceTrackIDs` / `sourceSampleDataTrackIDs` wire names.
- Avoided eager lazy-metadata resolution when constructing mutable date-range
  groups.
- Prevented writer terminal teardown from mutating the segment delegate after
  writing had started.
- Prevented invalid/non-numeric `end_session` and unsupported `flush_segment`
  calls from reaching exception-raising native preconditions.
- Restored the original five-argument
  `av_writer_input_ready_stream_subscribe` C ABI with caller-owned context and
  moved safe Rust teardown ownership to a separately named `_owned` symbol.
- Serialized video-composition and CI snapshot copy/decode/ack transactions so
  concurrent takers cannot both return the same generation; failed decoding
  remains retryable and lost acknowledgments are surfaced.

## [0.11.1] - 2026-06-06

### Fixed

- Contain panics when FFI releases a user closure.

## [0.11.0] - 2026-05-20

### Added

- `AsyncWriterInput::request_media_data_when_ready` plus `InputMediaDataReadyStream` for `AVAssetWriterInput.requestMediaDataWhenReady(on:using:)`.
- Updated the async example/README/docs to cover input-readiness streaming alongside the existing finish/export futures.
- Added async integration coverage for the new ready-stream wrapper and refreshed the coverage notes for writer-input readiness.

### Notes

- Phase 32 completeness + async sweep.
- Widened the local `videotoolbox` dev-dependency range to `<0.19` so validation resolves against the current sibling crate.

## [0.10.4] - 2026-05-20

- Widened `videotoolbox` dependency bound to `<0.18` so the new 0.17.x async-API release resolves cleanly.
- Added in-`src/` unit tests across `time`, `error`, `writer` (Tier 2 quality polish), providing fast `cargo test --lib` fail-fast signal alongside the existing integration tests under `tests/`.

## [0.10.3] - 2026-05-20

- Clippy hygiene sweep: cleared all `-D warnings` lints across the crate. No public API change.

## [0.10.2] - 2026-05-20

- Widen `doom-fish-utils` dependency bound to `<0.4` so the 0.3.x SPSC-ring release resolves cleanly. No source changes.

## [0.10.1] - 2026-05-19

- Bump MSRV from 1.70 to 1.76 to match fleet baseline.

## [0.10.0] - 2026-05-19

### Added

- Added inspection-focused wrappers for `AVComposition`, `AVCompositionTrack`, `AVCompositionTrackFormatDescriptionReplacement`, `AVCompositionTrackSegment`, and `AVAssetTrackSegment`.
- Added composition loading helpers from existing assets and file paths, segment enumeration, segment lookup by track time, sample-time mapping, and format-description replacement access.

### Changed

- Updated the coverage audit for the new composition family and bumped the crate version to `0.10.0`.

## [0.9.0] - 2026-05-19

### Added

- Added a real `Asset` wrapper for URL-backed and remote `AVAsset` loading/status/metadata inspection.
- Expanded the caption surface with `CaptionRegion`, `MutableCaptionRegion`, `MutableCaption`, `CaptionRuby`, `CaptionGrouper`, `CaptionFormatConformer`, `CaptionRenderer`, `CaptionConversionValidator`, and related warning/settings/value types.
- Expanded media-processing support with `MutableAudioMix`, `AudioMixInputParameters`, volume-ramp inspection, and request snapshot helpers for `AVAsynchronousVideoCompositionRequest` / `AVAsynchronousCIImageFilteringRequest`.
- Reworked metadata wrappers around `MetadataItem`, timed/date-range groups, and `MetadataItemValueRequest` so export and writer APIs use the richer object-backed surface.

## [0.8.6] - 2026-05-18

- Widen videotoolbox version bound to `<0.17` so 0.16.x resolves.

## [0.8.5] - 2026-05-18

- Widen apple-cf version bound to `<0.10` so 0.9.x resolves.

## [0.8.4] - 2026-05-18

- Widen videotoolbox version bound to `<0.16` so 0.15.x resolves.

## [0.8.3] - 2026-05-18

### Changed

- Re-exported `DropCallback` from `doom-fish-utils::ffi_callbacks` and removed the duplicate local FFI typedef.
- Widened the local `videotoolbox` dev-dependency range to `<0.15` so validation resolves against the current sibling crate version.

## [0.8.2] - 2026-05-18

- Widen videotoolbox version bound so the 0.x bump dep resolves. No source changes.

All notable changes to this project will be documented in this file.

## [0.8.1] - 2026-05-21

### Fixed

- **Panic safety across FFI boundary**: The three `extern "C"` callback
  trampolines in `callbacks.rs` (`ready_callback_trampoline`,
  `pass_description_callback_trampoline`, `segment_callback_trampoline`) now
  wrap user-closure invocations in `std::panic::catch_unwind`. Previously a
  panic in any user-supplied callback was undefined behaviour.
- **Panic safety in async completion callbacks**: The three `extern "C"`
  completion callbacks in `async_api.rs` (`writer_finish_cb`, `export_cb`,
  `compatible_file_types_cb`) are now wrapped with
  `doom_fish_utils::panic_safe::catch_user_panic`.
- **Missing `unsafe impl Send`**: Added explicit `unsafe impl Send` (with
  SAFETY rationale) for `ExportSession`, `OutputSettingsAssistant`,
  `MetadataItemFilter`, `AudioMix`, `VideoComposition`, and `VideoCompositor`.
  All wrap ARC-retained Obj-C pointers whose retain/release operations are
  atomic, making cross-thread moves safe; none implement `Sync` since
  AVFoundation types are not documented as thread-safe for concurrent access.
- **SAFETY comments**: Added `// SAFETY:` annotations to all previously
  un-annotated unsafe blocks in `callbacks.rs` and `async_api.rs`.
- **Broken intra-doc link**: Removed private `FileType::as_str` link in
  `Writer::create` doc comment (`cargo doc` was emitting a warning).
- **Cargo.toml version ranges**: Updated `apple-cf` constraint from
  `>=0.1.1, <0.8` to `>=0.7, <0.9` and `doom-fish-utils` from `"0.1"` to
  `">=0.1, <0.3"` per the `>=X.Y, <X.(Y+2)` policy.

## [0.8.0] - 2026-05-20

### Added

- **`async_api` module** (behind the `async` Cargo feature) — Tier-1 async
  wrappers for three `AVFoundation` completion-handler APIs using
  `doom_fish_utils::completion::AsyncCompletion`:
  - `AsyncWriter::finish(writer: Writer) → WriterFinishFuture` —
    async version of `AVAssetWriter.finishWritingWithCompletionHandler:`.
  - `AsyncExportSession::export(session: &ExportSession) → ExportFuture` —
    async version of `AVAssetExportSession.exportAsynchronouslyWithCompletionHandler:`
    (also covers the macOS 26.0+ `export(to:as:isolation:)` Swift concurrency
    projection of the same API).
  - `AsyncExportSession::compatible_file_types(session: &ExportSession) → CompatibleFileTypesFuture` —
    async version of `AVAssetExportSession.determineCompatibleFileTypesWithCompletionHandler:`.
- New Swift bridge file `swift-bridge/Sources/AVAssetWriterBridge/Async.swift`
  with three `@_cdecl` callback thunks.
- `examples/06_async_api.rs` demonstrating all three async futures with
  `pollster::block_on`.
- `tests/async_api_tests.rs` with four integration tests (happy path +
  error paths) for each future type.
- `doom-fish-utils` optional dependency (enabled by the `async` feature).
- `pollster = "0.3"` dev-dependency for running async examples/tests
  synchronously.

### Fixed

- `apple-cf` version constraint updated from `<0.7` to `<0.8` to unblock
  builds against `apple-cf-rs` 0.7.x.

### Notes

- `AVAssetWriterInput.requestMediaDataWhenReady(on:using:)` is a multi-fire
  handler (fires once per ready window) and is deferred to Tier 2 (Stream
  pattern).
- `AVOutputSettingsAssistant.compatibilityTest(forSourceFormat:completionHandler:)`
  does **not** exist in the AVFoundation SDK; `AVOutputSettingsAssistant` is a
  synchronous class with no completion-handler surface.

## [0.7.1] - 2026-05-16

### Added

- Lightweight `MetadataItemFilter`, `AudioMix`, `VideoComposition`, and `VideoCompositor` wrappers for `AVAssetExportSession` media-processing interop.
- `ExportSession::{metadata_item_filter,set_metadata_item_filter,audio_mix,set_audio_mix,video_composition,set_video_composition,custom_video_compositor}` plus a built-in passthrough `VideoCompositorClass` for custom-compositor round-trips.
- Extended export-session smoke coverage and example flow to exercise metadata filters, audio mixes, video compositions, and custom video compositor inspection.

### Changed

- `COVERAGE.md` / `COVERAGE_AUDIT.md` now report full top-level `AVAssetExportSession.h` coverage on macOS, with only deprecated or intentionally deferred rows remaining.

## [0.7.0] - 2026-05-16

### Added

- Safe `OutputSettingsAssistant` wrapper covering preset discovery, recommended audio/video settings dictionaries, recommended output file type, source format hints, and source frame-duration hints.
- Safe `ExportSession` wrapper covering export preset discovery, compatibility checks, output path/type configuration, progress/status/error readback, compatible file types, time-range/file-length estimates, metadata, temp-directory control, and synchronous export/cancel helpers.
- Tagged-pixel-buffer-group append support backed by Swift-native `CMTaggedBuffer` construction.
- New smoke examples `04_output_settings_smoke` and `05_export_session_smoke` plus new `output_settings_tests` / `export_session_tests` coverage.
- `COVERAGE.md` audit documenting the writer / output-settings / export-session surface against the current macOS SDK.

### Changed

- Expanded `VideoPreset` to cover all current `AVOutputSettingsPreset` variants visible on macOS.
- Split the Swift bridge into logical multi-file areas with every `.swift` file kept under ~500 lines.
- Refreshed README/docs to describe the new writer/export/output-settings surface.

## [0.6.0] - 2026-05-16

### Added

- Broad `AVAssetWriter` / `AVAssetWriterInput` surface expansion covering writer readback, writer configuration, generic input creation, metadata-track creation, caption/text inputs, input-state readback, track associations, multipass callbacks, and segmented-output configuration.
- Safe Rust models for `CMTime` / `CMTimeRange`, metadata payloads, caption payloads, segmented-output reports, and callback trampolines.
- Public readback types including `WriterStatus`, `MediaType`, `FileTypeProfile`, `InputGroupInfo`, `InputPassDescription`, `SegmentReport`, `SegmentTrackReport`, and `SegmentReportSampleInfo`.
- New smoke example `03_smoke_surface` covering multi-track, metadata, caption, and segmented-writer setup flows without requiring external media assets.
- Much stricter API-coverage tests that scan the split Swift bridge and require 100% coverable `AVAssetWriter` / `AVAssetWriterInput` header coverage.

### Changed

- Expanded `FileType` coverage to include the broader set of `AVFileType` constants exposed by current Apple SDKs.
- Quick-start docs and examples now write into `target/example-artifacts` instead of `/tmp`.
- Development baseline now uses the local `videotoolbox` `0.10.x` path dependency range.

## [0.5.0] - 2026-05-16

### Added

- Add input groups, network-use options and fragment intervals.

## [0.4.0] - 2026-05-16

### Added

- Add `AVOutputSettingsAssistant` preset support.

## [0.3.0] - 2026-05-16

### Added

- Add `AVAssetWriterInputPixelBufferAdaptor` for zero-copy `CVPixelBuffer` input.

## [0.2.0] - 2026-05-15

### Changed (BREAKING)

- `Writer::add_video_input_from_sample(*mut c_void)` →
  `add_video_input_from_sample(&apple_cf::cm::CMSampleBuffer)`. The opaque
  pointer overload is gone; pass the safe wrapper directly.
- `Writer::append_sample(InputId, *mut c_void)` →
  `append_sample(InputId, &apple_cf::cm::CMSampleBuffer)`.

### Added

- `apple-cf` as a regular dependency (with `cm` feature).

## Initial release

### Added

- Initial scaffold targeting `AVAssetWriter` with a single video track.
- `Writer::create` / `add_video_input_from_sample` / `start_session` /
  `append_sample` / `finish`.
- `FileType` enum (`Mp4`, `Mov`, `M4v`).
- `AVWriterError` covers create / start / append / finish / input-not-ready /
  invalid-argument / invalid-state failure modes.
- Swift bridge wraps `AVAssetWriter` + `AVAssetWriterInput`, hiding the
  Obj-C / KVO / async-completion-handler surface behind plain `@_cdecl`
  exports.
- Smoke test `01_write_mp4` muxes 60 H.264 frames produced by `videotoolbox`
  into a verified `.mp4` file end-to-end.
