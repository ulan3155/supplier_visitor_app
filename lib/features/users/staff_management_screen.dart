import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/config/app_config.dart';
import '../../core/di/app_services.dart';
import '../../core/theme/app_theme.dart';
import '../../models/app_user.dart';
import '../../models/pos_settings.dart';
import '../../widgets/pos_page_layout.dart';
import '../../widgets/visitor_card_badge.dart';

/// Admin-only console for managing security/admin staff and pos configuration.
class StaffManagementScreen extends StatefulWidget {
  const StaffManagementScreen({
    super.key,
    required this.services,
    required this.currentUser,
    required this.settings,
  });

  final AppServices services;
  final AppUser currentUser;
  final PosSettings settings;

  @override
  State<StaffManagementScreen> createState() => _StaffManagementScreenState();
}

class _StaffManagementScreenState extends State<StaffManagementScreen> {
  late TextEditingController _companyCtrl;
  late TextEditingController _siteCtrl;
  late int _overstayHours;
  bool _savingSettings = false;

  @override
  void initState() {
    super.initState();
    _companyCtrl = TextEditingController(
      text: widget.settings.companyDisplayName,
    );
    _siteCtrl = TextEditingController(text: widget.settings.siteLocation);
    _overstayHours = widget.settings.overstayHours;
  }

