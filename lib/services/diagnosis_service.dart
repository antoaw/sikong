import '../data/pest_rules_data.dart';

class DiagnosisMatch {
  final PestRule rule;
  final int matchedCount;
  final int scorePercent;

  const DiagnosisMatch({
    required this.rule,
    required this.matchedCount,
    required this.scorePercent,
  });
}

class DiagnosisService {
  DiagnosisService._();

  static List<DiagnosisMatch> diagnose(Set<String> selectedSymptomIds) {
    if (selectedSymptomIds.isEmpty) return [];

    final matches = <DiagnosisMatch>[];
    for (final rule in kPestRules) {
      final matched = rule.symptomIds
          .where((id) => selectedSymptomIds.contains(id))
          .length;
      if (matched == 0) continue;

      final coverage = matched / rule.symptomIds.length;
      final precision = matched / selectedSymptomIds.length;
      final blended = ((coverage * 0.7) + (precision * 0.3)) * 100;
      matches.add(
        DiagnosisMatch(
          rule: rule,
          matchedCount: matched,
          scorePercent: blended.round().clamp(1, 99),
        ),
      );
    }

    matches.sort((a, b) {
      final scoreCmp = b.scorePercent.compareTo(a.scorePercent);
      if (scoreCmp != 0) return scoreCmp;
      return b.matchedCount.compareTo(a.matchedCount);
    });
    return matches;
  }
}
