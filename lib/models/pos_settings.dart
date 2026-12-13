import 'package:cloud_firestore/cloud_firestore.dart';

import '../core/config/app_config.dart';

class PosSettings {
  const PosSettings({
    required this.overstayHours,
    required this.companyDisplayName,
    required this.siteLocation,
    this.updatedAt,
    this.updatedBy,
  });

  final int overstayHours;
  final String companyDisplayName;
  final String siteLocation;
  final DateTime? updatedAt;
  final String? updatedBy;

  static const PosSettings defaults = PosSettings(
    overstayHours: AppConfig.defaultOverstayHours,
    companyDisplayName: AppConfig.defaultCompanyName,
    siteLocation: AppConfig.defaultSiteLocation,
  );

  factory PosSettings.fromFirestore(
    DocumentSnapshot<Map<String, dynamic>> doc,
  ) {
    final data = doc.data();
    if (data == null) return defaults;
    final rawHours = data['overstayHours'];
    final hours = rawHours is num
        ? rawHours.toInt().clamp(1, 72)
        : AppConfig.defaultOverstayHours;
    return PosSettings(
      overstayHours: hours,
      companyDisplayName:
          (data['companyDisplayName'] as String?)?.trim().isNotEmpty == true
              ? data['companyDisplayName'] as String
              : AppConfig.defaultCompanyName,
      siteLocation: (data['siteLocation'] as String?) ??
          AppConfig.defaultSiteLocation,
      updatedAt: data['updatedAt'] is Timestamp
          ? (data['updatedAt'] as Timestamp).toDate()
          : null,
      updatedBy: data['updatedBy'] as String?,
    );
  }

  Map<String, dynamic> toFirestore(String actorUid) {
    return {
      'overstayHours': overstayHours.clamp(1, 72),
      'companyDisplayName': companyDisplayName.trim(),
      'siteLocation': siteLocation.trim(),
      'updatedAt': Timestamp.fromDate(DateTime.now()),
      'updatedBy': actorUid,
    };
  }

  PosSettings copyWith({
    int? overstayHours,
    String? companyDisplayName,
    String? siteLocation,
  }) {
    return PosSettings(
      overstayHours: overstayHours ?? this.overstayHours,
      companyDisplayName: companyDisplayName ?? this.companyDisplayName,
      siteLocation: siteLocation ?? this.siteLocation,
      updatedAt: updatedAt,
      updatedBy: updatedBy,
    );
  }
}
