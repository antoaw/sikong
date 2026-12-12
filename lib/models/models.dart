import 'dart:convert';
import '../config/app_config.dart';

class PhotoAttachment {
  final String path;
  final String caption;
  final DateTime takenAt;

  const PhotoAttachment({
    required this.path,
    this.caption = '',
    required this.takenAt,
  });

  PhotoAttachment copyWith({
    String? path,
    String? caption,
    DateTime? takenAt,
  }) {
    return PhotoAttachment(
      path: path ?? this.path,
      caption: caption ?? this.caption,
      takenAt: takenAt ?? this.takenAt,
    );
  }

  Map<String, dynamic> toMap() => {
        'path': path,
        'caption': caption,
        'taken_at': takenAt.toIso8601String(),
      };

  factory PhotoAttachment.fromMap(Map<String, dynamic> map) {
    final rawDate = map['taken_at'] as String?;
    return PhotoAttachment(
      path: (map['path'] as String?) ?? '',
      caption: (map['caption'] as String?) ?? '',
      takenAt: rawDate != null && rawDate.isNotEmpty
          ? (DateTime.tryParse(rawDate) ?? DateTime.now())
          : DateTime.now(),
    );
  }

  static List<PhotoAttachment> decodeList(
    String? rawJson, {
    String? fallbackPath,
    DateTime? fallbackDate,
  }) {
    if (rawJson != null && rawJson.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawJson);
        if (decoded is List) {
          final items = <PhotoAttachment>[];
          for (final entry in decoded) {
            if (entry is Map<String, dynamic>) {
              final att = PhotoAttachment.fromMap(entry);
              if (att.path.trim().isNotEmpty) items.add(att);
            } else if (entry is Map) {
              final att = PhotoAttachment.fromMap(
                Map<String, dynamic>.from(entry),
              );
              if (att.path.trim().isNotEmpty) items.add(att);
            } else if (entry is String && entry.trim().isNotEmpty) {
              items.add(
                PhotoAttachment(
                  path: entry,
                  takenAt: fallbackDate ?? DateTime.now(),
                ),
              );
            }
          }
          if (items.isNotEmpty) return items;
        }
      } catch (_) {
        // Fallback ke photo_path lama jika JSON rusak
      }
    }
    if (fallbackPath != null && fallbackPath.trim().isNotEmpty) {
      return [
        PhotoAttachment(
          path: fallbackPath.trim(),
          takenAt: fallbackDate ?? DateTime.now(),
        ),
      ];
    }
    return const [];
  }

  static String? encodeList(List<PhotoAttachment> photos) {
    if (photos.isEmpty) return null;
    return jsonEncode(photos.map((e) => e.toMap()).toList());
  }
}

class FarmerProfile {
  final String id;
  final String name;
  final String farmerGroup;
  final String village;
  final String timezone;
  final String? photoPath;
  final double totalLandHa;
  final String username;
  final String passwordHash;
  final bool requireLogin;
  final String updatedAt;
  final String? deletedAt;
  final String syncStatus;

  const FarmerProfile({
    required this.id,
    required this.name,
    required this.farmerGroup,
    required this.village,
    required this.timezone,
    this.photoPath,
    this.totalLandHa = 0.5,
    this.username = 'anto',
    this.passwordHash = '',
    this.requireLogin = false,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = 'pending',
  });

  FarmerProfile copyWith({
    String? name,
    String? farmerGroup,
    String? village,
    String? timezone,
    String? photoPath,
    bool clearPhotoPath = false,
    double? totalLandHa,
    String? username,
    String? passwordHash,
    bool? requireLogin,
    String? updatedAt,
    String? deletedAt,
    String? syncStatus,
  }) {
    return FarmerProfile(
      id: id,
      name: name ?? this.name,
      farmerGroup: farmerGroup ?? this.farmerGroup,
      village: village ?? this.village,
      timezone: timezone ?? this.timezone,
      photoPath: clearPhotoPath ? null : (photoPath ?? this.photoPath),
      totalLandHa: totalLandHa ?? this.totalLandHa,
      username: username ?? this.username,
      passwordHash: passwordHash ?? this.passwordHash,
      requireLogin: requireLogin ?? this.requireLogin,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'farmer_group': farmerGroup,
        'village': village,
        'timezone': timezone,
        'photo_path': photoPath,
        'total_land_ha': totalLandHa,
        'username': username,
        'password_hash': passwordHash,
        'require_login': requireLogin ? 1 : 0,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'sync_status': syncStatus,
      };

  factory FarmerProfile.fromMap(Map<String, dynamic> map) => FarmerProfile(
        id: map['id'] as String,
        name: map['name'] as String,
        farmerGroup: (map['farmer_group'] as String?) ?? '',
        village: (map['village'] as String?) ?? '',
        timezone: (map['timezone'] as String?) ?? 'Asia/Makassar',
        photoPath: map['photo_path'] as String?,
        totalLandHa: (map['total_land_ha'] as num?)?.toDouble() ?? 0.5,
        username: (map['username'] as String?) ?? 'anto',
        passwordHash: (map['password_hash'] as String?) ?? '',
        requireLogin: ((map['require_login'] as num?)?.toInt() ?? 0) == 1,
        updatedAt: map['updated_at'] as String,
        deletedAt: map['deleted_at'] as String?,
        syncStatus: (map['sync_status'] as String?) ?? 'pending',
      );
}

class Plot {
  final String id;
  final String farmerId;
  final String name;
  final double areaHa;
  final String soilType;
  final double? soilPh;
  final String locationNote;
  final String updatedAt;
  final String? deletedAt;
  final String syncStatus;

