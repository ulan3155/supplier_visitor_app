import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/config/app_config.dart';
import '../core/di/app_services.dart';
import '../core/theme/app_theme.dart';
import '../features/cards/visitor_cards_screen.dart';
import '../features/checkin/checkin_screen.dart';
import '../features/checkout/checkout_screen.dart';
import '../features/dashboard/dashboard_screen.dart';
import '../features/history/history_screen.dart';
import '../features/reports/report_screen.dart';
import '../features/users/staff_management_screen.dart';
import '../features/visitors/visitors_screen.dart';
import '../models/app_user.dart';
import '../models/pos_settings.dart';
import '../models/visit.dart';
import '../models/visitor_card.dart';

class _NavItem {
  const _NavItem({
    required this.id,
    required this.label,
    required this.icon,
  });

  final String id;
  final String label;
  final IconData icon;
}

class AppShell extends StatefulWidget {
  const AppShell({
    super.key,
    required this.services,
    required this.currentUser,
  });

  final AppServices services;
  final AppUser currentUser;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  String _selectedId = 'dashboard';
  late final Stream<PosSettings> _settingsStream;
  late final Stream<List<VisitorCard>> _cardsStream;
  late final Stream<List<Visit>> _visitsStream;

  @override
  void initState() {
    super.initState();
    _settingsStream = widget.services.authRepository.watchSettings();
    _cardsStream = widget.services.visitorCardRepository.watchCards();
    _visitsStream = widget.services.visitRepository.watchVisits(limit: 50);
  }

  List<_NavItem> get _navItems => [
        const _NavItem(
          id: 'dashboard',
          label: 'Dashboard',
          icon: LucideIcons.layoutDashboard,
        ),
        const _NavItem(
          id: 'checkin',
          label: 'Check-In',
          icon: LucideIcons.logIn,
        ),
        const _NavItem(
          id: 'checkout',
          label: 'Check-Out',
          icon: LucideIcons.logOut,
        ),
        const _NavItem(
          id: 'visitors',
          label: 'Visitor',
          icon: LucideIcons.users,
        ),
        const _NavItem(
          id: 'history',
          label: 'Riwayat',
          icon: LucideIcons.clock,
        ),
        const _NavItem(
          id: 'reports',
          label: 'Laporan',
          icon: LucideIcons.fileText,
        ),
        const _NavItem(
          id: 'cards',
          label: 'Kartu Visitor',
          icon: LucideIcons.creditCard,
        ),
        if (widget.currentUser.isAdmin)
          const _NavItem(
            id: 'admin',
            label: 'Admin',
            icon: LucideIcons.slidersHorizontal,
          ),
      ];