  @override
  void didUpdateWidget(covariant StaffManagementScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.settings != widget.settings && !_savingSettings) {
      _companyCtrl.text = widget.settings.companyDisplayName;
      _siteCtrl.text = widget.settings.siteLocation;
      _overstayHours = widget.settings.overstayHours;
    }
  }

  @override
  void dispose() {
    _companyCtrl.dispose();
    _siteCtrl.dispose();
    super.dispose();
  }

  Future<void> _savePosSettings() async {
    setState(() => _savingSettings = true);
    try {
      await widget.services.authRepository.saveSettings(
        settings: widget.settings.copyWith(
          companyDisplayName: _companyCtrl.text.trim().isEmpty
              ? AppConfig.defaultCompanyName
              : _companyCtrl.text.trim(),
          siteLocation: _siteCtrl.text.trim(),
          overstayHours: _overstayHours,
        ),
        actorUid: widget.currentUser.uid,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Pengaturan pos berhasil disimpan')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan pengaturan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _savingSettings = false);
    }
  }

  Future<void> _createStaffDialog() async {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    var role = UserRole.security;
    String? dialogError;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          insetPadding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tambah akun petugas',
                    style: Theme.of(ctx).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  if (dialogError != null) ...[
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: ctx.palette.dangerTint,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        dialogError!,
                        style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                              color: ctx.palette.danger,
                            ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: nameCtrl,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Nama lengkap *',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Email login *',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: passCtrl,
                    obscureText: true,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      labelText: 'Kata sandi awal (min. 6 karakter) *',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<UserRole>(
                    initialValue: role,
                    decoration: const InputDecoration(labelText: 'Peran'),
                    items: UserRole.values
                        .map(
                          (r) => DropdownMenuItem(
                            value: r,
                            child: Text(r.label),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => role = v);
                    },
                  ),
                  const SizedBox(height: 20),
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
                          if (nameCtrl.text.trim().isEmpty) {
                            setDialogState(
                              () => dialogError = 'Nama lengkap wajib diisi.',
                            );
                            return;
                          }
                          final email = emailCtrl.text.trim();
                          if (email.isEmpty || !email.contains('@')) {
                            setDialogState(
                              () => dialogError = 'Format email tidak valid.',
                            );
                            return;
                          }
                          if (passCtrl.text.length < 6) {
                            setDialogState(
                              () => dialogError =
                                  'Kata sandi minimal 6 karakter.',
                            );
                            return;
                          }
                          Navigator.of(ctx).pop(true);
                        },
                        child: const Text('Buat akun'),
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

    if (confirmed == true && mounted) {
      try {
        await widget.services.authRepository.createStaffByAdmin(
          name: nameCtrl.text,
          email: emailCtrl.text,
          password: passCtrl.text,
          role: role,
        );
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Akun ${nameCtrl.text} berhasil dibuat')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal membuat akun: $e')),
          );
        }
      }
    }

    nameCtrl.dispose();
    emailCtrl.dispose();
    passCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return PosPageLayout(
      title: 'Admin & Pengaturan Pos',
      subtitle:
          'Kelola petugas security, batas jam overstay, dan identitas kop laporan PDF.',
      actions: [
        FilledButton.icon(
          onPressed: _createStaffDialog,
          icon: const Icon(LucideIcons.userPlus, size: 16),
          label: const Text('Tambah Petugas'),
        ),
      ],
      children: [

              // Pos settings card
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                  border: Border.all(color: p.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Pengaturan pos & overstay',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final companyField = TextField(
                          controller: _companyCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Nama perusahaan (kop laporan & kartu)',
                          ),
                        );
                        final siteField = TextField(
                          controller: _siteCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Lokasi pos security',
                          ),
                        );
                        final overstayField = DropdownButtonFormField<int>(
                          initialValue: _overstayHours,
                          decoration: const InputDecoration(
                            labelText: 'Batas overstay',
                          ),
                          items: const [2, 3, 4, 6, 8, 12, 24]
                              .map(
                                (h) => DropdownMenuItem(
                                  value: h,
                                  child: Text('$h jam'),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setState(() => _overstayHours = v);
                          },
                        );

                        if (constraints.maxWidth < 760) {
                          return Column(
                            children: [
                              companyField,
                              const SizedBox(height: 12),
                              siteField,
                              const SizedBox(height: 12),
                              overstayField,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(flex: 2, child: companyField),
                            const SizedBox(width: 12),
                            Expanded(flex: 2, child: siteField),
                            const SizedBox(width: 12),
                            Expanded(child: overstayField),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 16),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final backendText = Text(
                          AppConfig.hasSupabaseConfig
                              ? 'Backend aktif: Firebase Auth + ${AppConfig.isSupabaseDbActive ? "Supabase Postgres" : "Cloud Firestore"} + Supabase Storage'
                              : 'Backend aktif: Firebase Auth + Cloud Firestore (Supabase Storage siap dihubungkan via --dart-define)',
                          style: textTheme.labelSmall,
                        );
                        final saveBtn = FilledButton(
                          onPressed: _savingSettings ? null : _savePosSettings,
                          child: const Text('Simpan pengaturan'),
                        );
                        if (constraints.maxWidth < 520) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              backendText,
                              const SizedBox(height: 12),
                              saveBtn,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: backendText),
                            const SizedBox(width: 12),
                            saveBtn,
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Staff management header
              Text('Daftar petugas & admin', style: textTheme.titleLarge),
              const SizedBox(height: 12),

              StreamBuilder<List<AppUser>>(
                stream: widget.services.authRepository.watchAllStaff(),
                builder: (context, snap) {
                  if (snap.connectionState == ConnectionState.waiting) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: CircularProgressIndicator(),
                      ),
                    );
                  }
                  final staff = snap.data ?? const <AppUser>[];
                  return Container(
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
                      border: Border.all(color: p.border),
                    ),
                    child: Column(
                      children: List.generate(staff.length, (i) {
                        final member = staff[i];
                        final isSelf = member.uid == widget.currentUser.uid;
                        return Column(
                          children: [
                            if (i > 0) const Divider(),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 14,
                              ),
                              child: LayoutBuilder(
                                builder: (context, constraints) {
                                  final compact = constraints.maxWidth < 600;
                                  final userInfo = Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Wrap(
                                        spacing: 8,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          Text(
                                            member.name,
                                            style: textTheme.bodyMedium?.copyWith(
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          if (isSelf)
                                            Text(
                                              '(Anda)',
                                              style: textTheme.labelSmall,
                                            ),
                                        ],
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${member.email} · ${member.role.label}',
                                        style: textTheme.bodySmall,
                                      ),
                                    ],
                                  );

                                  final actions = Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      StatusLabel(
                                        label: member.isActive
                                            ? 'Aktif'
                                            : 'Nonaktif',
                                        tone: member.isActive
                                            ? BadgeTone.completed
                                            : BadgeTone.neutral,
                                      ),
                                      if (!isSelf) ...[
                                        OutlinedButton(
                                          onPressed: () => widget
                                              .services.authRepository
                                              .updateStaff(
                                            uid: member.uid,
                                            name: member.name,
                                            role: member.isAdmin
                                                ? UserRole.security
                                                : UserRole.admin,
                                            isActive: member.isActive,
                                          ),
                                          child: Text(
                                            member.isAdmin
                                                ? 'Jadikan Security'
                                                : 'Jadikan Admin',
                                          ),
                                        ),
                                        IconButton(
                                          onPressed: () => widget
                                              .services.authRepository
                                              .updateStaff(
                                            uid: member.uid,
                                            name: member.name,
                                            role: member.role,
                                            isActive: !member.isActive,
                                          ),
                                          icon: Icon(
                                            member.isActive
                                                ? LucideIcons.userX
                                                : LucideIcons.userCheck,
                                            size: 16,
                                            color: member.isActive
                                                ? p.danger
                                                : p.success,
                                          ),
                                          tooltip: member.isActive
                                              ? 'Nonaktifkan akun'
                                              : 'Aktifkan akun',
                                        ),
                                      ],
                                    ],
                                  );

                                  if (compact) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        userInfo,
                                        const SizedBox(height: 10),
                                        actions,
                                      ],
                                    );
                                  }
                                  return Row(
                                    children: [
                                      Expanded(child: userInfo),
                                      const SizedBox(width: 12),
                                      actions,
                                    ],
                                  );
                                },
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  );
                },
              ),
      ],
    );
  }
}