  const Plot({
    required this.id,
    required this.farmerId,
    required this.name,
    required this.areaHa,
    required this.soilType,
    this.soilPh,
    this.locationNote = '',
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = 'pending',
  });

  Plot copyWith({
    String? name,
    double? areaHa,
    String? soilType,
    double? soilPh,
    bool clearSoilPh = false,
    String? locationNote,
    String? updatedAt,
    String? deletedAt,
    String? syncStatus,
  }) {
    return Plot(
      id: id,
      farmerId: farmerId,
      name: name ?? this.name,
      areaHa: areaHa ?? this.areaHa,
      soilType: soilType ?? this.soilType,
      soilPh: clearSoilPh ? null : (soilPh ?? this.soilPh),
      locationNote: locationNote ?? this.locationNote,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'farmer_id': farmerId,
        'name': name,
        'area_ha': areaHa,
        'soil_type': soilType,
        'soil_ph': soilPh,
        'location_note': locationNote,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'sync_status': syncStatus,
      };

  factory Plot.fromMap(Map<String, dynamic> map) => Plot(
        id: map['id'] as String,
        farmerId: map['farmer_id'] as String,
        name: map['name'] as String,
        areaHa: (map['area_ha'] as num).toDouble(),
        soilType: (map['soil_type'] as String?) ?? 'Dugaan Ultisol',
        soilPh:
            map['soil_ph'] != null ? (map['soil_ph'] as num).toDouble() : null,
        locationNote: (map['location_note'] as String?) ?? '',
        updatedAt: map['updated_at'] as String,
        deletedAt: map['deleted_at'] as String?,
        syncStatus: (map['sync_status'] as String?) ?? 'pending',
      );
}

class PlantingCycle {
  final String id;
  final String plotId;
  final String name;
  final String variety;
  final int spacingRowCm;
  final int spacingColCm;
  final DateTime plantingDate;
  final String targetUsage;
  final String status; // 'aktif' | 'panen'
  final String updatedAt;
  final String? deletedAt;
  final String syncStatus;

  const PlantingCycle({
    required this.id,
    required this.plotId,
    required this.name,
    required this.variety,
    this.spacingRowCm = 100,
    this.spacingColCm = 80,
    required this.plantingDate,
    this.targetUsage = 'Pakan, Keripik & Jual Mentah',
    this.status = 'aktif',
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = 'pending',
  });

  int get ageInDays {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final start =
        DateTime(plantingDate.year, plantingDate.month, plantingDate.day);
    return today.difference(start).inDays;
  }

  DateTime get estimatedHarvestStart =>
      plantingDate.add(const Duration(days: 240));

  DateTime get estimatedHarvestEnd =>
      plantingDate.add(const Duration(days: 300));

  PlantingCycle copyWith({
    String? name,
    String? variety,
    int? spacingRowCm,
    int? spacingColCm,
    DateTime? plantingDate,
    String? targetUsage,
    String? status,
    String? updatedAt,
    String? deletedAt,
    String? syncStatus,
  }) {
    return PlantingCycle(
      id: id,
      plotId: plotId,
      name: name ?? this.name,
      variety: variety ?? this.variety,
      spacingRowCm: spacingRowCm ?? this.spacingRowCm,
      spacingColCm: spacingColCm ?? this.spacingColCm,
      plantingDate: plantingDate ?? this.plantingDate,
      targetUsage: targetUsage ?? this.targetUsage,
      status: status ?? this.status,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'plot_id': plotId,
        'name': name,
        'variety': variety,
        'spacing_row_cm': spacingRowCm,
        'spacing_col_cm': spacingColCm,
        'planting_date': plantingDate.toIso8601String(),
        'target_usage': targetUsage,
        'status': status,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'sync_status': syncStatus,
      };

  factory PlantingCycle.fromMap(Map<String, dynamic> map) => PlantingCycle(
        id: map['id'] as String,
        plotId: map['plot_id'] as String,
        name: map['name'] as String,
        variety: AppConfig.cleanVarietyName(
          (map['variety'] as String?) ?? 'Singkong Manis / Lokal',
        ),
        spacingRowCm: (map['spacing_row_cm'] as num?)?.toInt() ?? 100,
        spacingColCm: (map['spacing_col_cm'] as num?)?.toInt() ?? 80,
        plantingDate: DateTime.parse(map['planting_date'] as String),
        targetUsage:
            (map['target_usage'] as String?) ?? 'Pakan, Keripik & Jual Mentah',
        status: (map['status'] as String?) ?? 'aktif',
        updatedAt: map['updated_at'] as String,
        deletedAt: map['deleted_at'] as String?,
        syncStatus: (map['sync_status'] as String?) ?? 'pending',
      );
}

class ScheduleTask {
  final String id;
  final String cycleId;
  final String title;
  final String category; // persiapan | tanam | pupuk | rawat | hama | panen
  final DateTime dueDate;
  final DateTime? completedAt;
  final String notes;
  final bool isDone;
  final String status; // pending | done | cancelled
  final bool notifyEnabled;
  final int notificationId;
  final String updatedAt;
  final String? deletedAt;
  final String syncStatus;

