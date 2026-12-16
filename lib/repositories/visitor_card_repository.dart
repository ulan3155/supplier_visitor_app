import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/utils/qr_payload.dart';
import '../models/visitor_card.dart';

abstract class VisitorCardRepository {
  Stream<List<VisitorCard>> watchCards();
  Future<VisitorCard?> findByCode(String rawCode);
  Future<void> seedDefaultCards({int count = 20});
  Future<List<VisitorCard>> generateCardsFromTemplate({
    String template = VisitorCardTemplate.defaultTemplate,
    int count = 1,
  });
  Future<void> addCard(String rawCardNumber);
  Future<void> setCardDisabled(VisitorCard card, bool disabled);
  Future<void> deleteCard(VisitorCard card);
}

class FirestoreVisitorCardRepository implements VisitorCardRepository {
  FirestoreVisitorCardRepository({FirebaseFirestore? firestore})
      : _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _cardsRef =>
      _firestore.collection('kartu_visitor');

  @override
  Stream<List<VisitorCard>> watchCards() {
    return _cardsRef.snapshots().map((snap) {
      final cards = snap.docs.map(VisitorCard.fromFirestore).toList();
      cards.sort(
        (a, b) => VisitorCard.compareCardNumbers(a.cardNumber, b.cardNumber),
      );
      return cards;
    });
  }

  @override
  Future<VisitorCard?> findByCode(String rawCode) async {
    final normalized = QrPayload.parseCardNumber(rawCode);
    if (normalized == null) return null;

    final direct = await _cardsRef.doc(normalized).get();
    if (direct.exists) {
      return VisitorCard.fromFirestore(direct);
    }

    final query = await _cardsRef
        .where('cardNumber', isEqualTo: normalized)
        .limit(1)
        .get();
    if (query.docs.isEmpty) return null;
    return VisitorCard.fromFirestore(query.docs.first);
  }

  @override
  Future<void> seedDefaultCards({int count = 20}) async {
    final batch = _firestore.batch();
    final existing = await _cardsRef.get();
    final existingIds = existing.docs.map((d) => d.id).toSet();

    for (var i = 1; i <= count; i++) {
      final code = 'VIS-${i.toString().padLeft(2, '0')}';
      if (existingIds.contains(code)) continue;
      final card = VisitorCard.create(code);
      batch.set(_cardsRef.doc(card.id), card.toFirestore());
    }
    await batch.commit();
  }

  @override
  Future<List<VisitorCard>> generateCardsFromTemplate({
    String template = VisitorCardTemplate.defaultTemplate,
    int count = 1,
  }) async {
    final existingSnap = await _cardsRef.get();
    final existingCards = existingSnap.docs.map(VisitorCard.fromFirestore).toList();
    final parsedTemplate = VisitorCardTemplate.parse(template);
    final nextNumbers = parsedTemplate.nextCardNumbers(
      existingCards: existingCards,
      count: count,
    );

    final created = <VisitorCard>[];
    final batch = _firestore.batch();
    for (final rawCode in nextNumbers) {
      final normalized = QrPayload.parseCardNumber(rawCode);
      if (normalized == null) {
        throw Exception('Template kartu tidak valid ($rawCode). Contoh: VIS-00');
      }
      final card = VisitorCard.create(normalized);
      created.add(card);
      batch.set(_cardsRef.doc(card.id), card.toFirestore());
    }
    await batch.commit();
    return created;
  }

  @override
  Future<void> addCard(String rawCardNumber) async {
    final normalized = QrPayload.parseCardNumber(rawCardNumber);
    if (normalized == null) {
      throw Exception('Format nomor kartu tidak valid (contoh: VIS-21)');
    }
    final docRef = _cardsRef.doc(normalized);
    final existing = await docRef.get();
    if (existing.exists) {
      throw Exception('Kartu $normalized sudah terdaftar');
    }
    final card = VisitorCard.create(normalized);
    await docRef.set(card.toFirestore());
  }

