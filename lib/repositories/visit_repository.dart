import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/qr_payload.dart';
import '../models/app_user.dart';
import '../models/identity_type.dart';
import '../models/paged_result.dart';
import '../models/visit.dart';
import '../models/visitor_card.dart';

abstract class VisitRepository {
  /// Lightweight real-time stream limited to the most recent visits.
  Stream<List<Visit>> watchVisits({int limit = 50});

  /// Cursor-based lazy pagination for History infinite scroll.
  Future<PagedResult<Visit>> fetchVisitsPage({
    int limit = 20,
    Object? cursor,
  });

  /// On-demand range query for Reports & PDF generation.
  Future<List<Visit>> fetchVisitsByDateRange({
    required DateTime start,
    required DateTime end,
  });

  /// Registers a check-in visit across Reguler, Instansi, or Darurat mode.
  Future<Visit> checkIn({
    required VisitDraft draft,
    required AppUser officer,
    String? forcedVisitId,
  });

  /// Atomically marks an active visit as completed (`selesai`) and frees any assigned cards.
  Future<void> checkOut({
    required Visit visit,
    required AppUser officer,
    String checkOutNotes = '',
  });

  /// Finds the currently active (`dipinjam`) visit associated with a QR / card code.
  Future<Visit?> findActiveVisitByCardCode(String rawCode);

  /// Admin-only correction of visit metadata.
  Future<void> updateVisitByAdmin({
    required Visit original,
    required String visitorName,
    required String companyName,
    required String phoneNumber,
    required String visitPurpose,
    required String hostTarget,
    required String vehiclePlate,
    required String notes,
    String? emergencyCategory,
    String? positionTitle,
    int? personCount,
    String? vehicleType,
    String? escortName,
    String? participantList,
    IdentityType? guaranteedIdType,
    String? guaranteedIdTypeOther,
    String? checkOutNotes,
    String? assignmentLetterPhotoPath,
  });

  /// Admin-only deletion (also frees all assigned VISITOR cards if still active).
  Future<void> deleteVisitByAdmin(Visit visit);
}

class FirestoreVisitRepository implements VisitRepository {
  FirestoreVisitRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _visitsRef =>
      _firestore.collection('kunjungan');

  CollectionReference<Map<String, dynamic>> get _cardsRef =>
      _firestore.collection('kartu_visitor');