  const ScheduleTask({
    required this.id,
    required this.cycleId,
    required this.title,
    required this.category,
    required this.dueDate,
    this.completedAt,
    this.notes = '',
    this.isDone = false,
    this.status = 'pending',
    this.notifyEnabled = true,
    required this.notificationId,
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = 'pending',
  });

  bool get isCancelled => status == 'cancelled';

  ScheduleTask copyWith({
    String? title,
    String? category,
    DateTime? dueDate,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    String? notes,
    bool? isDone,
    String? status,
    bool? notifyEnabled,
    int? notificationId,
    String? updatedAt,
    String? deletedAt,
    String? syncStatus,
  }) {
    final nextStatus = status ??
        (isDone != null
            ? (isDone ? 'done' : 'pending')
            : this.status);
    final nextDone = isDone ?? (nextStatus == 'done');
    return ScheduleTask(
      id: id,
      cycleId: cycleId,
      title: title ?? this.title,
      category: category ?? this.category,
      dueDate: dueDate ?? this.dueDate,
      completedAt:
          clearCompletedAt ? null : (completedAt ?? this.completedAt),
      notes: notes ?? this.notes,
      isDone: nextDone,
      status: nextStatus,
      notifyEnabled: notifyEnabled ?? this.notifyEnabled,
      notificationId: notificationId ?? this.notificationId,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'cycle_id': cycleId,
        'title': title,
        'category': category,
        'due_date': dueDate.toIso8601String(),
        'completed_at': completedAt?.toIso8601String(),
        'notes': notes,
        'is_done': isDone ? 1 : 0,
        'status': isDone ? 'done' : status,
        'notify_enabled': notifyEnabled ? 1 : 0,
        'notification_id': notificationId,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'sync_status': syncStatus,
      };

  factory ScheduleTask.fromMap(Map<String, dynamic> map) {
    final completedRaw = map['completed_at'] as String?;
    final doneFlag = ((map['is_done'] as num?)?.toInt() ?? 0) == 1;
    final rawStatus = (map['status'] as String?)?.trim() ?? '';
    final resolvedStatus = rawStatus.isNotEmpty
        ? rawStatus
        : (doneFlag ? 'done' : 'pending');
    return ScheduleTask(
      id: map['id'] as String,
      cycleId: map['cycle_id'] as String,
      title: map['title'] as String,
      category: (map['category'] as String?) ?? 'rawat',
      dueDate: DateTime.parse(map['due_date'] as String),
      completedAt: (completedRaw != null && completedRaw.isNotEmpty)
          ? DateTime.tryParse(completedRaw)
          : null,
      notes: (map['notes'] as String?) ?? '',
      isDone: doneFlag || resolvedStatus == 'done',
      status: resolvedStatus,
      notifyEnabled: ((map['notify_enabled'] as num?)?.toInt() ?? 1) == 1,
      notificationId: (map['notification_id'] as num?)?.toInt() ?? 1000,
      updatedAt: map['updated_at'] as String,
      deletedAt: map['deleted_at'] as String?,
      syncStatus: (map['sync_status'] as String?) ?? 'pending',
    );
  }
}

class FarmTransaction {
  final String id;
  final String cycleId;
  final String type; // 'expense' | 'income'
  final String category;
  final double amountIdr;
  final double weightKg;
  final String salesChannel;
  final String buyerName;
  final DateTime txDate;
  final String note;
  final List<PhotoAttachment> photos;
  final String updatedAt;
  final String? deletedAt;
  final String syncStatus;

  const FarmTransaction({
    required this.id,
    required this.cycleId,
    required this.type,
    required this.category,
    required this.amountIdr,
    this.weightKg = 0,
    this.salesChannel = '',
    this.buyerName = '',
    required this.txDate,
    this.note = '',
    this.photos = const [],
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = 'pending',
  });

  bool get isIncome => type == 'income';