  @override
  Widget build(BuildContext context) {
    final isDesktop = MediaQuery.sizeOf(context).width >= 960;
    final items = _navItems;
    final activeIndex = items.indexWhere((e) => e.id == _selectedId);
    final safeIndex = activeIndex >= 0 ? activeIndex : 0;
    final currentId = items[safeIndex].id;

    return StreamBuilder<PosSettings>(
      stream: _settingsStream,
      initialData: PosSettings.defaults,
      builder: (context, settingsSnap) {
        final settings = settingsSnap.data ?? PosSettings.defaults;

        return StreamBuilder<List<VisitorCard>>(
          stream: _cardsStream,
          builder: (context, cardsSnap) {
            final cards = cardsSnap.data ?? const <VisitorCard>[];

            return StreamBuilder<List<Visit>>(
              stream: _visitsStream,
              builder: (context, visitsSnap) {
                final visits = visitsSnap.data ?? const <Visit>[];
                final activeCount = visits.where((v) => v.isActive).length;

                final content = _buildPage(
                  id: currentId,
                  visits: visits,
                  cards: cards,
                  settings: settings,
                );

                if (isDesktop) {
                  return Scaffold(
                    body: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _buildSidebar(
                          context,
                          items: items,
                          selectedId: currentId,
                          activeCount: activeCount,
                        ),
                        Expanded(child: content),
                      ],
                    ),
                  );
                }

                // Mobile Android / narrow viewport shell
                final mobileItems = items.take(5).toList();
                final mobileIdx =
                    mobileItems.indexWhere((e) => e.id == currentId);

                return Scaffold(
                  appBar: AppBar(
                    title: Row(
                      children: [
                        Container(
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            color: context.palette.accent,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Icon(
                            LucideIcons.shieldCheck,
                            size: 15,
                            color: context.palette.accentOn,
                          ),
                        ),
                        const SizedBox(width: 10),
                        const Text(AppConfig.appName),
                      ],
                    ),
                    actions: [
                      _mobileNavAction(
                        context,
                        selected: currentId == 'reports',
                        icon: LucideIcons.fileText,
                        tooltip: 'Laporan PDF',
                        onPressed: () =>
                            setState(() => _selectedId = 'reports'),
                      ),
                      _mobileNavAction(
                        context,
                        selected: currentId == 'cards',
                        icon: LucideIcons.creditCard,
                        tooltip: 'Master Kartu Visitor',
                        onPressed: () => setState(() => _selectedId = 'cards'),
                      ),
                      if (widget.currentUser.isAdmin)
                        _mobileNavAction(
                          context,
                          selected: currentId == 'admin',
                          icon: LucideIcons.slidersHorizontal,
                          tooltip: 'Admin & Pengaturan',
                          onPressed: () =>
                              setState(() => _selectedId = 'admin'),
                        ),
                      IconButton(
                        onPressed: widget.services.themeController.toggle,
                        icon: Icon(
                          context.isDarkShift
                              ? LucideIcons.sun
                              : LucideIcons.moon,
                          size: 18,
                        ),
                        tooltip: context.isDarkShift
                            ? 'Ubah ke Light Industrial'
                            : 'Ubah ke Dark Shift',
                      ),
                      IconButton(
                        onPressed: widget.services.authRepository.signOut,
                        icon: const Icon(LucideIcons.logOut, size: 18),
                        tooltip: 'Keluar',
                      ),
                    ],
                  ),
                  body: content,
                  bottomNavigationBar: Container(
                    decoration: BoxDecoration(
                      border: Border(
                        top: BorderSide(color: context.palette.border),
                      ),
                    ),
                    child: NavigationBar(
                      selectedIndex: mobileIdx >= 0 ? mobileIdx : 0,
                      onDestinationSelected: (idx) =>
                          setState(() => _selectedId = mobileItems[idx].id),
                      destinations: mobileItems
                          .map(
                            (e) => NavigationDestination(
                              icon: Icon(e.icon, size: 18),
                              label: e.label,
                            ),
                          )
                          .toList(),
                    ),
                  ),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _mobileNavAction(
    BuildContext context, {
    required bool selected,
    required IconData icon,
    required String tooltip,
    required VoidCallback onPressed,
  }) {
    final p = context.palette;
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      style: selected
          ? IconButton.styleFrom(
              backgroundColor: p.accentTint,
              foregroundColor: p.accentInk,
            )
          : null,
      icon: Icon(icon, size: 18),
    );
  }

  Widget _buildSidebar(
    BuildContext context, {
    required List<_NavItem> items,
    required String selectedId,
    required int activeCount,
  }) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: 248,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(right: BorderSide(color: p.border)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 20, 16, 16),
            child: Row(
              children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Icon(
                    LucideIcons.shieldCheck,
                    size: 16,
                    color: p.accentOn,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(AppConfig.appName, style: textTheme.titleMedium),
                      Text(
                        'Pos Keamanan',
                        style: textTheme.labelSmall,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                  child: Text('Operasional', style: textTheme.labelSmall),
                ),
                ...items.map((item) {
                  final selected = item.id == selectedId;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: InkWell(
                      onTap: () => setState(() => _selectedId = item.id),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        height: 36,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: selected ? p.accentTint : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: selected
                                ? p.accent.withValues(alpha: 0.35)
                                : Colors.transparent,
                          ),
                        ),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 20,
                              child: Icon(
                                item.icon,
                                size: 17,
                                color: selected ? p.accentInk : p.textMuted,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                item.label,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: selected
                                      ? p.accentInk
                                      : p.textSecondary,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                            ),
                            if ((item.id == 'dashboard' ||
                                    item.id == 'checkout') &&
                                activeCount > 0)
                              Text(
                                '$activeCount',
                                style: AppTheme.mono(
                                  color: p.accentInk,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const Divider(),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InkWell(
                  onTap: widget.services.themeController.toggle,
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 36,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: p.surfaceSubtle,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          context.isDarkShift
                              ? LucideIcons.sun
                              : LucideIcons.moon,
                          size: 16,
                          color: p.textSecondary,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            context.isDarkShift
                                ? 'Dark Shift'
                                : 'Light Industrial',
                            style: textTheme.bodySmall?.copyWith(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text('Ubah', style: textTheme.labelSmall),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.currentUser.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: p.textPrimary,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          Text(
                            widget.currentUser.role.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: widget.services.authRepository.signOut,
                      icon: Icon(
                        LucideIcons.logOut,
                        size: 16,
                        color: p.textSecondary,
                      ),
                      tooltip: 'Keluar',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPage({
    required String id,
    required List<Visit> visits,
    required List<VisitorCard> cards,
    required PosSettings settings,
  }) {
    return switch (id) {
      'checkin' => CheckInScreen(
          services: widget.services,
          currentUser: widget.currentUser,
          cards: cards,
          recentVisits: visits,
          onSaved: () => setState(() => _selectedId = 'dashboard'),
        ),
      'checkout' => CheckOutScreen(
          services: widget.services,
          currentUser: widget.currentUser,
          visits: visits,
          settings: settings,
        ),
      'visitors' => VisitorsScreen(
          services: widget.services,
          currentUser: widget.currentUser,
        ),
      'history' => HistoryScreen(
          services: widget.services,
          currentUser: widget.currentUser,
          settings: settings,
        ),
      'reports' => ReportScreen(
          services: widget.services,
          currentUser: widget.currentUser,
          settings: settings,
        ),
      'cards' => VisitorCardsScreen(
          services: widget.services,
          currentUser: widget.currentUser,
          cards: cards,
          settings: settings,
        ),
      'admin' when widget.currentUser.isAdmin => StaffManagementScreen(
          services: widget.services,
          currentUser: widget.currentUser,
          settings: settings,
        ),
      _ => DashboardScreen(
          services: widget.services,
          currentUser: widget.currentUser,
          visits: visits,
          cards: cards,
          settings: settings,
          onOpenCheckIn: () => setState(() => _selectedId = 'checkin'),
          onOpenCards: () => setState(() => _selectedId = 'cards'),
        ),
    };
  }
}
