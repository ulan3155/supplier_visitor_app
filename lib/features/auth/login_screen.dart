import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/config/app_config.dart';
import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../widgets/visitor_card_badge.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _kDebugAdminEmail = 'posgate_debug_admin_email';
  static const _kDebugAdminPass = 'posgate_debug_admin_pass';
  static const _kDebugSecurityEmail = 'posgate_debug_security_email';
  static const _kDebugSecurityPass = 'posgate_debug_security_pass';
  static const _kDefaultDebugSecurityEmail = 'satpam.debug@posgate.local';
  static const _kDefaultDebugSecurityPass = 'Satpam123!';

  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _isRegister = false;
  bool _obscurePassword = true;
  bool _loading = false;
  String? _error;

  String? _savedDebugAdminEmail;
  String? _savedDebugAdminPass;
  String? _savedDebugSecurityEmail;
  String? _savedDebugSecurityPass;

  @override
  void initState() {
    super.initState();
    if (kDebugMode) {
      _loadSavedDebugAccounts();
    }
  }

  Future<void> _loadSavedDebugAccounts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _savedDebugAdminEmail = prefs.getString(_kDebugAdminEmail);
        _savedDebugAdminPass = prefs.getString(_kDebugAdminPass);
        _savedDebugSecurityEmail = prefs.getString(_kDebugSecurityEmail);
        _savedDebugSecurityPass = prefs.getString(_kDebugSecurityPass);
      });
    } catch (_) {
      // Ignore storage read errors in restricted test environments.
    }
  }

  Future<void> _saveDebugAccount({
    required UserRole role,
    required String email,
    required String password,
  }) async {
    if (!kDebugMode) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (role == UserRole.admin) {
        await prefs.setString(_kDebugAdminEmail, email.trim());
        await prefs.setString(_kDebugAdminPass, password);
        if (mounted) {
          setState(() {
            _savedDebugAdminEmail = email.trim();
            _savedDebugAdminPass = password;
          });
        }
      } else {
        await prefs.setString(_kDebugSecurityEmail, email.trim());
        await prefs.setString(_kDebugSecurityPass, password);
        if (mounted) {
          setState(() {
            _savedDebugSecurityEmail = email.trim();
            _savedDebugSecurityPass = password;
          });
        }
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final name = _nameCtrl.text.trim();

    if (_isRegister && name.isEmpty) {
      setState(() => _error = 'Nama lengkap petugas wajib diisi');
      return;
    }
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _error = 'Masukkan alamat email yang valid');
      return;
    }
    if (password.length < 6) {
      setState(() => _error = 'Kata sandi minimal 6 karakter');
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final AppUser signedIn;
      if (_isRegister) {
        signedIn = await widget.services.authRepository.registerOfficer(
          name: name,
          email: email,
          password: password,
        );
      } else {
        signedIn = await widget.services.authRepository.signIn(
          email: email,
          password: password,
        );
      }
      if (kDebugMode) {
        await _saveDebugAccount(
          role: signedIn.role,
          email: email,
          password: password,
        );
      }
    } on FirebaseAuthException catch (e) {
      setState(() => _error = _mapAuthError(e));
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _debugQuickLogin(UserRole targetRole) async {
    if (!kDebugMode || _loading) return;

    if (targetRole == UserRole.admin) {
      var email = _savedDebugAdminEmail?.trim() ?? '';
      var pass = _savedDebugAdminPass ?? '';
      if (email.isEmpty || pass.isEmpty) {
        final configured = await _showDebugCredentialsDialog(UserRole.admin);
        if (!configured || !mounted) return;
        email = _savedDebugAdminEmail?.trim() ?? '';
        pass = _savedDebugAdminPass ?? '';
      }
      if (email.isEmpty || pass.isEmpty) return;

      setState(() {
        _loading = true;
        _error = null;
      });
      try {
        final user = await widget.services.authRepository.signIn(
          email: email,
          password: pass,
        );
        if (!user.isAdmin && mounted) {
          setState(() {
            _error =
                'Akun $email berperan ${user.role.label}, bukan Admin. Klik Atur pada panel Debug untuk mengganti akun Admin.';
          });
        }
      } on FirebaseAuthException catch (e) {
        if (mounted) setState(() => _error = _mapAuthError(e));
      } catch (e) {
        if (mounted) {
          setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
        }
      } finally {
        if (mounted) setState(() => _loading = false);
      }
      return;
    }

    // Target: Satpam / Security — uses saved debug account, or auto-provisions
    // a real Firebase Auth security test account on first click.
    final email = (_savedDebugSecurityEmail?.trim().isNotEmpty == true)
        ? _savedDebugSecurityEmail!.trim()
        : _kDefaultDebugSecurityEmail;
    final pass = (_savedDebugSecurityPass?.isNotEmpty == true)
        ? _savedDebugSecurityPass!
        : _kDefaultDebugSecurityPass;

    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.services.authRepository.signIn(
        email: email,
        password: pass,
      );
      await _saveDebugAccount(
        role: UserRole.security,
        email: email,
        password: pass,
      );
    } on FirebaseAuthException catch (e) {
      if ((e.code == 'user-not-found' || e.code == 'invalid-credential') &&
          email == _kDefaultDebugSecurityEmail) {
        try {
          await widget.services.authRepository.registerOfficer(
            name: 'Satpam Debug',
            email: email,
            password: pass,
          );
          await _saveDebugAccount(
            role: UserRole.security,
            email: email,
            password: pass,
          );
        } on FirebaseAuthException catch (regErr) {
          if (mounted) setState(() => _error = _mapAuthError(regErr));
        } catch (regErr) {
          if (mounted) {
            setState(
              () => _error = regErr.toString().replaceFirst('Exception: ', ''),
            );
          }
        }
      } else {
        if (mounted) setState(() => _error = _mapAuthError(e));
      }
    } catch (e) {
      if (mounted) {
        setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<bool> _showDebugCredentialsDialog(UserRole role) async {
    final isAdmin = role == UserRole.admin;
    final emailCtrl = TextEditingController(
      text: isAdmin
          ? (_savedDebugAdminEmail ?? '')
          : (_savedDebugSecurityEmail ?? _kDefaultDebugSecurityEmail),
    );
    final passCtrl = TextEditingController(
      text: isAdmin
          ? (_savedDebugAdminPass ?? '')
          : (_savedDebugSecurityPass ?? _kDefaultDebugSecurityPass),
    );
    String? dialogError;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(22),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isAdmin
                        ? 'Atur Debug Login Admin'
                        : 'Atur Debug Login Satpam',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Disimpan lokal di perangkat dev (hanya aktif saat mode debug).',
                    style: Theme.of(ctx).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 16),
                  if (dialogError != null) ...[
                    Text(
                      dialogError!,
                      style: Theme.of(ctx)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: ctx.palette.danger),
                    ),
                    const SizedBox(height: 10),
                  ],
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: isAdmin ? 'Email Admin' : 'Email Satpam',
                      hintText: isAdmin
                          ? 'admin@perusahaan.co.id'
                          : _kDefaultDebugSecurityEmail,
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Kata sandi',
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Batal'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          if (!emailCtrl.text.trim().contains('@') ||
                              passCtrl.text.length < 6) {
                            setDialogState(() {
                              dialogError =
                                  'Masukkan email valid dan sandi minimal 6 karakter.';
                            });
                            return;
                          }
                          Navigator.of(ctx).pop(true);
                        },
                        child: const Text('Simpan & Masuk'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (saved == true) {
      await _saveDebugAccount(
        role: role,
        email: emailCtrl.text.trim(),
        password: passCtrl.text,
      );
    }

    emailCtrl.dispose();
    passCtrl.dispose();
    return saved == true;
  }

  String _mapAuthError(FirebaseAuthException e) {
    final msg = e.message?.trim() ?? '';
    return switch (e.code) {
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' =>
        'Email atau kata sandi salah, atau akun belum terdaftar di sistem ini.',
      'email-already-in-use' => 'Email ini sudah terdaftar. Silakan masuk.',
      'weak-password' => 'Kata sandi terlalu lemah (minimal 6 karakter).',
      'invalid-email' => 'Format email tidak valid.',
      'user-disabled' => 'Akun ini dinonaktifkan. Hubungi Admin pos.',
      'operation-not-allowed' || 'configuration-not-found' =>
        'Metode login Email/Password belum aktif di Firebase Console.',
      'unauthorized-domain' =>
        'Domain ini belum terdaftar di Authorized Domains Firebase Authentication.',
      'network-request-failed' => 'Koneksi internet bermasalah. Coba lagi.',
      'too-many-requests' => 'Terlalu banyak percobaan. Tunggu sebentar.',
      _ => (msg.isNotEmpty && msg.toLowerCase() != 'error')
          ? '$msg (${e.code})'
          : 'Gagal melakukan autentikasi (${e.code}). Pastikan akun sudah terdaftar.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 960;
    final isTablet = width >= 600 && width < 960;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                isWide ? 28 : (isTablet ? 24 : 16),
                12,
                isWide ? 28 : (isTablet ? 24 : 16),
                4,
              ),
              child: Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: widget.services.themeController.toggle,
                  icon: Icon(
                    context.isDarkShift ? LucideIcons.sun : LucideIcons.moon,
                    size: 16,
                  ),
                  label: Text(
                    context.isDarkShift ? 'Light Industrial' : 'Dark Shift',
                  ),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(
                    isWide ? 28 : (isTablet ? 24 : 16),
                    8,
                    isWide ? 28 : (isTablet ? 24 : 16),
                    24,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: isWide ? (width >= 1280 ? 960 : 880) : (isTablet ? 480 : 420),
                    ),
                    child: isWide
                        ? Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Expanded(child: _buildBrandPanel(context)),
                              SizedBox(width: width >= 1200 ? 52 : 32),
                              SizedBox(
                                width: 400,
                                child: _buildFormCard(context),
                              ),
                            ],
                          )
                        : Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _buildCompactBrandHeader(context),
                              const SizedBox(height: 20),
                              _buildFormCard(context),
                            ],
                          ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactBrandHeader(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: p.accent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(LucideIcons.shieldCheck, size: 18, color: p.accentOn),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                AppConfig.appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.headlineSmall,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          'Keamanan kunjungan tamu & kartu VISITOR',
          style: textTheme.bodySmall,
        ),
      ],
    );
  }

  Widget _buildBrandPanel(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: p.accent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(LucideIcons.shieldCheck, size: 20, color: p.accentOn),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                AppConfig.appName,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.headlineMedium,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          'Log keamanan kunjungan pos security',
          style: textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          'Catat setiap tamu, vendor, atau kurir yang masuk, verifikasi identitas (KTP/SIM/Paspor/lainnya) dengan kartu VISITOR bernomor, pantau durasi kunjungan, dan cetak laporan.',
          style: textTheme.bodyMedium?.copyWith(color: p.textSecondary),
        ),
        const SizedBox(height: 24),
        // Product preview moment: physical visitor card preview
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            border: Border.all(color: p.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const VisitorCardBadge(
                    cardNumber: 'VIS-04',
                    tone: BadgeTone.active,
                    large: true,
                  ),
                  const Spacer(),
                  Text(
                    '01j 14m',
                    style: AppTheme.mono(
                      color: p.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                'Hendra Wijaya',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'PT Sinar Baja · Meeting Ruang Operasional',
                style: textTheme.bodySmall,
              ),
              const SizedBox(height: 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(LucideIcons.creditCard, size: 15, color: p.textMuted),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Verifikasi nomor kartu VISITOR saat pengembalian untuk Check-Out cepat',
                      style: textTheme.labelSmall,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFormCard(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(AppTheme.radiusPanel),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _isRegister ? 'Daftar petugas pos' : 'Masuk ke pos security',
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            _isRegister
                ? 'Akun baru otomatis mendapat peran Petugas Security.'
                : 'Gunakan akun Firebase yang terdaftar di sistem.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 20),
          if (_isRegister) ...[
            TextField(
              controller: _nameCtrl,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Nama petugas',
                hintText: 'Contoh: Budi Santoso',
              ),
            ),
            const SizedBox(height: 12),
          ],
          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Email',
              hintText: 'petugas@perusahaan.co.id',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _passwordCtrl,
            obscureText: _obscurePassword,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _loading ? null : _submit(),
            decoration: InputDecoration(
              labelText: 'Kata sandi',
              suffixIcon: IconButton(
                onPressed: () =>
                    setState(() => _obscurePassword = !_obscurePassword),
                icon: Icon(
                  _obscurePassword ? LucideIcons.eye : LucideIcons.eyeOff,
                  size: 16,
                ),
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.dangerTint,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: p.danger.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  Icon(LucideIcons.circleAlert, size: 16, color: p.danger),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _error!,
                      style: textTheme.bodySmall?.copyWith(color: p.danger),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _loading ? null : _submit,
            child: _loading
                ? SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: context.isDarkShift ? p.canvas : p.accentOn,
                    ),
                  )
                : Text(_isRegister ? 'Daftar dan masuk' : 'Masuk'),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _loading
                ? null
                : () => setState(() {
                      _isRegister = !_isRegister;
                      _error = null;
                    }),
            child: Text(
              _isRegister
                  ? 'Sudah punya akun? Masuk di sini'
                  : 'Belum punya akun? Daftar petugas baru',
            ),
          ),
          if (kDebugMode) ...[
            const SizedBox(height: 12),
            const Divider(height: 1),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: p.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.bug, size: 14, color: p.accentInk),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Debug Quick Login',
                          style: textTheme.labelMedium?.copyWith(
                            color: p.accentInk,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      PopupMenuButton<UserRole>(
                        tooltip: 'Atur akun debug',
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          LucideIcons.settings2,
                          size: 15,
                          color: p.textMuted,
                        ),
                        onSelected: (role) => _showDebugCredentialsDialog(role),
                        itemBuilder: (_) => const [
                          PopupMenuItem(
                            value: UserRole.admin,
                            child: Text('Atur akun Debug Admin'),
                          ),
                          PopupMenuItem(
                            value: UserRole.security,
                            child: Text('Atur akun Debug Satpam'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _loading
                              ? null
                              : () => _debugQuickLogin(UserRole.admin),
                          icon: const Icon(LucideIcons.shield, size: 15),
                          label: const Text('Admin'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _loading
                              ? null
                              : () => _debugQuickLogin(UserRole.security),
                          icon: const Icon(LucideIcons.userCheck, size: 15),
                          label: const Text('Satpam'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Admin: ${_savedDebugAdminEmail ?? 'belum diatur (klik untuk isi 1×)'} · Satpam: ${_savedDebugSecurityEmail ?? _kDefaultDebugSecurityEmail}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
