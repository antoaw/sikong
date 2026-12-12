import '../config/app_config.dart';
import '../data/pest_rules_data.dart';
import 'diagnosis_service.dart';

/// Hasil dugaan awal deteksi hama/penyakit.
/// Catatan: Selama model TFLite belum tersedia (`AppConfig.aiModelEnabled == false`),
/// tidak ada label AI maupun angka keyakinan AI yang ditampilkan ke pengguna.
class PestDetectionResult {
  final PestRule rule;
  final int matchedSymptomCount;
  final bool isRuleBased;

  const PestDetectionResult({
    required this.rule,
    required this.matchedSymptomCount,
    this.isRuleBased = true,
  });
}

/// Kontrak detektor hama/penyakit yang siap pakai saat model TFLite tersedia nanti.
abstract class PestDetector {
  String get name;
  bool get isActive;

  List<PestDetectionResult> detect({
    required Set<String> symptoms,
    String? imagePath,
  });
}

/// Implementasi aktif (Tahap A): berbasis aturan gejala manual petani, 100% offline.
class RuleBasedDetector implements PestDetector {
  const RuleBasedDetector();

  @override
  String get name => 'Diagnosa Gejala (Aturan Manual)';

  @override
  bool get isActive => true;

  @override
  List<PestDetectionResult> detect({
    required Set<String> symptoms,
    String? imagePath,
  }) {
    final matches = DiagnosisService.diagnose(symptoms);
    return matches
        .map(
          (m) => PestDetectionResult(
            rule: m.rule,
            matchedSymptomCount: m.matchedCount,
            isRuleBased: true,
          ),
        )
        .toList();
  }
}

/// Placeholder siap pakai untuk model TFLite di masa depan.
/// Nonaktif selama `AppConfig.aiModelEnabled == false`.
class TfliteDetector implements PestDetector {
  const TfliteDetector();

  @override
  String get name => 'Deteksi Kamera TFLite (Belum Aktif)';

  @override
  bool get isActive => AppConfig.aiModelEnabled;

  @override
  List<PestDetectionResult> detect({
    required Set<String> symptoms,
    String? imagePath,
  }) {
    if (!isActive) return const [];
    // Implementasi inferensi TFLite akan ditambahkan setelah file .tflite dilatih.
    return const [];
  }
}

class PestDetectorRegistry {
  PestDetectorRegistry._();

  static PestDetector get activeDetector {
    if (AppConfig.aiModelEnabled) {
      return const TfliteDetector();
    }
    return const RuleBasedDetector();
  }
}
