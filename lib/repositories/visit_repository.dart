import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/qr_payload.dart';
import '../models/app_user.dart';
import '../models/visit.dart';
import '../models/visitor_card.dart';

abstract class VisitRepository {
  Stream<List<Visit>> watchVisits();

  /// Atomically registers a check-in visit and locks the selected VISITOR card.
  Future<Visit> checkIn({
    required VisitDraft draft,
    required AppUser officer,
    String? forcedVisitId,
  });

  /// Atomically marks an active visit as completed (`selesai`) and frees the card.
  Future<void> checkOut({
    required Visit visit,
    required AppUser officer,
  });

  /// Finds the currently active (`dipinjam`) visit associated with a QR / card code.
  Future<Visit?> findActiveVisitByCardCode(String rawCode);

  /// Admin-only correction of visit metadata.
  Future<void> updateVisitByAdmin({
    required Visit original,
    required String supplierName,
    required String companyName,
    required String phoneNumber,
    required String itemName,
    required String vehiclePlate,
    required String deliveryOrderNumber,
    double? itemQuantity,
    required String itemUnit,
    required String notes,
  });

  /// Admin-only deletion (also frees the VISITOR card if visit was still active).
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
  Stream<List<Visit>> watchVisits() {
    return _visitsRef
        .orderBy('checkInAt', descending: true)
        .snapshots()
        .map((snap) => snap.docs.map(Visit.fromFirestore).toList());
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
    final cardRef = _cardsRef.doc(draft.visitorCardId);

    return _firestore.runTransaction<Visit>((tx) async {
      final cardSnap = await tx.get(cardRef);
      if (!cardSnap.exists) {
        throw Exception('Kartu VISITOR ${draft.visitorCardNumber} tidak ditemukan');
      }
      final card = VisitorCard.fromFirestore(cardSnap);
      if (card.status != VisitorCardStatus.tersedia) {
        throw Exception(
          'Kartu ${card.cardNumber} tidak tersedia (${card.status.label}). Pilih kartu lain.',
        );
      }

      final now = DateTime.now();
      final visit = Visit(
        id: visitRef.id,
        supplierName: draft.supplierName.trim(),
        companyName: draft.companyName.trim(),
        phoneNumber: draft.phoneNumber.trim(),
        itemName: draft.itemName.trim(),
        ktpGuaranteed: draft.ktpGuaranteed,
        visitorCardId: card.id,
        visitorCardNumber: card.cardNumber,
        checkInAt: now,
        checkOutAt: null,
        status: VisitStatus.dipinjam,
        checkInOfficerId: officer.uid,
        checkInOfficerName: officer.name,
        checkOutOfficerId: null,
        checkOutOfficerName: null,
        vehiclePlate: draft.vehiclePlate.trim().toUpperCase(),
        deliveryOrderNumber: draft.deliveryOrderNumber.trim(),
        itemQuantity: draft.itemQuantity,
        itemUnit: draft.itemUnit.trim(),
        notes: draft.notes.trim(),
        ktpPhotoPath: draft.ktpPhotoPath,
        itemPhotoPath: draft.itemPhotoPath,
        deliveryOrderPhotoPath: draft.deliveryOrderPhotoPath,
        vehiclePhotoPath: draft.vehiclePhotoPath,
        ktpReturned: false,
        cardReturned: false,
        updatedAt: now,
      );

      tx.set(visitRef, visit.toFirestore());
      tx.update(cardRef, {
        'status': VisitorCardStatus.dipinjam.value,
        'activeVisitId': visit.id,
        'updatedAt': Timestamp.fromDate(now),
      });

      return visit;
    });
  }

