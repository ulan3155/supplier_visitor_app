import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/date_formatters.dart';
import '../models/visit.dart';
import 'visitor_card_badge.dart';

/// Moment 1: Physical-pass-inspired card for an active visitor.
class ActiveVisitCard extends StatelessWidget {
  const ActiveVisitCard({
    super.key,
    required this.visit,
    required this.overstayHours,
    required this.onCheckOut,
    this.onTapDetail,
  });

  final Visit visit;
  final int overstayHours;
  final VoidCallback onCheckOut;
  final VoidCallback? onTapDetail;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final isOverstay = visit.isOverstay(overstayHours);
    final isDarurat = visit.visitCategory == VisitCategory.darurat;
    final elapsed = DateFormatters.duration(visit.elapsedDuration());
    final badgeTone = (isOverstay || isDarurat)
        ? BadgeTone.overstay
        : (visit.hasVisitorCard ? BadgeTone.active : BadgeTone.neutral);

    final compact = MediaQuery.sizeOf(context).width < 420;
    return InkWell(
      onTap: onTapDetail,
      borderRadius: BorderRadius.circular(AppTheme.radiusCard),
      child: Container(
        padding: EdgeInsets.all(compact ? 16 : 20),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(AppTheme.radiusCard),
          border: Border.all(
            color: (isOverstay || isDarurat)
                ? p.danger.withValues(alpha: 0.45)
                : p.border,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: VisitorCardBadge(
                    cardNumber: visit.displayCardTag,
                    tone: badgeTone,
                    large: !compact,
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      elapsed,
                      style: AppTheme.mono(
                        color: isOverstay ? p.danger : p.textPrimary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      isOverstay
                          ? 'Overstay (> ${overstayHours}j)'
                          : 'Masuk ${DateFormatters.time(visit.checkInAt)}',
                      style: textTheme.labelSmall?.copyWith(
                        color: isOverstay ? p.danger : p.textMuted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              visit.displayPrimaryTitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              visit.displaySecondarySubtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: p.surfaceSubtle,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(LucideIcons.clipboardList, size: 15, color: p.textSecondary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          visit.hostTarget.isEmpty
                              ? visit.visitPurpose
                              : '${visit.visitPurpose} · ${visit.hostTarget}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (visit.vehiclePlate.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Icon(LucideIcons.car, size: 15, color: p.textMuted),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            visit.vehiclePlate,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTheme.mono(
                              color: p.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Icon(
                  visit.idVerifiedVisually ? LucideIcons.idCard : LucideIcons.shield,
                  size: 15,
                  color: p.textMuted,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    visit.idVerifiedVisually
                        ? 'Visual ${visit.guaranteedIdLabel} · ${visit.checkInOfficerName}'
                        : '${visit.visitCategory.label} · ${visit.checkInOfficerName}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelSmall,
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: onCheckOut,
                  icon: const Icon(LucideIcons.logOut, size: 16),
                  label: const Text('Check-Out'),
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
