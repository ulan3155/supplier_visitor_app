import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../models/app_user.dart';
import '../models/pos_settings.dart';

class AuthRepository {
  AuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  CollectionReference<Map<String, dynamic>> get _usersRef =>
      _firestore.collection('users');

  DocumentReference<Map<String, dynamic>> get _settingsRef =>
      _firestore.collection('settings').doc('pos_config');

  Stream<User?> get authStateChanges => _auth.authStateChanges();

  User? get currentFirebaseUser => _auth.currentUser;

  Future<String?> getIdToken() => _auth.currentUser?.getIdToken() ?? Future.value(null);

  Stream<AppUser?> watchProfile(String uid) {
    return _usersRef.doc(uid).snapshots().map((doc) {
      if (!doc.exists) return null;
      return AppUser.fromFirestore(doc);
    });
  }

  Future<AppUser?> getProfile(String uid) async {
    final doc = await _usersRef.doc(uid).get();
    if (!doc.exists) return null;
    return AppUser.fromFirestore(doc);
  }

  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw Exception('Gagal mendapatkan sesi akun Firebase');
    }

    var profile = await getProfile(user.uid);
    if (profile == null) {
      final now = DateTime.now();
      profile = AppUser(
        uid: user.uid,
        name: user.displayName?.trim().isNotEmpty == true
            ? user.displayName!.trim()
            : email.split('@').first,
        email: user.email ?? email.trim(),
        role: UserRole.security,
        isActive: true,
        createdAt: now,
        updatedAt: now,
      );
      await _usersRef.doc(user.uid).set(profile.toFirestore());
    }

    if (!profile.isActive) {
      await _auth.signOut();
      throw Exception(
        'Akun ini dinonaktifkan. Hubungi Admin atau Supervisor pos.',
      );
    }
    return profile;
  }

  /// Self-registers a new officer account with default `security` role
  /// (consistent with strict Firestore security rules preventing self-escalation).
  Future<AppUser> registerOfficer({
    required String name,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    final user = cred.user;
    if (user == null) {
      throw Exception('Gagal mendaftarkan akun baru');
    }

    await user.updateDisplayName(name.trim());
    final now = DateTime.now();
    final profile = AppUser(
      uid: user.uid,
      name: name.trim(),
      email: email.trim(),
      role: UserRole.security,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
    await _usersRef.doc(user.uid).set(profile.toFirestore());
    return profile;
  }

  Future<void> signOut() => _auth.signOut();

  Stream<List<AppUser>> watchAllStaff() {
    return _usersRef.snapshots().map((snap) {
      final list = snap.docs.map(AppUser.fromFirestore).toList();
      list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      return list;
    });
  }

  /// Admin helper: creates a new staff account using a temporary secondary
  /// FirebaseApp instance so the currently signed-in admin session stays intact.
  Future<AppUser> createStaffByAdmin({
    required String name,
    required String email,
    required String password,
    required UserRole role,
  }) async {
    final primaryApp = Firebase.app();
    final tempAppName = 'staff_provision_${DateTime.now().millisecondsSinceEpoch}';
    final secondaryApp = await Firebase.initializeApp(
      name: tempAppName,
      options: primaryApp.options,
    );

    try {
      final secondaryAuth = FirebaseAuth.instanceFor(app: secondaryApp);
      final cred = await secondaryAuth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final newUser = cred.user;
      if (newUser == null) {
        throw Exception('Gagal membuat akun petugas');
      }
      await newUser.updateDisplayName(name.trim());

      final now = DateTime.now();
      final profile = AppUser(
        uid: newUser.uid,
        name: name.trim(),
        email: email.trim(),
        role: role,
        isActive: true,
        createdAt: now,
        updatedAt: now,
      );
      await _usersRef.doc(newUser.uid).set(profile.toFirestore());
      await secondaryAuth.signOut();
      return profile;
    } finally {
      await secondaryApp.delete();
    }
  }

  Future<void> updateStaff({
    required String uid,
    required String name,
    required UserRole role,
    required bool isActive,
  }) async {
    await _usersRef.doc(uid).update({
      'name': name.trim(),
      'role': role.value,
      'isActive': isActive,
      'updatedAt': Timestamp.fromDate(DateTime.now()),
    });
  }

  Stream<PosSettings> watchSettings() {
    return _settingsRef.snapshots().map(PosSettings.fromFirestore);
  }

  Future<void> saveSettings({
    required PosSettings settings,
    required String actorUid,
  }) async {
    await _settingsRef.set(settings.toFirestore(actorUid));
  }
}