  @override
  Future<void> checkOut({
    required Visit visit,
    required AppUser officer,
  }) async {
    final visitRef = _visitsRef.doc(visit.id);
    final cardRef = _cardsRef.doc(visit.visitorCardId);

    await _firestore.runTransaction((tx) async {
      final visitSnap = await tx.get(visitRef);
      if (!visitSnap.exists) {
        throw Exception('Data kunjungan tidak ditemukan');
      }
      final current = Visit.fromFirestore(visitSnap);
      if (current.status != VisitStatus.dipinjam) {
        throw Exception('Kunjungan ini sudah berstatus Selesai');
      }

      final cardSnap = await tx.get(cardRef);
      final now = DateTime.now();

      tx.update(visitRef, {
        'status': VisitStatus.selesai.value,
        'checkOutAt': Timestamp.fromDate(now),
        'checkOutOfficerId': officer.uid,
        'checkOutOfficerName': officer.name,
        'ktpReturned': true,
        'cardReturned': true,
        'updatedAt': Timestamp.fromDate(now),
      });

      if (cardSnap.exists) {
        tx.update(cardRef, {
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

    // Fast path: check activeVisitId directly on the card document first.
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

    // Fallback query by cardNumber + status.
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
    required String supplierName,
    required String companyName,
    required String phoneNumber,
    required String itemName,
    required String vehiclePlate,
    required String deliveryOrderNumber,
    double? itemQuantity,
    required String itemUnit,
    required String notes,
  }) async {
    await _visitsRef.doc(original.id).update({
      'supplierName': supplierName.trim(),
      'companyName': companyName.trim(),
      'phoneNumber': phoneNumber.trim(),
      'itemName': itemName.trim(),
      'vehiclePlate': vehiclePlate.trim().toUpperCase(),
      'deliveryOrderNumber': deliveryOrderNumber.trim(),
      'itemQuantity': itemQuantity,
      'itemUnit': itemUnit.trim(),
      'notes': notes.trim(),
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  @override
  Future<void> deleteVisitByAdmin(Visit visit) async {
    final visitRef = _visitsRef.doc(visit.id);
    final cardRef = _cardsRef.doc(visit.visitorCardId);

    await _firestore.runTransaction((tx) async {
      final visitSnap = await tx.get(visitRef);
      if (!visitSnap.exists) return;
      final current = Visit.fromFirestore(visitSnap);
      if (current.isActive) {
        final cardSnap = await tx.get(cardRef);
        if (cardSnap.exists) {
          tx.update(cardRef, {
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
  Stream<List<Visit>> watchVisits() {
    return _client
        .from('kunjungan')
        .stream(primaryKey: ['id'])
        .order('check_in_at', ascending: false)
        .map((rows) => rows.map(Visit.fromSupabase).toList());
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

    final res = await _client.rpc(
      'checkin_supplier_visit',
      params: {
        'p_supplier_name': draft.supplierName.trim(),
        'p_company_name': draft.companyName.trim(),
        'p_phone_number': draft.phoneNumber.trim(),
        'p_item_name': draft.itemName.trim(),
        'p_ktp_guaranteed': draft.ktpGuaranteed,
        'p_visitor_card_id': draft.visitorCardId,
        'p_check_in_officer_id': officer.uid,
        'p_check_in_officer_name': officer.name,
        'p_vehicle_plate': draft.vehiclePlate.trim().toUpperCase(),
        'p_delivery_order_number': draft.deliveryOrderNumber.trim(),
        'p_item_quantity': draft.itemQuantity,
        'p_item_unit': draft.itemUnit.trim(),
        'p_notes': draft.notes.trim(),
        'p_ktp_photo_path': draft.ktpPhotoPath,
        'p_item_photo_path': draft.itemPhotoPath,
        'p_delivery_order_photo_path': draft.deliveryOrderPhotoPath,
        'p_vehicle_photo_path': draft.vehiclePhotoPath,
      },
    );
    return Visit.fromSupabase(Map<String, dynamic>.from(res as Map));
  }

  @override
  Future<void> checkOut({
    required Visit visit,
    required AppUser officer,
  }) async {
    await _client.rpc(
      'checkout_supplier_visit',
      params: {
        'p_visit_id': visit.id,
        'p_check_out_officer_id': officer.uid,
        'p_check_out_officer_name': officer.name,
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
        .eq('visitor_card_number', normalized)
        .eq('status', 'dipinjam')
        .maybeSingle();
    if (res == null) return null;
    return Visit.fromSupabase(res);
  }

  @override
  Future<void> updateVisitByAdmin({
    required Visit original,
    required String supplierName,
    required String companyName,
    required String phoneNumber,
    required String itemName,
    required String vehiclePlate,
    required String deliveryOrderNumber,
    double? itemQuantity,
    required String itemUnit,
    required String notes,
  }) async {
    await _client.from('kunjungan').update({
      'supplier_name': supplierName.trim(),
      'company_name': companyName.trim(),
      'phone_number': phoneNumber.trim(),
      'item_name': itemName.trim(),
      'vehicle_plate': vehiclePlate.trim().toUpperCase(),
      'delivery_order_number': deliveryOrderNumber.trim(),
      'item_quantity': itemQuantity,
      'item_unit': itemUnit.trim(),
      'notes': notes.trim(),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', original.id);
  }

  @override
  Future<void> deleteVisitByAdmin(Visit visit) async {
    if (visit.isActive) {
      await _client.from('kartu_visitor').update({
        'status': 'tersedia',
        'active_visit_id': null,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      }).eq('id', visit.visitorCardId);
    }
    await _client.from('kunjungan').delete().eq('id', visit.id);
  }
}
