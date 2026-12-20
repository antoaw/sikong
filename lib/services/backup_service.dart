import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';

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
        subject: 'Laporan UbiTrack',
      ),
    );
  }

  /// Membuka chat WhatsApp langsung ke nomor telepon tertentu (mis. tengkulak/anggota).
  static Future<void> openWhatsAppChat({
    required String phone,
    String message = '',
  }) async {
    var digits = phone.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0')) {
      digits = '62${digits.substring(1)}';
    }
    final encoded = Uri.encodeComponent(message);
    final uri = Uri.parse('https://wa.me/$digits?text=$encoded');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      if (message.isNotEmpty) {
        await shareText(message);
      }
    }
  }

  /// Membuka aplikasi telepon ke nomor tertentu (mis. PPL setempat).
  static Future<void> openPhoneCall(String phone) async {
    final digits = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (digits.isEmpty) return;
    final uri = Uri.parse('tel:$digits');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      // Abaikan jika perangkat tidak mendukung panggilan telepon
    }
  }

  static Future<void> shareText(String text, {String? subject}) async {
    await SharePlus.instance.share(
      ShareParams(
        text: text,
        subject: subject,
      ),
    );
  }

  /// Menyimpan file ke folder Download (atau Documents/UbiTrack_Exports) pada Windows
  /// lalu membuka File Explorer menunjuk file tersebut agar langsung mudah diakses di laptop.
  static Future<String> _saveAndRevealOnWindows({
    required String filename,
    required Uint8List bytes,
  }) async {
    Directory? targetDir;
    try {
      targetDir = await getDownloadsDirectory();
    } catch (_) {
      targetDir = null;
    }
    if (targetDir == null || !await targetDir.exists()) {
      final docs = await getApplicationDocumentsDirectory();
      targetDir = Directory(p.join(docs.path, 'UbiTrack_Exports'));
      if (!await targetDir.exists()) {
        await targetDir.create(recursive: true);
      }
    }
    final destPath = p.join(targetDir.path, filename);
    await File(destPath).writeAsBytes(bytes, flush: true);
    try {
      await Process.run('explorer.exe', ['/select,', destPath]);
    } catch (_) {
      // Abaikan bila gagal membuka Explorer
    }
    return destPath;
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
    if (Platform.isWindows) {
      await _saveAndRevealOnWindows(
        filename: filename,
        bytes: Uint8List.fromList(utf8.encode(content)),
      );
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

  /// Menyimpan snapshot backup JSON lokal permanen agar bisa di-restore 1 klik.
  static Future<String?> saveLocalBackupSnapshot({
    required String filename,
    required String jsonContent,
  }) async {
    if (kIsWeb) return null;
    final appDir = await getApplicationDocumentsDirectory();
    final backupDir = Directory(p.join(appDir.path, 'sikong_backups'));
    if (!await backupDir.exists()) {
      await backupDir.create(recursive: true);
    }
    final destPath = p.join(backupDir.path, filename);
    await File(destPath).writeAsString(jsonContent);
    return destPath;
  }

  static Future<List<File>> listLocalBackupSnapshots() async {
    if (kIsWeb) return [];
    final appDir = await getApplicationDocumentsDirectory();
    final backupDir = Directory(p.join(appDir.path, 'sikong_backups'));
    if (!await backupDir.exists()) return [];
    final files = backupDir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.json') || f.path.endsWith('.zip'))
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    return files;
  }

  /// Menghapus folder foto data uji (bedengan, keuangan, inventaris, hama)
  /// tanpa menghapus folder foto profil petani.
  static Future<void> clearTestPhotoFolders() async {
    if (kIsWeb) return;
    final appDir = await getApplicationDocumentsDirectory();
    const subfolders = [
      'sikong_bed_photos',
      'sikong_finance_photos',
      'sikong_inventory_photos',
      'sikong_ai_photos',
    ];
    for (final sub in subfolders) {
      final dir = Directory(p.join(appDir.path, sub));
      if (await dir.exists()) {
        try {
          await dir.delete(recursive: true);
        } catch (_) {
          // Abaikan bila sebagian file sedang dikunci OS
        }
      }
    }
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

    if (Platform.isWindows) {
      return _saveAndRevealOnWindows(filename: filename, bytes: bytes);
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
    int? uniqueIndex,
  }) async {
    if (kIsWeb) return sourcePath;
    final appDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(appDir.path, subfolder));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }
    // Jika foto sudah tersimpan permanen di folder aplikasi, tidak perlu salin ulang.
    final normalizedSource = p.normalize(sourcePath);
    final normalizedTargetDir = p.normalize(photosDir.path);
    if (normalizedSource.startsWith(normalizedTargetDir) &&
        File(sourcePath).existsSync()) {
      return sourcePath;
    }
    if (!File(sourcePath).existsSync()) {
      return sourcePath;
    }
    final ext = p.extension(sourcePath).isEmpty ? '.jpg' : p.extension(sourcePath);
    final safePrefix =
        prefix.replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_').toLowerCase();
    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final suffix = uniqueIndex != null ? '_$uniqueIndex' : '';
    final destPath =
        p.join(photosDir.path, '${safePrefix}_$timestamp$suffix$ext');
    await File(sourcePath).copy(destPath);
    return destPath;
  }

  /// Menyimpan daftar banyak foto sekaligus ke folder permanen lokal.
  static Future<List<PhotoAttachment>> persistPhotoAttachments({
    required List<PhotoAttachment> photos,
    required String subfolder,
    required String prefix,
  }) async {
    final result = <PhotoAttachment>[];
    for (var i = 0; i < photos.length; i++) {
      final item = photos[i];
      if (item.path.trim().isEmpty) continue;
      final savedPath = await savePhotoPermanently(
        sourcePath: item.path,
        subfolder: subfolder,
        prefix: prefix,
        uniqueIndex: i,
      );
      if (savedPath != null && savedPath.isNotEmpty) {
        result.add(item.copyWith(path: savedPath));
      }
    }
    return result;
  }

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
