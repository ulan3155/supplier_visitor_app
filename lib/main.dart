import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:supabase_flutter/supabase_flutter.dart' as sb;

import 'core/config/app_config.dart';
import 'core/di/app_services.dart';
import 'core/theme/app_theme.dart';
import 'core/theme/theme_controller.dart';
import 'features/auth/login_screen.dart';
import 'firebase_options.dart';
import 'models/app_user.dart';
import 'widgets/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Never show a silent blank/grey box if a widget throws at runtime.
  ErrorWidget.builder = (FlutterErrorDetails details) {
    return Material(
      color: const Color(0xFFF5F6F7),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Terjadi kesalahan tampilan',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFFB91C1C),
                  ),
                ),
                const SizedBox(height: 8),
                SelectableText(
                  details.exceptionAsString(),
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF111315),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  };

  final themeController = ThemeController();
  await themeController.load();

  String? initError;
  var firebaseReady = false;

  if (DefaultFirebaseOptions.isConfigured) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      firebaseReady = true;

      if (AppConfig.hasSupabaseConfig) {
        try {
          await sb.Supabase.initialize(
            url: AppConfig.supabaseUrl,
            publishableKey: AppConfig.supabaseAnonKey,
            accessToken: () async =>
                FirebaseAuth.instance.currentUser?.getIdToken(),
          );
        } catch (e) {
          debugPrint('Supabase init warning: $e');
        }
      }
    } catch (e) {
      initError = e.toString();
    }
  }

  runApp(
    PosGateApp(
      themeController: themeController,
      firebaseReady: firebaseReady,
      initError: initError,
    ),
  );
}

class PosGateApp extends StatefulWidget {
  const PosGateApp({
    super.key,
    required this.themeController,
    required this.firebaseReady,
    this.initError,
  });

  final ThemeController themeController;
  final bool firebaseReady;
  final String? initError;

  @override
  State<PosGateApp> createState() => _PosGateAppState();
}

class _PosGateAppState extends State<PosGateApp> {
  AppServices? _services;
  late final ThemeData _lightTheme;
  late final ThemeData _darkTheme;

  @override
  void initState() {
    super.initState();
    _lightTheme = AppTheme.buildLight();
    _darkTheme = AppTheme.buildDark();
    if (widget.firebaseReady) {
      _services = AppServices.create(themeController: widget.themeController);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.themeController,
      builder: (context, _) {
        return MaterialApp(
          title: '${AppConfig.appName} — ${AppConfig.appSubtitle}',
          debugShowCheckedModeBanner: false,
          theme: _lightTheme,
          darkTheme: _darkTheme,
          themeMode: widget.themeController.mode,
          home: widget.firebaseReady && _services != null
              ? _AuthGate(services: _services!)
              : _FirebaseSetupRequiredScreen(
                  themeController: widget.themeController,
                  initError: widget.initError,
                ),
        );
      },
    );
  }
}

class _AuthGate extends StatefulWidget {
  const _AuthGate({required this.services});

  final AppServices services;

