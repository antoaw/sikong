import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class PhotoQualityResult {
  final bool isOk;
  final bool isTooDark;
  final bool isTooBright;
  final bool isBlurry;
  final double averageLuminance;
  final double laplacianVariance;
  final String message;

  const PhotoQualityResult({
    required this.isOk,
    required this.isTooDark,
    required this.isTooBright,
    required this.isBlurry,
    required this.averageLuminance,
    required this.laplacianVariance,
    required this.message,
  });
}

/// Pengecekan kualitas foto otomatis (gelap, silau, buram via varians Laplacian)
/// dan kompresi foto kamera scan maksimal 1600 px sisi terpanjang (100% offline).
class PhotoQualityService {
  PhotoQualityService._();

  static const double darkThreshold = 42.0;
  static const double brightThreshold = 222.0;
  static const double blurThreshold = 65.0;

  /// Menganalisis kecerahan dan ketajaman foto secara ringan pada resolusi kerja 160px.
  static PhotoQualityResult analyzeImageBytes(Uint8List bytes) {
    final decoded = img.decodeImage(bytes);
    if (decoded == null) {
      return const PhotoQualityResult(
        isOk: false,
        isTooDark: false,
        isTooBright: false,
        isBlurry: true,
        averageLuminance: 0,
        laplacianVariance: 0,
        message: 'Foto tidak dapat dibaca. Coba ambil ulang.',
      );
    }

    // Perkecil ke maksimal 160px agar sangat cepat di HP spesifikasi rendah
    final working = decoded.width > decoded.height
        ? img.copyResize(decoded, width: decoded.width > 160 ? 160 : decoded.width)
        : img.copyResize(
            decoded,
            height: decoded.height > 160 ? 160 : decoded.height,
          );

    final w = working.width;
    final h = working.height;
    final gray = Float64List(w * h);
    var lumSum = 0.0;

    for (var y = 0; y < h; y++) {
      for (var x = 0; x < w; x++) {
        final px = working.getPixel(x, y);
        final lum = 0.299 * px.r + 0.587 * px.g + 0.114 * px.b;
        gray[y * w + x] = lum;
        lumSum += lum;
      }
    }

    final avgLum = (w * h) > 0 ? lumSum / (w * h) : 0.0;

    // Hitung varians operator Laplacian 4-tetangga pada area dalam gambar
    var lapSum = 0.0;
    var lapSqSum = 0.0;
    var count = 0;
    for (var y = 1; y < h - 1; y++) {
      for (var x = 1; x < w - 1; x++) {
        final idx = y * w + x;
        final lap = (gray[idx - w] +
                gray[idx + w] +
                gray[idx - 1] +
                gray[idx + 1]) -
            4.0 * gray[idx];
        lapSum += lap;
        lapSqSum += lap * lap;
        count++;
      }
    }

    final meanLap = count > 0 ? lapSum / count : 0.0;
    final variance =
        count > 0 ? ((lapSqSum / count) - (meanLap * meanLap)).abs() : 0.0;

    final tooDark = avgLum < darkThreshold;
    final tooBright = avgLum > brightThreshold;
    final blurry = variance < blurThreshold;

    String msg = 'Foto cukup jelas dan siap digunakan.';
    if (tooDark) {
      msg =
          'Terlalu gelap, cari tempat lebih terang atau nyalakan senter (flash).';
    } else if (tooBright) {
      msg =
          'Terlalu terang atau silau, hindari sinar matahari langsung pada daun.';
    } else if (blurry) {
      msg =
          'Foto tampak buram, tahan HP stabil dengan jarak sekitar 30 cm lalu fokuskan pada gejala.';
    }

    return PhotoQualityResult(
      isOk: !tooDark && !tooBright && !blurry,
      isTooDark: tooDark,
      isTooBright: tooBright,
      isBlurry: blurry,
      averageLuminance: avgLum,
      laplacianVariance: variance,
      message: msg,
    );
  }

  /// Kompresi foto maksimal 1600 px di sisi terpanjang agar hemat ruang di HP.
  static Uint8List compressScanBytes(
    Uint8List rawBytes, {
    int maxLongestSide = 1600,
    int jpegQuality = 82,
  }) {
    final decoded = img.decodeImage(rawBytes);
    if (decoded == null) return rawBytes;
    var processed = decoded;
    final longest =
        decoded.width > decoded.height ? decoded.width : decoded.height;
    if (longest > maxLongestSide) {
      if (decoded.width >= decoded.height) {
        processed = img.copyResize(decoded, width: maxLongestSide);
      } else {
        processed = img.copyResize(decoded, height: maxLongestSide);
      }
    }
    return Uint8List.fromList(img.encodeJpg(processed, quality: jpegQuality));
  }

  static Future<String> saveCompressedScanPhoto({
    required Uint8List rawBytes,
    required String manualLabel,
  }) async {
    final compressed = compressScanBytes(rawBytes);
    final appDir = await getApplicationDocumentsDirectory();
    final photosDir = Directory(p.join(appDir.path, 'sikong_ai_photos'));
    if (!await photosDir.exists()) {
      await photosDir.create(recursive: true);
    }
    final safePrefix = (manualLabel.isEmpty ? 'belum_pasti' : manualLabel)
        .replaceAll(RegExp(r'[^a-zA-Z0-9_-]'), '_')
        .toLowerCase();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final destPath = p.join(photosDir.path, 'scan_${safePrefix}_$ts.jpg');
    await File(destPath).writeAsBytes(compressed, flush: true);
    return destPath;
  }
}