  FarmTransaction copyWith({
    String? type,
    String? category,
    double? amountIdr,
    double? weightKg,
    String? salesChannel,
    String? buyerName,
    DateTime? txDate,
    String? note,
    List<PhotoAttachment>? photos,
    String? updatedAt,
    String? deletedAt,
    String? syncStatus,
  }) {
    return FarmTransaction(
      id: id,
      cycleId: cycleId,
      type: type ?? this.type,
      category: category ?? this.category,
      amountIdr: amountIdr ?? this.amountIdr,
      weightKg: weightKg ?? this.weightKg,
      salesChannel: salesChannel ?? this.salesChannel,
      buyerName: buyerName ?? this.buyerName,
      txDate: txDate ?? this.txDate,
      note: note ?? this.note,
      photos: photos ?? this.photos,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'cycle_id': cycleId,
        'type': type,
        'category': category,
        'amount_idr': amountIdr,
        'weight_kg': weightKg,
        'sales_channel': salesChannel,
        'buyer_name': buyerName,
        'tx_date': txDate.toIso8601String(),
        'note': note,
        'photos_json': PhotoAttachment.encodeList(photos),
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'sync_status': syncStatus,
      };

  factory FarmTransaction.fromMap(Map<String, dynamic> map) {
    final parsedDate = DateTime.parse(map['tx_date'] as String);
    return FarmTransaction(
      id: map['id'] as String,
      cycleId: map['cycle_id'] as String,
      type: map['type'] as String,
      category: map['category'] as String,
      amountIdr: (map['amount_idr'] as num).toDouble(),
      weightKg: (map['weight_kg'] as num?)?.toDouble() ?? 0,
      salesChannel: (map['sales_channel'] as String?) ?? '',
      buyerName: (map['buyer_name'] as String?) ?? '',
      txDate: parsedDate,
      note: (map['note'] as String?) ?? '',
      photos: PhotoAttachment.decodeList(
        map['photos_json'] as String?,
        fallbackDate: parsedDate,
      ),
      updatedAt: map['updated_at'] as String,
      deletedAt: map['deleted_at'] as String?,
      syncStatus: (map['sync_status'] as String?) ?? 'pending',
    );
  }
}

class PestLog {
  final String id;
  final String cycleId;
  final DateTime observedAt;
  final List<String> symptomIds;
  final String suspectedPest;
  final int matchScore;
  final String? photoPath;
  final List<PhotoAttachment> photos;
  final String aiLabel;
  final String manualLabel;
  final String plantPart;
  final int plantAgeDays;
  final String weather;
  final int symptomAgeDays;
  final String actionTaken;
  final String note;
  final String updatedAt;
  final String? deletedAt;
  final String syncStatus;

  const PestLog({
    required this.id,
    required this.cycleId,
    required this.observedAt,
    required this.symptomIds,
    required this.suspectedPest,
    required this.matchScore,
    this.photoPath,
    this.photos = const [],
    this.aiLabel = '',
    this.manualLabel = '',
    this.plantPart = '',
    this.plantAgeDays = 0,
    this.weather = '',
    this.symptomAgeDays = 0,
    this.actionTaken = '',
    this.note = '',
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = 'pending',
  });

  /// Label aktif yang digunakan di dataset & tampilan (Label Manual saat model TFLite belum terpasang).
  String get effectiveLabel {
    if (manualLabel.trim().isNotEmpty) return manualLabel.trim();
    if (AppConfig.aiModelEnabled && aiLabel.trim().isNotEmpty) {
      return aiLabel.trim();
    }
    return 'belum_dilabel';
  }

  List<PhotoAttachment> get allPhotos {
    if (photos.isNotEmpty) return photos;
    final p = photoPath;
    if (p != null && p.trim().isNotEmpty) {
      return [PhotoAttachment(path: p, takenAt: observedAt)];
    }
    return const [];
  }

  Map<String, dynamic> toMap() {
    final resolved = allPhotos;
    return {
      'id': id,
      'cycle_id': cycleId,
      'observed_at': observedAt.toIso8601String(),
      'symptom_ids': jsonEncode(symptomIds),
      'suspected_pest': suspectedPest,
      'match_score': matchScore,
      'photo_path': resolved.isNotEmpty ? resolved.first.path : null,
      'photos_json': PhotoAttachment.encodeList(resolved),
      'ai_label': aiLabel,
      'manual_label': manualLabel,
      'plant_part': plantPart,
      'plant_age_days': plantAgeDays,
      'weather': weather,
      'symptom_age_days': symptomAgeDays,
      'action_taken': actionTaken,
      'note': note,
      'updated_at': updatedAt,
      'deleted_at': deletedAt,
      'sync_status': syncStatus,
    };
  }