  @override
  Stream<List<Visit>> watchVisits({int limit = 50}) {
    return _visitsRef
        .orderBy('checkInAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((snap) => snap.docs.map(Visit.fromFirestore).toList());
  }

  @override
  Future<PagedResult<Visit>> fetchVisitsPage({
    int limit = 20,
    Object? cursor,
  }) async {
    Query<Map<String, dynamic>> query = _visitsRef
        .orderBy('checkInAt', descending: true)
        .limit(limit);
    if (cursor is DocumentSnapshot<Map<String, dynamic>>) {
      query = query.startAfterDocument(cursor);
    }
    final snap = await query.get();
    final items = snap.docs.map(Visit.fromFirestore).toList();
    return PagedResult<Visit>(
      items: items,
      cursor: snap.docs.isNotEmpty ? snap.docs.last : cursor,
      hasMore: snap.docs.length == limit,
    );
  }

  @override
  Future<List<Visit>> fetchVisitsByDateRange({
    required DateTime start,
    required DateTime end,
  }) async {
    final startTs = Timestamp.fromDate(
      DateTime(start.year, start.month, start.day),
    );
    final endTs = Timestamp.fromDate(
      DateTime(end.year, end.month, end.day, 23, 59, 59, 999),
    );
    final snap = await _visitsRef
        .where('checkInAt', isGreaterThanOrEqualTo: startTs)
        .where('checkInAt', isLessThanOrEqualTo: endTs)
        .orderBy('checkInAt', descending: true)
        .get();
    return snap.docs.map(Visit.fromFirestore).toList();
  }

  @override
  Future<Visit> checkIn({
    required VisitDraft draft,
    required AppUser officer,
    String? forcedVisitId,
  }) async {
    final validation = VisitValidator.validateDraft(draft);
    if (!validation.isValid) {
      throw Exception(validation.summaryMessage ?? 'Data belum lengkap');
    }

    final visitRef = forcedVisitId != null
        ? _visitsRef.doc(forcedVisitId)
        : _visitsRef.doc();
    final isEmergencyBypass =
        draft.visitCategory == VisitCategory.darurat && draft.bypassCard;
    final requestedCardIds =
        isEmergencyBypass ? const <String>[] : draft.effectiveCardIds;
    final hasCards = requestedCardIds.isNotEmpty;
    final resolvedName = draft.visitorName.trim().isNotEmpty
        ? draft.visitorName.trim()
        : 'Tim ${draft.companyName.trim()}';
    final resolvedHostTarget = draft.hostTarget.trim().isNotEmpty
        ? draft.hostTarget.trim()
        : draft.visitPurpose.trim();
    final resolvedPurpose = draft.visitPurpose.trim().isNotEmpty
        ? draft.visitPurpose.trim()
        : (draft.hostTarget.trim().isNotEmpty
            ? draft.hostTarget.trim()
            : (draft.emergencyCategory.trim().isNotEmpty
                ? 'Darurat: ${draft.emergencyCategory.trim()}'
                : 'Darurat'));
    final letterNum = draft.assignmentLetterNumber.trim();
    final baseNotes = draft.notes.trim();
    final resolvedNotes = letterNum.isEmpty
        ? baseNotes
        : (baseNotes.isEmpty
            ? 'No. Surat Tugas/Undangan: $letterNum'
            : 'No. Surat Tugas/Undangan: $letterNum · $baseNotes');

    Visit buildVisit({
      required DateTime now,
      required List<String> cardIds,
      required List<String> cardNumbers,
    }) {
      final resolvedCardNum = cardNumbers.isNotEmpty
          ? cardNumbers.first
          : (isEmergencyBypass
              ? (draft.visitorCardNumber.trim().isNotEmpty
                  ? draft.visitorCardNumber.trim()
                  : 'DARURAT')
              : '');
      return Visit(
        id: visitRef.id,
        visitCategory: draft.visitCategory,
        emergencyCategory: draft.emergencyCategory.trim(),
        visitorName: resolvedName,
        companyName: draft.companyName.trim(),
        positionTitle: draft.positionTitle.trim(),
        phoneNumber: draft.phoneNumber.trim(),
        personCount: draft.personCount.clamp(1, 500),
        vehicleType: draft.vehicleType.trim(),
        vehiclePlate: draft.vehiclePlate.trim().toUpperCase(),
        hostTarget: resolvedHostTarget,
        visitPurpose: resolvedPurpose,
        escortName: draft.escortName.trim(),
        participantList: draft.participantList.trim(),
        guaranteedIdType: draft.guaranteedIdType,
        guaranteedIdTypeOther: draft.guaranteedIdType == IdentityType.lainnya
            ? draft.guaranteedIdTypeOther.trim()
            : '',
        idVerifiedVisually: draft.idVerifiedVisually,
        privacyConsent: draft.privacyConsent,
        isCollectiveCard: draft.isCollectiveCard,
        bypassCard: draft.bypassCard,
        visitorCardId: cardIds.isEmpty ? '' : cardIds.first,
        visitorCardNumber: resolvedCardNum,
        visitorCardIds: cardIds,
        visitorCardNumbers: cardNumbers,
        facePhotoPath: draft.facePhotoPath,
        assignmentLetterPhotoPath: draft.assignmentLetterPhotoPath,
        checkInAt: now,
        checkOutAt: null,
        status: VisitStatus.dipinjam,
        checkInOfficerId: officer.uid,
        checkInOfficerName: officer.name,
        checkOutOfficerId: null,
        checkOutOfficerName: null,
        cardReturned: false,
        checkOutNotes: '',
        notes: resolvedNotes,
        updatedAt: now,
      );
    }

    if (!hasCards) {
      final visit = buildVisit(
        now: DateTime.now(),
        cardIds: const <String>[],
        cardNumbers: const <String>[],
      );
      await visitRef.set(visit.toFirestore());
      return visit;
    }

    final uniqueIds = requestedCardIds.toSet().toList();
    final cardRefs = uniqueIds.map((id) => _cardsRef.doc(id)).toList();

    return _firestore.runTransaction<Visit>((tx) async {
      final lockedCards = <VisitorCard>[];
      for (final cardRef in cardRefs) {
        final cardSnap = await tx.get(cardRef);
        if (!cardSnap.exists) {
          throw Exception('Kartu VISITOR ${cardRef.id} tidak ditemukan');
        }
        final card = VisitorCard.fromFirestore(cardSnap);
        if (card.status != VisitorCardStatus.tersedia) {
          throw Exception(
            'Kartu ${card.cardNumber} tidak tersedia (${card.status.label}). Pilih kartu lain.',
          );
        }
        lockedCards.add(card);
      }

      final now = DateTime.now();
      final cardIds = lockedCards.map((c) => c.id).toList();
      final cardNumbers = lockedCards.map((c) => c.cardNumber).toList();
      final visit = buildVisit(
        now: now,
        cardIds: cardIds,
        cardNumbers: cardNumbers,
      );

      tx.set(visitRef, visit.toFirestore());
      for (final cardRef in cardRefs) {
        tx.update(cardRef, {
          'status': VisitorCardStatus.dipinjam.value,
          'activeVisitId': visit.id,
          'updatedAt': Timestamp.fromDate(now),
        });
      }

      return visit;
    });
  }

  @override
  Future<void> checkOut({
    required Visit visit,
    required AppUser officer,
    String checkOutNotes = '',
  }) async {
    final visitRef = _visitsRef.doc(visit.id);
    final cardIds = visit.allCardIds;
    final cardRefs = cardIds.map((id) => _cardsRef.doc(id)).toList();

    await _firestore.runTransaction((tx) async {
      final visitSnap = await tx.get(visitRef);
      if (!visitSnap.exists) {
        throw Exception('Data kunjungan tidak ditemukan');
      }
      final current = Visit.fromFirestore(visitSnap);
      if (current.status != VisitStatus.dipinjam) {
        throw Exception('Kunjungan ini sudah berstatus Selesai');
      }

      final existingCardRefs = <DocumentReference<Map<String, dynamic>>>[];
      for (final ref in cardRefs) {
        final snap = await tx.get(ref);
        if (snap.exists) existingCardRefs.add(ref);
      }
      final now = DateTime.now();

      tx.update(visitRef, {
        'status': VisitStatus.selesai.value,
        'checkOutAt': Timestamp.fromDate(now),
        'checkOutOfficerId': officer.uid,
        'checkOutOfficerName': officer.name,
        'cardReturned': current.hasVisitorCard,
        'checkOutNotes': checkOutNotes.trim(),
        'updatedAt': Timestamp.fromDate(now),
      });

      for (final ref in existingCardRefs) {
        tx.update(ref, {
          'status': VisitorCardStatus.tersedia.value,
          'activeVisitId': null,
          'updatedAt': Timestamp.fromDate(now),
        });
      }
    });
  }

  @override
  Future<Visit?> findActiveVisitByCardCode(String rawCode) async {
    final normalized = QrPayload.parseCardNumber(rawCode);
    if (normalized == null) return null;

    final cardDoc = await _cardsRef.doc(normalized).get();
    if (cardDoc.exists) {
      final card = VisitorCard.fromFirestore(cardDoc);
      if (card.activeVisitId != null && card.activeVisitId!.isNotEmpty) {
        final visitDoc = await _visitsRef.doc(card.activeVisitId).get();
        if (visitDoc.exists) {
          final visit = Visit.fromFirestore(visitDoc);
          if (visit.isActive) return visit;
        }
      }
    }

    final snap = await _visitsRef
        .where('visitorCardNumber', isEqualTo: normalized)
        .where('status', isEqualTo: VisitStatus.dipinjam.value)
        .limit(1)
        .get();
    if (snap.docs.isEmpty) return null;
    return Visit.fromFirestore(snap.docs.first);
  }

  @override
  Future<void> updateVisitByAdmin({
    required Visit original,
    required String visitorName,
    required String companyName,
    required String phoneNumber,
    required String visitPurpose,
    required String hostTarget,
    required String vehiclePlate,
    required String notes,
    String? emergencyCategory,
    String? positionTitle,
    int? personCount,
    String? vehicleType,
    String? escortName,
    String? participantList,
    IdentityType? guaranteedIdType,
    String? guaranteedIdTypeOther,
    String? checkOutNotes,
    String? assignmentLetterPhotoPath,
  }) async {
    final resolvedIdType = guaranteedIdType ?? original.guaranteedIdType;
    final payload = <String, dynamic>{
      'visitorName': visitorName.trim(),
      'companyName': companyName.trim(),
      'phoneNumber': phoneNumber.trim(),
      'visitPurpose': visitPurpose.trim(),
      'hostTarget': hostTarget.trim(),
      'vehiclePlate': vehiclePlate.trim().toUpperCase(),
      'notes': notes.trim(),
      'emergencyCategory':
          (emergencyCategory ?? original.emergencyCategory).trim(),
      'positionTitle': (positionTitle ?? original.positionTitle).trim(),
      'personCount': (personCount ?? original.personCount).clamp(1, 500),
      'vehicleType': (vehicleType ?? original.vehicleType).trim(),
      'escortName': (escortName ?? original.escortName).trim(),
      'participantList': (participantList ?? original.participantList).trim(),
      'guaranteedIdType': resolvedIdType.value,
      'guaranteedIdTypeOther': resolvedIdType == IdentityType.lainnya
          ? (guaranteedIdTypeOther ?? original.guaranteedIdTypeOther).trim()
          : '',
      if (checkOutNotes != null) 'checkOutNotes': checkOutNotes.trim(),
      if (assignmentLetterPhotoPath != null)
        'assignmentLetterPhotoPath': assignmentLetterPhotoPath.trim().isEmpty
            ? null
            : assignmentLetterPhotoPath.trim(),
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    };
    await _visitsRef.doc(original.id).update(payload);
  }

  @override
  Future<void> deleteVisitByAdmin(Visit visit) async {
    final visitRef = _visitsRef.doc(visit.id);
    final cardRefs = visit.allCardIds.map((id) => _cardsRef.doc(id)).toList();

    await _firestore.runTransaction((tx) async {
      final visitSnap = await tx.get(visitRef);
      if (!visitSnap.exists) return;
      final current = Visit.fromFirestore(visitSnap);
      if (current.isActive && cardRefs.isNotEmpty) {
        final existing = <DocumentReference<Map<String, dynamic>>>[];
        for (final ref in cardRefs) {
          final snap = await tx.get(ref);
          if (snap.exists) existing.add(ref);
        }
        for (final ref in existing) {
          tx.update(ref, {
            'status': VisitorCardStatus.tersedia.value,
            'activeVisitId': null,
            'updatedAt': Timestamp.fromDate(DateTime.now()),
          });
        }
      }
      tx.delete(visitRef);
    });
  }
}

/// Ready-to-use Supabase Postgres repository for `kunjungan`.
class SupabaseVisitRepository implements VisitRepository {
  SupabaseVisitRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  @override
  Stream<List<Visit>> watchVisits({int limit = 50}) {
    return _client
        .from('kunjungan')
        .stream(primaryKey: ['id'])
        .order('check_in_at', ascending: false)
        .limit(limit)
        .map((rows) => rows.map(Visit.fromSupabase).toList());
  }

