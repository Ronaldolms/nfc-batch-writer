import 'file_downloader_stub.dart'
    if (dart.library.js_interop) 'file_downloader_web.dart' as impl;

/// Triggers a browser file download on Web (including iOS Safari).
/// Returns `true` if a file download was triggered, or `false` on native platforms.
bool downloadTextFile({
  required String filename,
  required String content,
  String mimeType = 'text/csv;charset=utf-8',
}) {
  return impl.downloadTextFileImpl(
    filename: filename,
    content: content,
    mimeType: mimeType,
  );
}
