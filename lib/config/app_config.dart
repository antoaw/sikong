/// Konfigurasi global aplikasi UbiTrack.
class AppConfig {
  AppConfig._();

  static const String appName = 'UbiTrack';
  static const String appVersion = '1.7.0';
  static const int dbSchemaVersion = 7;

  /// Flag fitur model TFLite on-device.
  /// Tetap `false` selama file model `.tflite` belum dipasang di aplikasi,
  /// sehingga UI, PDF, dan Excel hanya menampilkan Label Manual petani.
  static const bool aiModelEnabled = false;

  /// Target bawaan jumlah foto per kategori untuk dataset pelatihan model.
  static const int defaultDatasetTargetPerClass = 100;

  /// Membersihkan catatan "(cek PPL)" dari nama varietas sebelum disimpan/dilaporkan.
  static String cleanVarietyName(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'\s*\(cek\s*PPL\)\s*', caseSensitive: false), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return cleaned.isEmpty ? 'Singkong Manis / Lokal' : cleaned;
  }
}