  @override
  Future<PagedResult<Visit>> fetchVisitsPage({
    int limit = 20,
    Object? cursor,
  }) async {
    final offset = cursor is int ? cursor : 0;
    final rows = await _client
        .from('kunjungan')
        .select()
        .order('check_in_at', ascending: false)
        .range(offset, offset + limit - 1);
    final items = (rows as List)
        .map((e) => Visit.fromSupabase(Map<String, dynamic>.from(e as Map)))
        .toList();
    return PagedResult<Visit>(
      items: items,
      cursor: offset + items.length,
      hasMore: items.length == limit,
    );
  }

  @override
  Future<List<Visit>> fetchVisitsByDateRange({
    required DateTime start,
    required DateTime end,
  }) async {
    final startIso =
        DateTime(start.year, start.month, start.day).toUtc().toIso8601String();
    final endIso = DateTime(end.year, end.month, end.day, 23, 59, 59, 999)
        .toUtc()
        .toIso8601String();
    final rows = await _client
        .from('kunjungan')
        .select()
        .gte('check_in_at', startIso)
        .lte('check_in_at', endIso)
        .order('check_in_at', ascending: false);
    return (rows as List)
        .map((e) => Visit.fromSupabase(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  @override
  Future<Visit> checkIn({
    required VisitDraft draft,
    required AppUser officer,
    String? forcedVisitId,
  }) async {
    final validation = VisitValidator.validateDraft(draft);
    if (!validation.isValid) {
      throw Exception(validation.summaryMessage ?? 'Data belum lengkap');
    }

    final resolvedName = draft.visitorName.trim().isNotEmpty
        ? draft.visitorName.trim()
        : 'Tim ${draft.companyName.trim()}';
    final resolvedHostTarget = draft.hostTarget.trim().isNotEmpty
        ? draft.hostTarget.trim()
        : draft.visitPurpose.trim();
    final resolvedPurpose = draft.visitPurpose.trim().isNotEmpty
        ? draft.visitPurpose.trim()
        : (draft.hostTarget.trim().isNotEmpty
            ? draft.hostTarget.trim()
            : 'Darurat: ${draft.emergencyCategory.trim()}');
    final letterNum = draft.assignmentLetterNumber.trim();
    final baseNotes = draft.notes.trim();
    final resolvedNotes = letterNum.isEmpty
        ? baseNotes
        : (baseNotes.isEmpty
            ? 'No. Surat Tugas/Undangan: $letterNum'
            : 'No. Surat Tugas/Undangan: $letterNum · $baseNotes');

    final res = await _client.rpc(
      'checkin_visitor_visit',
      params: {
        'p_visit_category': draft.visitCategory.value,
        'p_emergency_category': draft.emergencyCategory.trim(),
        'p_visitor_name': resolvedName,
        'p_company_name': draft.companyName.trim(),
        'p_position_title': draft.positionTitle.trim(),
        'p_phone_number': draft.phoneNumber.trim(),
        'p_person_count': draft.personCount.clamp(1, 500),
        'p_vehicle_type': draft.vehicleType.trim(),
        'p_vehicle_plate': draft.vehiclePlate.trim().toUpperCase(),
        'p_host_target': resolvedHostTarget,
        'p_visit_purpose': resolvedPurpose,
        'p_escort_name': draft.escortName.trim(),
        'p_participant_list': draft.participantList.trim(),
        'p_guaranteed_id_type': draft.guaranteedIdType.value,
        'p_guaranteed_id_type_other':
            draft.guaranteedIdType == IdentityType.lainnya
                ? draft.guaranteedIdTypeOther.trim()
                : '',
        'p_id_verified_visually': draft.idVerifiedVisually,
        'p_privacy_consent': draft.privacyConsent,
        'p_is_collective_card': draft.isCollectiveCard,
        'p_bypass_card': draft.bypassCard,
        'p_visitor_card_ids': draft.effectiveCardIds,
        'p_face_photo_path': draft.facePhotoPath,
        'p_assignment_letter_photo_path': draft.assignmentLetterPhotoPath,
        'p_check_in_officer_id': officer.uid,
        'p_check_in_officer_name': officer.name,
        'p_notes': resolvedNotes,
      },
    );
    return Visit.fromSupabase(Map<String, dynamic>.from(res as Map));
  }

  @override
  Future<void> checkOut({
    required Visit visit,
    required AppUser officer,
    String checkOutNotes = '',
  }) async {
    await _client.rpc(
      'checkout_visitor_visit',
      params: {
        'p_visit_id': visit.id,
        'p_check_out_officer_id': officer.uid,
        'p_check_out_officer_name': officer.name,
        'p_check_out_notes': checkOutNotes.trim(),
      },
    );
  }

  @override
  Future<Visit?> findActiveVisitByCardCode(String rawCode) async {
    final normalized = QrPayload.parseCardNumber(rawCode);
    if (normalized == null) return null;
    final res = await _client
        .from('kunjungan')
        .select()
        .contains('visitor_card_numbers', [normalized])
        .eq('status', 'dipinjam')
        .maybeSingle();
    if (res == null) return null;
    return Visit.fromSupabase(res);
  }

  @override
  Future<void> updateVisitByAdmin({
    required Visit original,
    required String visitorName,
    required String companyName,
    required String phoneNumber,
    required String visitPurpose,
    required String hostTarget,
    required String vehiclePlate,
    required String notes,
    String? emergencyCategory,
    String? positionTitle,
    int? personCount,
    String? vehicleType,
    String? escortName,
    String? participantList,
    IdentityType? guaranteedIdType,
    String? guaranteedIdTypeOther,
    String? checkOutNotes,
    String? assignmentLetterPhotoPath,
  }) async {
    final resolvedIdType = guaranteedIdType ?? original.guaranteedIdType;
    await _client.from('kunjungan').update({
      'visitor_name': visitorName.trim(),
      'company_name': companyName.trim(),
      'phone_number': phoneNumber.trim(),
      'visit_purpose': visitPurpose.trim(),
      'host_target': hostTarget.trim(),
      'vehicle_plate': vehiclePlate.trim().toUpperCase(),
      'notes': notes.trim(),
      'emergency_category':
          (emergencyCategory ?? original.emergencyCategory).trim(),
      'position_title': (positionTitle ?? original.positionTitle).trim(),
      'person_count': (personCount ?? original.personCount).clamp(1, 500),
      'vehicle_type': (vehicleType ?? original.vehicleType).trim(),
      'escort_name': (escortName ?? original.escortName).trim(),
      'participant_list': (participantList ?? original.participantList).trim(),
      'guaranteed_id_type': resolvedIdType.value,
      'guaranteed_id_type_other': resolvedIdType == IdentityType.lainnya
          ? (guaranteedIdTypeOther ?? original.guaranteedIdTypeOther).trim()
          : '',
      if (checkOutNotes != null) 'check_out_notes': checkOutNotes.trim(),
      if (assignmentLetterPhotoPath != null)
        'assignment_letter_photo_path': assignmentLetterPhotoPath.trim().isEmpty
            ? null
            : assignmentLetterPhotoPath.trim(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', original.id);
  }

  @override
  Future<void> deleteVisitByAdmin(Visit visit) async {
    if (visit.isActive && visit.hasVisitorCard) {
      await _client.from('kartu_visitor').update({
        'status': 'tersedia',
        'active_visit_id': null,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).inFilter('id', visit.allCardIds);
    }
    await _client.from('kunjungan').delete().eq('id', visit.id);
  }
}
