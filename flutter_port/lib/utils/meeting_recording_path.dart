import 'meeting_recording_path_stub.dart'
    if (dart.library.io) 'meeting_recording_path_io.dart' as impl;

/// Creates a temporary file path for WAV recording on IO platforms,
/// or returns an empty string on Web where the recorder produces a blob URL.
Future<String> createTempMeetingRecordingPath(String filename) =>
    impl.createTempMeetingRecordingPath(filename);

/// Deletes a temporary recording file if it exists on IO platforms.
Future<void> deleteTempMeetingRecordingPath(String? path) =>
    impl.deleteTempMeetingRecordingPath(path);
