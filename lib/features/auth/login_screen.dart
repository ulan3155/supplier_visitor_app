import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/config/app_config.dart';
import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../widgets/visitor_card_badge.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.services});

  final AppServices services;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _isRegister = false;
  bool _obscurePassword = true;
  bool _loading = false;
  String? _error;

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
      if (_isRegister) {
        await widget.services.authRepository.registerOfficer(
          name: name,
          email: email,
          password: password,
        );
      } else {
        await widget.services.authRepository.signIn(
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

  String _mapAuthError(FirebaseAuthException e) {
    return switch (e.code) {
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' =>
        'Email atau kata sandi tidak sesuai',
      'email-already-in-use' => 'Email ini sudah terdaftar',
      'weak-password' => 'Kata sandi terlalu lemah (minimal 6 karakter)',
      'invalid-email' => 'Format email tidak valid',
      'network-request-failed' => 'Koneksi internet bermasalah. Coba lagi.',
      'too-many-requests' => 'Terlalu banyak percobaan. Tunggu sebentar.',
      _ => e.message ?? 'Gagal melakukan autentikasi (${e.code})',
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
            Text(AppConfig.appName, style: textTheme.headlineSmall),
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
            Text(AppConfig.appName, style: textTheme.headlineMedium),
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
        ],
      ),
    );
  }
}
