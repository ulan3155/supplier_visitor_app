import 'package:flutter/material.dart';

/// Shared page wrapper so every menu screen uses identical outer padding,
/// max content width (1400), header alignment, and vertical spacing.
class PosPageLayout extends StatelessWidget {
  const PosPageLayout({
    super.key,
    required this.title,
    required this.subtitle,
    required this.children,
    this.actions = const <Widget>[],
    this.scrollController,
    this.onRefresh,
  });

  final String title;
  final String subtitle;
  final List<Widget> actions;
  final List<Widget> children;
  final ScrollController? scrollController;
  final Future<void> Function()? onRefresh;

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalPadding = screenWidth < 600
        ? 16.0
        : (screenWidth < 1200 ? 20.0 : 28.0);
    final verticalPadding = screenWidth < 600 ? 16.0 : 24.0;
    final scrollView = SizedBox.expand(
      child: SingleChildScrollView(
        controller: scrollController,
        physics: onRefresh != null
            ? const AlwaysScrollableScrollPhysics()
            : null,
        padding: EdgeInsets.symmetric(
          horizontal: horizontalPadding,
          vertical: verticalPadding,
        ),
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1400),
            child: SizedBox(
              width: double.infinity,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PosPageHeader(
                    title: title,
                    subtitle: subtitle,
                    actions: actions,
                  ),
                  SizedBox(height: screenWidth < 600 ? 16 : 20),
                  ...children,
                ],
              ),
            ),
          ),
        ),
      ),
    );

    if (onRefresh != null) {
      return RefreshIndicator(
        onRefresh: onRefresh!,
        child: scrollView,
      );
    }
    return scrollView;
  }
}

/// Consistent page header with title + subtitle pinned left and action buttons
/// pinned right on desktop, stacking cleanly on narrow mobile viewports.
class PosPageHeader extends StatelessWidget {
  const PosPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const <Widget>[],
  });

  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: textTheme.headlineMedium),
        const SizedBox(height: 4),
        Text(subtitle, style: textTheme.bodySmall),
      ],
    );

    if (actions.isEmpty) {
      return heading;
    }

    final actionWrap = Wrap(
      spacing: 8,
      runSpacing: 8,
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: actions,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 720) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.start,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: actions,
              ),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: heading),
            const SizedBox(width: 16),
            actionWrap,
          ],
        );
      },
    );
  }
}
