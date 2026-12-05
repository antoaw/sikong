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

  /// Menyimpan foto tanaman sakit ke direktori permanen aplikasi
  /// agar tidak hilang dan siap dijadikan bahan latih AI di V2.
  static Future<String?> savePestPhotoPermanently({
    required String sourcePath,
    required String aiLabel,
  }) async {
    if (kIsWeb) return sourcePath;
    final appDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(appDir.path, 'sikong_ai_photos'));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final safeLabel = aiLabel.isEmpty ? 'belum_label' : aiLabel;
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final destPath = p.join(photosDir.path, '${safeLabel}_$timestamp$ext');
    await File(sourcePath).copy(destPath);
    return destPath;
  }
}