  factory PestLog.fromMap(Map<String, dynamic> map) {
    List<String> symptoms = [];
    final raw = map['symptom_ids'] as String?;
    if (raw != null && raw.isNotEmpty) {
      try {
        symptoms = List<String>.from(jsonDecode(raw) as List<dynamic>);
      } catch (_) {
        symptoms = [];
      }
    }
    final observed = DateTime.parse(map['observed_at'] as String);
    final parsedPhotos = PhotoAttachment.decodeList(
      map['photos_json'] as String?,
      fallbackPath: map['photo_path'] as String?,
      fallbackDate: observed,
    );
    return PestLog(
      id: map['id'] as String,
      cycleId: map['cycle_id'] as String,
      observedAt: observed,
      symptomIds: symptoms,
      suspectedPest: (map['suspected_pest'] as String?) ?? 'Belum pasti',
      matchScore: (map['match_score'] as num?)?.toInt() ?? 0,
      photoPath: parsedPhotos.isNotEmpty
          ? parsedPhotos.first.path
          : map['photo_path'] as String?,
      photos: parsedPhotos,
      aiLabel: (map['ai_label'] as String?) ?? '',
      manualLabel: (map['manual_label'] as String?) ?? '',
      plantPart: (map['plant_part'] as String?) ?? '',
      plantAgeDays: (map['plant_age_days'] as num?)?.toInt() ?? 0,
      weather: (map['weather'] as String?) ?? '',
      symptomAgeDays: (map['symptom_age_days'] as num?)?.toInt() ?? 0,
      actionTaken: (map['action_taken'] as String?) ?? '',
      note: (map['note'] as String?) ?? '',
      updatedAt: map['updated_at'] as String,
      deletedAt: map['deleted_at'] as String?,
      syncStatus: (map['sync_status'] as String?) ?? 'pending',
    );
  }
}

class InventoryItem {
  final String id;
  final String name;
  final double priceIdr;
  final int quantity;
  final String condition;
  final String note;
  final String? photoPath;
  final List<PhotoAttachment> photos;
  final String updatedAt;
  final String? deletedAt;
  final String syncStatus;

  const InventoryItem({
    required this.id,
    required this.name,
    required this.priceIdr,
    required this.quantity,
    this.condition = 'Baik',
    this.note = '',
    this.photoPath,
    this.photos = const [],
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = 'pending',
  });

  double get totalPriceIdr => priceIdr * quantity;

  List<PhotoAttachment> get allPhotos {
    if (photos.isNotEmpty) return photos;
    final p = photoPath;
    if (p != null && p.trim().isNotEmpty) {
      return [
        PhotoAttachment(
          path: p,
          takenAt: DateTime.tryParse(updatedAt) ?? DateTime.now(),
        ),
      ];
    }
    return const [];
  }

