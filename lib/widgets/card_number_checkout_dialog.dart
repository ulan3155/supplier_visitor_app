import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../core/theme/app_theme.dart';
import '../core/utils/qr_payload.dart';
import '../models/visit.dart';

/// Quick Check-Out lookup dialog using Visitor Card Number (dropdown of active
/// borrowed cards + manual card number input) — replaces QR scanner.
class CardNumberCheckoutDialog extends StatefulWidget {
  const CardNumberCheckoutDialog({
    super.key,
    required this.activeVisits,
    required this.title,
    required this.subtitle,
  });

  final List<Visit> activeVisits;
  final String title;
  final String subtitle;

  static Future<String?> show(
    BuildContext context, {
    required List<Visit> activeVisits,
    String title = 'Check-Out Berdasarkan Nomor Kartu',
    String subtitle =
        'Pilih nomor kartu VISITOR yang sedang dipinjam atau ketik nomornya secara manual.',
  }) {
    return showDialog<String>(
      context: context,
      builder: (_) => CardNumberCheckoutDialog(
        activeVisits: activeVisits,
        title: title,
        subtitle: subtitle,
      ),
    );
  }

  @override
  State<CardNumberCheckoutDialog> createState() =>
      _CardNumberCheckoutDialogState();
}

class _CardNumberCheckoutDialogState extends State<CardNumberCheckoutDialog> {
  final TextEditingController _manualCtrl = TextEditingController();
  String? _selectedCardNumber;
  String? _error;

  @override
  void dispose() {
    _manualCtrl.dispose();
    super.dispose();
  }

  List<({String cardNumber, String label})> get _activeCardOptions {
    final list = <({String cardNumber, String label})>[];
    for (final v in widget.activeVisits) {
      for (final cardNum in v.allCardNumbers) {
        list.add((
          cardNumber: cardNum,
          label: '$cardNum — ${v.displayPrimaryTitle}',
        ));
      }
    }
    list.sort((a, b) => a.cardNumber.compareTo(b.cardNumber));
    return list;
  }

  void _submit() {
    final raw = (_manualCtrl.text.trim().isNotEmpty
            ? _manualCtrl.text
            : _selectedCardNumber ?? '')
        .trim();
    if (raw.isEmpty) {
      setState(() => _error = 'Pilih atau masukkan nomor kartu VISITOR');
      return;
    }
    final normalized = QrPayload.parseCardNumber(raw) ?? raw.toUpperCase();
    Navigator.of(context).pop(normalized);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final textTheme = Theme.of(context).textTheme;
    final options = _activeCardOptions;

    final compact = MediaQuery.sizeOf(context).width < 480;

    return Dialog(
      insetPadding: EdgeInsets.all(compact ? 12 : 20),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: EdgeInsets.all(compact ? 16 : 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(LucideIcons.creditCard, size: 18, color: p.accentInk),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(widget.title, style: textTheme.titleLarge),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(LucideIcons.x, size: 18),
                    tooltip: 'Tutup',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(widget.subtitle, style: textTheme.bodySmall),
              const SizedBox(height: 16),
              if (options.isNotEmpty) ...[
                DropdownButtonFormField<String>(
                  initialValue: _selectedCardNumber,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Pilih nomor kartu aktif',
                    prefixIcon: Icon(LucideIcons.hash, size: 16),
                  ),
                  hint: const Text('Pilih kartu yang dikembalikan'),
                  items: options
                      .map(
                        (opt) => DropdownMenuItem<String>(
                          value: opt.cardNumber,
                          child: Text(
                            opt.label,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: (val) => setState(() {
                    _selectedCardNumber = val;
                    _manualCtrl.clear();
                    _error = null;
                  }),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    const Expanded(child: Divider()),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text('atau ketik manual', style: textTheme.labelSmall),
                    ),
                    const Expanded(child: Divider()),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              TextField(
                controller: _manualCtrl,
                textCapitalization: TextCapitalization.characters,
                style: AppTheme.mono(color: p.textPrimary, fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Nomor kartu VISITOR',
                  hintText: 'Contoh: VIS-01',
                  prefixIcon: const Icon(LucideIcons.hash, size: 16),
                  errorText: _error,
                ),
                onChanged: (_) => setState(() {
                  _selectedCardNumber = null;
                  _error = null;
                }),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  alignment: WrapAlignment.end,
                  children: [
                    OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Batal'),
                    ),
                    FilledButton.icon(
                      onPressed: _submit,
                      icon: const Icon(LucideIcons.logOut, size: 15),
                      label: const Text('Lanjut Check-Out'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