  @override
  Future<void> setCardDisabled(VisitorCard card, bool disabled) async {
    if (card.isBorrowed) {
      throw Exception('Kartu ${card.cardNumber} sedang dipinjam dan belum kembali');
    }
    await _cardsRef.doc(card.id).update({
      'status': disabled
          ? VisitorCardStatus.nonaktif.value
          : VisitorCardStatus.tersedia.value,
      'activeVisitId': null,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  @override
  Future<void> deleteCard(VisitorCard card) async {
    if (card.isBorrowed) {
      throw Exception('Kartu ${card.cardNumber} sedang dipinjam dan tidak bisa dihapus');
    }
    await _cardsRef.doc(card.id).delete();
  }
}

/// Ready-to-use Supabase Postgres repository for `kartu_visitor`.
class SupabaseVisitorCardRepository implements VisitorCardRepository {
  SupabaseVisitorCardRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  @override
  Stream<List<VisitorCard>> watchCards() {
    return _client
        .from('kartu_visitor')
        .stream(primaryKey: ['id'])
        .order('card_number', ascending: true)
        .map((rows) {
          final cards = rows.map(VisitorCard.fromSupabase).toList();
          cards.sort(
            (a, b) => VisitorCard.compareCardNumbers(a.cardNumber, b.cardNumber),
          );
          return cards;
        });
  }

  @override
  Future<VisitorCard?> findByCode(String rawCode) async {
    final normalized = QrPayload.parseCardNumber(rawCode);
    if (normalized == null) return null;
    final res = await _client
        .from('kartu_visitor')
        .select()
        .eq('card_number', normalized)
        .maybeSingle();
    if (res == null) return null;
    return VisitorCard.fromSupabase(res);
  }

  @override
  Future<void> seedDefaultCards({int count = 20}) async {
    final rows = List.generate(count, (index) {
      final code = 'VIS-${(index + 1).toString().padLeft(2, '0')}';
      return VisitorCard.create(code).toSupabase();
    });
    await _client.from('kartu_visitor').upsert(rows, onConflict: 'id');
  }

  @override
  Future<List<VisitorCard>> generateCardsFromTemplate({
    String template = VisitorCardTemplate.defaultTemplate,
    int count = 1,
  }) async {
    final rows = await _client.from('kartu_visitor').select();
    final existingCards =
        (rows as List).map((r) => VisitorCard.fromSupabase(r)).toList();
    final parsedTemplate = VisitorCardTemplate.parse(template);
    final nextNumbers = parsedTemplate.nextCardNumbers(
      existingCards: existingCards,
      count: count,
    );

    final created = <VisitorCard>[];
    for (final rawCode in nextNumbers) {
      final normalized = QrPayload.parseCardNumber(rawCode);
      if (normalized == null) {
        throw Exception('Template kartu tidak valid ($rawCode). Contoh: VIS-00');
      }
      created.add(VisitorCard.create(normalized));
    }
    await _client
        .from('kartu_visitor')
        .insert(created.map((c) => c.toSupabase()).toList());
    return created;
  }

  @override
  Future<void> addCard(String rawCardNumber) async {
    final normalized = QrPayload.parseCardNumber(rawCardNumber);
    if (normalized == null) {
      throw Exception('Format nomor kartu tidak valid (contoh: VIS-21)');
    }
    final card = VisitorCard.create(normalized);
    await _client.from('kartu_visitor').insert(card.toSupabase());
  }

  @override
  Future<void> setCardDisabled(VisitorCard card, bool disabled) async {
    if (card.isBorrowed) {
      throw Exception('Kartu ${card.cardNumber} sedang dipinjam dan belum kembali');
    }
    await _client.from('kartu_visitor').update({
      'status': disabled
          ? VisitorCardStatus.nonaktif.value
          : VisitorCardStatus.tersedia.value,
      'active_visit_id': null,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', card.id);
  }

  @override
  Future<void> deleteCard(VisitorCard card) async {
    if (card.isBorrowed) {
      throw Exception('Kartu ${card.cardNumber} sedang dipinjam dan tidak bisa dihapus');
    }
    await _client.from('kartu_visitor').delete().eq('id', card.id);
  }
}