  InventoryItem copyWith({
    String? name,
    double? priceIdr,
    int? quantity,
    String? condition,
    String? note,
    String? photoPath,
    bool clearPhotoPath = false,
    List<PhotoAttachment>? photos,
    String? updatedAt,
    String? deletedAt,
    String? syncStatus,
  }) {
    final nextPhotos = clearPhotoPath ? const <PhotoAttachment>[] : (photos ?? this.photos);
    return InventoryItem(
      id: id,
      name: name ?? this.name,
      priceIdr: priceIdr ?? this.priceIdr,
      quantity: quantity ?? this.quantity,
      condition: condition ?? this.condition,
      note: note ?? this.note,
      photoPath: clearPhotoPath
          ? null
          : (photoPath ?? (nextPhotos.isNotEmpty ? nextPhotos.first.path : this.photoPath)),
      photos: nextPhotos,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toMap() {
    final resolved = allPhotos;
    return {
      'id': id,
      'name': name,
      'price_idr': priceIdr,
      'quantity': quantity,
      'condition': condition,
      'note': note,
      'photo_path': resolved.isNotEmpty ? resolved.first.path : null,
      'photos_json': PhotoAttachment.encodeList(resolved),
      'updated_at': updatedAt,
      'deleted_at': deletedAt,
      'sync_status': syncStatus,
    };
  }

  factory InventoryItem.fromMap(Map<String, dynamic> map) {
    final updatedStr = map['updated_at'] as String;
    final parsedPhotos = PhotoAttachment.decodeList(
      map['photos_json'] as String?,
      fallbackPath: map['photo_path'] as String?,
      fallbackDate: DateTime.tryParse(updatedStr) ?? DateTime.now(),
    );
    return InventoryItem(
      id: map['id'] as String,
      name: map['name'] as String,
      priceIdr: (map['price_idr'] as num).toDouble(),
      quantity: (map['quantity'] as num).toInt(),
      condition: (map['condition'] as String?) ?? 'Baik',
      note: (map['note'] as String?) ?? '',
      photoPath: parsedPhotos.isNotEmpty
          ? parsedPhotos.first.path
          : map['photo_path'] as String?,
      photos: parsedPhotos,
      updatedAt: updatedStr,
      deletedAt: map['deleted_at'] as String?,
      syncStatus: (map['sync_status'] as String?) ?? 'pending',
    );
  }
}

class SeedStock {
  final String id;
  final String seedType;
  final int quantity;
  final String origin;
  final double priceIdr;
  final String condition;
  final String updatedAt;
  final String? deletedAt;
  final String syncStatus;

  const SeedStock({
    required this.id,
    required this.seedType,
    required this.quantity,
    required this.origin,
    required this.priceIdr,
    this.condition = 'Baik',
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = 'pending',
  });

  double get totalPriceIdr => priceIdr * quantity;

  SeedStock copyWith({
    String? seedType,
    int? quantity,
    String? origin,
    double? priceIdr,
    String? condition,
    String? updatedAt,
    String? deletedAt,
    String? syncStatus,
  }) {
    return SeedStock(
      id: id,
      seedType: seedType ?? this.seedType,
      quantity: quantity ?? this.quantity,
      origin: origin ?? this.origin,
      priceIdr: priceIdr ?? this.priceIdr,
      condition: condition ?? this.condition,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'seed_type': seedType,
        'quantity': quantity,
        'origin': origin,
        'price_idr': priceIdr,
        'condition': condition,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'sync_status': syncStatus,
      };

  factory SeedStock.fromMap(Map<String, dynamic> map) => SeedStock(
        id: map['id'] as String,
        seedType: map['seed_type'] as String,
        quantity: (map['quantity'] as num).toInt(),
        origin: (map['origin'] as String?) ?? '',
        priceIdr: (map['price_idr'] as num).toDouble(),
        condition: (map['condition'] as String?) ?? 'Baik',
        updatedAt: map['updated_at'] as String,
        deletedAt: map['deleted_at'] as String?,
        syncStatus: (map['sync_status'] as String?) ?? 'pending',
      );
}

class BuyerPrice {
  final String id;
  final String buyerName;
  final String productType; // Umbi Mentah | Gaplek | Keripik | Pakan / Silase
  final double pricePerKg;
  final String location;
  final String whatsappPhone;
  final DateTime recordedAt;
  final String note;
  final String updatedAt;
  final String? deletedAt;
  final String syncStatus;

  const BuyerPrice({
    required this.id,
    required this.buyerName,
    this.productType = 'Umbi Mentah',
    required this.pricePerKg,
    this.location = '',
    this.whatsappPhone = '',
    required this.recordedAt,
    this.note = '',
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = 'pending',
  });

  BuyerPrice copyWith({
    String? buyerName,
    String? productType,
    double? pricePerKg,
    String? location,
    String? whatsappPhone,
    DateTime? recordedAt,
    String? note,
    String? updatedAt,
    String? deletedAt,
    String? syncStatus,
  }) {
    return BuyerPrice(
      id: id,
      buyerName: buyerName ?? this.buyerName,
      productType: productType ?? this.productType,
      pricePerKg: pricePerKg ?? this.pricePerKg,
      location: location ?? this.location,
      whatsappPhone: whatsappPhone ?? this.whatsappPhone,
      recordedAt: recordedAt ?? this.recordedAt,
      note: note ?? this.note,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'buyer_name': buyerName,
        'product_type': productType,
        'price_per_kg': pricePerKg,
        'location': location,
        'whatsapp_phone': whatsappPhone,
        'recorded_at': recordedAt.toIso8601String(),
        'note': note,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'sync_status': syncStatus,
      };

  factory BuyerPrice.fromMap(Map<String, dynamic> map) => BuyerPrice(
        id: map['id'] as String,
        buyerName: map['buyer_name'] as String,
        productType: (map['product_type'] as String?) ?? 'Umbi Mentah',
        pricePerKg: (map['price_per_kg'] as num).toDouble(),
        location: (map['location'] as String?) ?? '',
        whatsappPhone: (map['whatsapp_phone'] as String?) ?? '',
        recordedAt: DateTime.parse(map['recorded_at'] as String),
        note: (map['note'] as String?) ?? '',
        updatedAt: map['updated_at'] as String,
        deletedAt: map['deleted_at'] as String?,
        syncStatus: (map['sync_status'] as String?) ?? 'pending',
      );
}

class GroupMember {
  final String id;
  final String memberName;
  final double areaHa;
  final String variety;
  final DateTime plantingDate;
  final double estimatedHarvestTon;
  final String whatsappPhone;
  final String note;
  final String updatedAt;
  final String? deletedAt;
  final String syncStatus;

  const GroupMember({
    required this.id,
    required this.memberName,
    required this.areaHa,
    this.variety = 'Lokal',
    required this.plantingDate,
    this.estimatedHarvestTon = 0,
    this.whatsappPhone = '',
    this.note = '',
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = 'pending',
  });

  DateTime get estimatedHarvestDate =>
      plantingDate.add(const Duration(days: 270));

  GroupMember copyWith({
    String? memberName,
    double? areaHa,
    String? variety,
    DateTime? plantingDate,
    double? estimatedHarvestTon,
    String? whatsappPhone,
    String? note,
    String? updatedAt,
    String? deletedAt,
    String? syncStatus,
  }) {
    return GroupMember(
      id: id,
      memberName: memberName ?? this.memberName,
      areaHa: areaHa ?? this.areaHa,
      variety: variety ?? this.variety,
      plantingDate: plantingDate ?? this.plantingDate,
      estimatedHarvestTon: estimatedHarvestTon ?? this.estimatedHarvestTon,
      whatsappPhone: whatsappPhone ?? this.whatsappPhone,
      note: note ?? this.note,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'member_name': memberName,
        'area_ha': areaHa,
        'variety': variety,
        'planting_date': plantingDate.toIso8601String(),
        'estimated_harvest_ton': estimatedHarvestTon,
        'whatsapp_phone': whatsappPhone,
        'note': note,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'sync_status': syncStatus,
      };

  factory GroupMember.fromMap(Map<String, dynamic> map) => GroupMember(
        id: map['id'] as String,
        memberName: map['member_name'] as String,
        areaHa: (map['area_ha'] as num).toDouble(),
        variety: (map['variety'] as String?) ?? 'Lokal',
        plantingDate: DateTime.parse(map['planting_date'] as String),
        estimatedHarvestTon:
            (map['estimated_harvest_ton'] as num?)?.toDouble() ?? 0,
        whatsappPhone: (map['whatsapp_phone'] as String?) ?? '',
        note: (map['note'] as String?) ?? '',
        updatedAt: map['updated_at'] as String,
        deletedAt: map['deleted_at'] as String?,
        syncStatus: (map['sync_status'] as String?) ?? 'pending',
      );
}

class PlantingBed {
  final String id;
  final String cycleId;
  final String bedName;
  final int plantCount;
  final String seedVariety;
  final String fertilizerType;
  final String fertilizerDetail;
  final double treatmentCostIdr;
  final DateTime plantedDate;
  final int harvestedPlants;
  final double harvestKg;
  final double harvestPricePerKg;
  final String qualityNote;
  final String? photoPath;
  final List<PhotoAttachment> photos;
  final String note;
  final String updatedAt;
  final String? deletedAt;
  final String syncStatus;

  const PlantingBed({
    required this.id,
    required this.cycleId,
    required this.bedName,
    required this.plantCount,
    required this.seedVariety,
    this.fertilizerType = 'Pupuk Kompos / Kandang',
    this.fertilizerDetail = '',
    this.treatmentCostIdr = 0,
    required this.plantedDate,
    this.harvestedPlants = 0,
    this.harvestKg = 0,
    this.harvestPricePerKg = 1800,
    this.qualityNote = '',
    this.photoPath,
    this.photos = const [],
    this.note = '',
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = 'pending',
  });

  List<PhotoAttachment> get allPhotos {
    if (photos.isNotEmpty) return photos;
    final p = photoPath;
    if (p != null && p.trim().isNotEmpty) {
      return [PhotoAttachment(path: p, takenAt: plantedDate)];
    }
    return const [];
  }

  bool get isHarvested => harvestKg > 0;

  int get effectivePlants =>
      harvestedPlants > 0 ? harvestedPlants : (plantCount > 0 ? plantCount : 1);

  double get survivalRatePercent =>
      (plantCount > 0 && harvestedPlants > 0)
          ? ((harvestedPlants / plantCount) * 100).clamp(0, 100)
          : 100;

  double get kgPerPlant => harvestKg / effectivePlants;

  double get costPerPlant =>
      plantCount > 0 ? treatmentCostIdr / plantCount : 0;

  double get costPerKg => harvestKg > 0 ? treatmentCostIdr / harvestKg : 0;

  double get estimatedRevenueIdr => harvestKg * harvestPricePerKg;

  double get netProfitIdr => estimatedRevenueIdr - treatmentCostIdr;

  double get netProfitPerPlant =>
      plantCount > 0 ? netProfitIdr / plantCount : 0;

  PlantingBed copyWith({
    String? bedName,
    int? plantCount,
    String? seedVariety,
    String? fertilizerType,
    String? fertilizerDetail,
    double? treatmentCostIdr,
    DateTime? plantedDate,
    int? harvestedPlants,
    double? harvestKg,
    double? harvestPricePerKg,
    String? qualityNote,
    String? photoPath,
    bool clearPhotoPath = false,
    List<PhotoAttachment>? photos,
    String? note,
    String? updatedAt,
    String? deletedAt,
    String? syncStatus,
  }) {
    final nextPhotos = clearPhotoPath
        ? const <PhotoAttachment>[]
        : (photos ?? this.photos);
    return PlantingBed(
      id: id,
      cycleId: cycleId,
      bedName: bedName ?? this.bedName,
      plantCount: plantCount ?? this.plantCount,
      seedVariety: seedVariety ?? this.seedVariety,
      fertilizerType: fertilizerType ?? this.fertilizerType,
      fertilizerDetail: fertilizerDetail ?? this.fertilizerDetail,
      treatmentCostIdr: treatmentCostIdr ?? this.treatmentCostIdr,
      plantedDate: plantedDate ?? this.plantedDate,
      harvestedPlants: harvestedPlants ?? this.harvestedPlants,
      harvestKg: harvestKg ?? this.harvestKg,
      harvestPricePerKg: harvestPricePerKg ?? this.harvestPricePerKg,
      qualityNote: qualityNote ?? this.qualityNote,
      photoPath: clearPhotoPath
          ? null
          : (photoPath ?? (nextPhotos.isNotEmpty ? nextPhotos.first.path : this.photoPath)),
      photos: nextPhotos,
      note: note ?? this.note,
      updatedAt: updatedAt ?? this.updatedAt,
      deletedAt: deletedAt ?? this.deletedAt,
      syncStatus: syncStatus ?? this.syncStatus,
    );
  }

  Map<String, dynamic> toMap() {
    final resolved = allPhotos;
    return {
      'id': id,
      'cycle_id': cycleId,
      'bed_name': bedName,
      'plant_count': plantCount,
      'seed_variety': seedVariety,
      'fertilizer_type': fertilizerType,
      'fertilizer_detail': fertilizerDetail,
      'treatment_cost_idr': treatmentCostIdr,
      'planted_date': plantedDate.toIso8601String(),
      'harvested_plants': harvestedPlants,
      'harvest_kg': harvestKg,
      'harvest_price_per_kg': harvestPricePerKg,
      'quality_note': qualityNote,
      'photo_path': resolved.isNotEmpty ? resolved.first.path : null,
      'photos_json': PhotoAttachment.encodeList(resolved),
      'note': note,
      'updated_at': updatedAt,
      'deleted_at': deletedAt,
      'sync_status': syncStatus,
    };
  }

  factory PlantingBed.fromMap(Map<String, dynamic> map) {
    final planted = DateTime.parse(map['planted_date'] as String);
    final parsedPhotos = PhotoAttachment.decodeList(
      map['photos_json'] as String?,
      fallbackPath: map['photo_path'] as String?,
      fallbackDate: planted,
    );
    return PlantingBed(
      id: map['id'] as String,
      cycleId: map['cycle_id'] as String,
      bedName: map['bed_name'] as String,
      plantCount: (map['plant_count'] as num).toInt(),
      seedVariety: (map['seed_variety'] as String?) ?? 'Lokal',
      fertilizerType:
          (map['fertilizer_type'] as String?) ?? 'Pupuk Kompos / Kandang',
      fertilizerDetail: (map['fertilizer_detail'] as String?) ?? '',
      treatmentCostIdr:
          (map['treatment_cost_idr'] as num?)?.toDouble() ?? 0,
      plantedDate: planted,
      harvestedPlants: (map['harvested_plants'] as num?)?.toInt() ?? 0,
      harvestKg: (map['harvest_kg'] as num?)?.toDouble() ?? 0,
      harvestPricePerKg:
          (map['harvest_price_per_kg'] as num?)?.toDouble() ?? 1800,
      qualityNote: (map['quality_note'] as String?) ?? '',
      photoPath: parsedPhotos.isNotEmpty
          ? parsedPhotos.first.path
          : map['photo_path'] as String?,
      photos: parsedPhotos,
      note: (map['note'] as String?) ?? '',
      updatedAt: map['updated_at'] as String,
      deletedAt: map['deleted_at'] as String?,
      syncStatus: (map['sync_status'] as String?) ?? 'pending',
    );
  }
}

class ActivityLogEntry {
  final String id;
  final DateTime timestamp;
  final String category; // bedengan|jadwal|keuangan|inventaris|bibit|kebun|hama|bisnis|kelompok|manual|sistem
  final String action; // tambah|ubah|hapus|selesai|ekspor|sync|catatan
  final String title;
  final String detail;
  final String updatedAt;
  final String? deletedAt;
  final String syncStatus;

  const ActivityLogEntry({
    required this.id,
    required this.timestamp,
    required this.category,
    required this.action,
    required this.title,
    this.detail = '',
    required this.updatedAt,
    this.deletedAt,
    this.syncStatus = 'pending',
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'timestamp': timestamp.toIso8601String(),
        'category': category,
        'action': action,
        'title': title,
        'detail': detail,
        'updated_at': updatedAt,
        'deleted_at': deletedAt,
        'sync_status': syncStatus,
      };

  factory ActivityLogEntry.fromMap(Map<String, dynamic> map) =>
      ActivityLogEntry(
        id: map['id'] as String,
        timestamp: DateTime.parse(map['timestamp'] as String),
        category: (map['category'] as String?) ?? 'sistem',
        action: (map['action'] as String?) ?? 'catatan',
        title: map['title'] as String,
        detail: (map['detail'] as String?) ?? '',
        updatedAt: map['updated_at'] as String,
        deletedAt: map['deleted_at'] as String?,
        syncStatus: (map['sync_status'] as String?) ?? 'pending',
      );
}