  @override
  State<_AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<_AuthGate> {
  late final Stream<User?> _authStream;
  String? _watchedUid;
  Stream<AppUser?>? _profileStream;

  @override
  void initState() {
    super.initState();
    _authStream = widget.services.authRepository.authStateChanges;
  }

  Stream<AppUser?> _getProfileStream(String uid) {
    if (_watchedUid != uid || _profileStream == null) {
      _watchedUid = uid;
      _profileStream = widget.services.authRepository.watchProfile(uid);
    }
    return _profileStream!;
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: _authStream,
      builder: (context, authSnap) {
        if (authSnap.hasError) {
          return _ErrorRecoveryScaffold(
            title: 'Gagal memuat sesi autentikasi',
            message: authSnap.error.toString(),
            onAction: () => setState(() {}),
            actionLabel: 'Coba lagi',
          );
        }

        if (authSnap.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        final firebaseUser = authSnap.data;
        if (firebaseUser == null) {
          _watchedUid = null;
          _profileStream = null;
          return LoginScreen(services: widget.services);
        }

        return StreamBuilder<AppUser?>(
          stream: _getProfileStream(firebaseUser.uid),
          builder: (context, profileSnap) {
            if (profileSnap.hasError) {
              return _ErrorRecoveryScaffold(
                title: 'Gagal membaca profil petugas',
                message: profileSnap.error.toString(),
                onAction: widget.services.authRepository.signOut,
                actionLabel: 'Keluar & masuk ulang',
              );
            }

            if (profileSnap.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }

            final profile = profileSnap.data;
            if (profile == null) {
              return _BootstrapProfileView(
                services: widget.services,
                firebaseUser: firebaseUser,
              );
            }

            if (!profile.isActive) {
              return Scaffold(
                body: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            LucideIcons.shieldOff,
                            size: 32,
                            color: context.palette.danger,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Akun dinonaktifkan',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Akun ${profile.email} saat ini tidak aktif. Hubungi Admin atau Supervisor pos.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 20),
                          OutlinedButton(
                            onPressed: widget.services.authRepository.signOut,
                            child: const Text('Keluar'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            return AppShell(services: widget.services, currentUser: profile);
          },
        );
      },
    );
  }
}

class _ErrorRecoveryScaffold extends StatelessWidget {
  const _ErrorRecoveryScaffold({
    required this.title,
    required this.message,
    required this.onAction,
    required this.actionLabel,
  });

  final String title;
  final String message;
  final VoidCallback onAction;
  final String actionLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(LucideIcons.triangleAlert, size: 32, color: p.danger),
                const SizedBox(height: 12),
                Text(title, style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 8),
                SelectableText(
                  message,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
                const SizedBox(height: 20),
                OutlinedButton(
                  onPressed: onAction,
                  child: Text(actionLabel),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BootstrapProfileView extends StatelessWidget {
  const _BootstrapProfileView({
    required this.services,
    required this.firebaseUser,
  });

  final AppServices services;
  final User firebaseUser;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(
                'Menyiapkan profil petugas ${firebaseUser.email ?? ''}...',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              const SizedBox(height: 16),
              TextButton(
                onPressed: services.authRepository.signOut,
                child: const Text('Kembali ke halaman masuk'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FirebaseSetupRequiredScreen extends StatelessWidget {
  const _FirebaseSetupRequiredScreen({
    required this.themeController,
    this.initError,
  });

  final ThemeController themeController;
  final String? initError;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 560),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(AppTheme.radiusPanel),
                  border: Border.all(color: p.border),
                ),
                child: Column(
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
                          child: Icon(
                            LucideIcons.shieldCheck,
                            size: 18,
                            color: p.accentOn,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            'Hubungkan Firebase Project',
                            style: textTheme.titleLarge,
                          ),
                        ),
                        IconButton(
                          onPressed: themeController.toggle,
                          icon: Icon(
                            context.isDarkShift
                                ? LucideIcons.sun
                                : LucideIcons.moon,
                            size: 18,
                          ),
                          tooltip: 'Ubah tema',
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Text(
                      initError ??
                          'File lib/firebase_options.dart masih menggunakan placeholder. Jalankan perintah berikut di terminal untuk menghubungkan project supplier-visitor-app dari akun Google kedua Anda:',
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: p.surfaceSubtle,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: p.border),
                      ),
                      child: SelectableText(
                        'npx -y firebase-tools@latest login:add\n'
                        'npx -y firebase-tools@latest login:use <email-akun-kedua>\n'
                        'flutterfire configure --project=supplier-visitor-app --platforms=android,web\n'
                        'npx -y firebase-tools@latest deploy --only auth,firestore --project supplier-visitor-app',
                        style: AppTheme.mono(color: p.textPrimary, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
