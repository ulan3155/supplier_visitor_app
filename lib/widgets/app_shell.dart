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
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isDesktop = screenWidth >= 1024;
    final isTablet = screenWidth >= 640 && screenWidth < 1024;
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

                if (isTablet) {
                  return Scaffold(
                    body: SafeArea(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildTabletRail(
                            context,
                            items: items,
                            selectedId: currentId,
                            activeCount: activeCount,
                          ),
                          Expanded(child: content),
                        ],
                      ),
                    ),
                  );
                }

                // Mobile Android / narrow viewport shell
                const primaryIds = {
                  'dashboard',
                  'checkin',
                  'checkout',
                  'history',
                };
                final primaryItems =
                    items.where((e) => primaryIds.contains(e.id)).toList();
                final moreItems =
                    items.where((e) => !primaryIds.contains(e.id)).toList();
                final primaryIdx =
                    primaryItems.indexWhere((e) => e.id == currentId);
                final isMoreSelected = primaryIdx < 0;

                return Scaffold(
                  appBar: AppBar(
                    titleSpacing: 16,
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
                        const Expanded(
                          child: Text(
                            AppConfig.appName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        if (activeCount > 0)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: context.palette.accentTint,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              '$activeCount aktif',
                              style: AppTheme.mono(
                                color: context.palette.accentInk,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    actions: [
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
                        onPressed: () =>
                            _showMobileMenuSheet(context, moreItems, currentId),
                        icon: const Icon(LucideIcons.menu, size: 18),
                        tooltip: 'Menu lainnya',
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
                      selectedIndex: isMoreSelected
                          ? primaryItems.length
                          : primaryIdx,
                      labelBehavior:
                          NavigationDestinationLabelBehavior.alwaysShow,
                      onDestinationSelected: (idx) {
                        if (idx >= primaryItems.length) {
                          _showMobileMenuSheet(context, moreItems, currentId);
                          return;
                        }
                        setState(() => _selectedId = primaryItems[idx].id);
                      },
                      destinations: [
                        ...primaryItems.map((e) {
                          final showBadge =
                              (e.id == 'dashboard' || e.id == 'checkout') &&
                                  activeCount > 0;
                          return NavigationDestination(
                            icon: Badge(
                              isLabelVisible: showBadge,
                              backgroundColor: context.palette.accent,
                              textColor: context.palette.accentOn,
                              label: Text('$activeCount'),
                              child: Icon(e.icon, size: 18),
                            ),
                            label: e.label,
                          );
                        }),
                        const NavigationDestination(
                          icon: Icon(LucideIcons.layoutGrid, size: 18),
                          label: 'Lainnya',
                        ),
                      ],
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

  void _showMobileMenuSheet(
    BuildContext context,
    List<_NavItem> moreItems,
    String currentId,
  ) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: p.surfaceSubtle,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  children: [
                    Icon(LucideIcons.userCheck, size: 18, color: p.accentInk),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.currentUser.name,
                            style: textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '${widget.currentUser.email} · ${widget.currentUser.role.label}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelSmall,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              ...moreItems.map((item) {
                final selected = item.id == currentId;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    onTap: () {
                      Navigator.of(ctx).pop();
                      setState(() => _selectedId = item.id);
                    },
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                      side: BorderSide(
                        color: selected
                            ? p.accent.withValues(alpha: 0.4)
                            : p.border,
                      ),
                    ),
                    tileColor: selected ? p.accentTint : p.surface,
                    leading: Icon(
                      item.icon,
                      size: 18,
                      color: selected ? p.accentInk : p.textSecondary,
                    ),
                    title: Text(
                      item.label,
                      style: textTheme.bodyMedium?.copyWith(
                        color: selected ? p.accentInk : p.textPrimary,
                        fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    trailing: Icon(
                      LucideIcons.chevronRight,
                      size: 16,
                      color: selected ? p.accentInk : p.textMuted,
                    ),
                  ),
                );
              }),
              const Divider(height: 20),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  widget.services.authRepository.signOut();
                },
                icon: Icon(LucideIcons.logOut, size: 16, color: p.danger),
                label: Text(
                  'Keluar Akun',
                  style: textTheme.labelLarge?.copyWith(color: p.danger),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTabletRail(
    BuildContext context, {
    required List<_NavItem> items,
    required String selectedId,
    required int activeCount,
  }) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;

    return Container(
      width: 84,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(right: BorderSide(color: p.border)),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Tooltip(
              message: '${AppConfig.appName} — Pos Keamanan',
              child: Container(
                width: 34,
                height: 34,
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
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
              children: items.map((item) {
                final selected = item.id == selectedId;
                final showBadge =
                    (item.id == 'dashboard' || item.id == 'checkout') &&
                        activeCount > 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Tooltip(
                    message: item.label,
                    child: InkWell(
                      onTap: () => setState(() => _selectedId = item.id),
                      borderRadius: BorderRadius.circular(10),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 4,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: selected ? p.accentTint : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: selected
                                ? p.accent.withValues(alpha: 0.4)
                                : Colors.transparent,
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Badge(
                              isLabelVisible: showBadge,
                              backgroundColor: p.accent,
                              textColor: p.accentOn,
                              label: Text('$activeCount'),
                              child: Icon(
                                item.icon,
                                size: 18,
                                color: selected ? p.accentInk : p.textMuted,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              item.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textAlign: TextAlign.center,
                              style: textTheme.labelSmall?.copyWith(
                                fontSize: 10,
                                color: selected ? p.accentInk : p.textSecondary,
                                fontWeight: selected
                                    ? FontWeight.w600
                                    : FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Column(
              children: [
                IconButton(
                  onPressed: widget.services.themeController.toggle,
                  icon: Icon(
                    context.isDarkShift ? LucideIcons.sun : LucideIcons.moon,
                    size: 18,
                    color: p.textSecondary,
                  ),
                  tooltip: context.isDarkShift
                      ? 'Ubah ke Light Industrial'
                      : 'Ubah ke Dark Shift',
                ),
                const SizedBox(height: 4),
                IconButton(
                  onPressed: widget.services.authRepository.signOut,
                  icon: Icon(
                    LucideIcons.logOut,
                    size: 18,
                    color: p.danger,
                  ),
                  tooltip: 'Keluar (${widget.currentUser.name})',
                ),
              ],
            ),
          ),
        ],
      ),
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
                      Text(
                        AppConfig.appName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.titleMedium,
                      ),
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
          settings: settings,
          onSaved: () => setState(() => _selectedId = 'dashboard'),
        ),
      'checkout' => CheckOutScreen(
          services: widget.services,
          currentUser: widget.currentUser,
          visits: visits,
          settings: settings,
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
