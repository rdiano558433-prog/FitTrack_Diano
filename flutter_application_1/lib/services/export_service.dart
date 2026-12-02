import 'dart:io';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

class ExportService {
  static String _esc(Object? v) {
    final s = v?.toString() ?? '';
    return s.contains(',') || s.contains('"') || s.contains('\n') ? '"${s.replaceAll('"', '""')}"' : s;
  }

  /// Writes a CSV file and opens the Android share sheet (save to Drive, email, etc.).
  static Future<void> shareCsv(String name, List<String> headers, List<List<Object?>> rows) async {
    final buf = StringBuffer()..writeln(headers.map(_esc).join(','));
    for (final r in rows) {
      buf.writeln(r.map(_esc).join(','));
    }
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/$name.csv');
    await file.writeAsString(buf.toString());
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path, mimeType: 'text/csv')], subject: name));
  }
}
