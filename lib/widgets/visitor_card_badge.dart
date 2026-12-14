import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

enum BadgeTone { active, completed, overstay, neutral }

/// Signature visual element of PosGate:
/// Monospace VISITOR card tag paired with a live operational status dot.
class VisitorCardBadge extends StatelessWidget {
  const VisitorCardBadge({
    super.key,
    required this.cardNumber,
    required this.tone,
    this.large = false,
  });

  final String cardNumber;
  final BadgeTone tone;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (dotColor, bgColor, textColor) = switch (tone) {
      BadgeTone.active => (p.accent, p.accentTint, p.accentInk),
      BadgeTone.completed => (p.success, p.successTint, p.success),
      BadgeTone.overstay => (p.danger, p.dangerTint, p.danger),
      BadgeTone.neutral => (p.textMuted, p.surfaceSubtle, p.textSecondary),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: large ? 12 : 8,
        vertical: large ? 6 : 4,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(
          color: dotColor.withValues(alpha: 0.28),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: large ? 8 : 6,
            height: large ? 8 : 6,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: large ? 8 : 6),
          Flexible(
            child: Text(
              cardNumber,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.mono(
                color: textColor,
                fontSize: large ? 15 : 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StatusLabel extends StatelessWidget {
  const StatusLabel({
    super.key,
    required this.label,
    required this.tone,
  });

  final String label;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (dotColor, textColor) = switch (tone) {
      BadgeTone.active => (p.accent, p.accentInk),
      BadgeTone.completed => (p.success, p.success),
      BadgeTone.overstay => (p.danger, p.danger),
      BadgeTone.neutral => (p.textMuted, p.textSecondary),
    };

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: dotColor,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: textColor,
                fontWeight: FontWeight.w500,
              ),
        ),
      ],
    );
  }
}
