import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class BackupService {
  BackupService._();

  static Future<void> shareToWhatsApp(String text) async {
    final encoded = Uri.encodeComponent(text);
    final waUri = Uri.parse('https://wa.me/?text=$encoded');
    try {
      final launched = await launchUrl(
        waUri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) return;
    } catch (_) {
      // Fallback ke share sheet Android
    }
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: 'Laporan SiKong',
      ),
    );
  }

  static Future<void> shareText(String text, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: subject,
      ),
    );
  }

  static Future<void> shareFileContent({
    required String filename,
    required String content,
    required String message,
  }) async {
    if (kIsWeb) {
      await shareText(content, subject: filename);
      return;
    }
    final dir = await getTemporaryDirectory();
    final filePath = p.join(dir.path, filename);
    final file = File(filePath);
    await file.writeAsString(content);
    await SharePlus.instance.share(
      ShareParams(
        text: message,
        subject: filename,
        files: [XFile(filePath)],
      ),
    );
  }

  /// Menyimpan bytes (PDF / Excel .xlsx) ke file sementara lalu membukakan
  /// share sheet Android agar bisa langsung dikirim ke WhatsApp atau disimpan.
  static Future<String> shareBinaryFile({
    required String filename,
    required Uint8List bytes,
    required String message,
    String? mimeType,
  }) async {
    if (kIsWeb) {
      await SharePlus.instance.share(
        ShareParams(
          text: message,
          subject: filename,
          files: [
            XFile.fromData(
              bytes,
              name: filename,
              mimeType: mimeType,
            ),
          ],
        ),
      );
      return filename;
    }

    final dir = await getTemporaryDirectory();
    final filePath = p.join(dir.path, filename);
    final file = File(filePath);
    await file.writeAsBytes(bytes, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        text: message,
        subject: filename,
        files: [XFile(filePath, mimeType: mimeType)],
      ),
    );
    return filePath;
  }

  /// Menyimpan foto ke direktori permanen lokal aplikasi.
  static Future<String?> savePhotoPermanently({
    required String sourcePath,
    required String subfolder,
    required String prefix,
  }) async {
    if (kIsWeb) return sourcePath;
    final appDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(appDir.path, subfolder));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final safePrefix =
        prefix.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_').toLowerCase();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final destPath = p.join(photosDir.path, '${safePrefix}_$timestamp$ext');
    await File(sourcePath).copy(destPath);
    return destPath;
  }

  /// Menyimpan foto tanaman sakit ke direktori permanen aplikasi
  /// agar tidak hilang dan siap dijadikan bahan latih AI di V2.
  static Future<String?> savePestPhotoPermanently({
    required String sourcePath,
    required String aiLabel,
  }) {
    return savePhotoPermanently(
      sourcePath: sourcePath,
      subfolder: 'sikong_ai_photos',
      prefix: aiLabel.isEmpty ? 'belum_label' : aiLabel,
    );
  }
}
