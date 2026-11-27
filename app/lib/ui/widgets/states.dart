import 'package:flutter/material.dart';

import '../app_theme.dart';
import '../tokens.dart';

/// Stato vuoto o di errore: icona in un cerchio, titolo, testo e un'azione.
class MessageState extends StatelessWidget {
  const MessageState({
    super.key,
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.tone = AppColors.gold,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;
  final Color tone;
  final bool compact;

  factory MessageState.error({required String message, required VoidCallback onRetry, bool compact = false}) => MessageState(
        icon: Icons.wifi_tethering_error_rounded,
        title: 'Qualcosa non ha funzionato',
        message: message,
        actionLabel: 'Riprova',
        onAction: onRetry,
        tone: AppColors.ampRed,
        compact: compact,
      );

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: Space.xl, vertical: compact ? Space.l : Space.xxxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: tone.withValues(alpha: 0.12),
                border: Border.all(color: tone.withValues(alpha: 0.35)),
              ),
              child: Icon(icon, color: tone, size: 28),
            ),
            const SizedBox(height: Space.m),
            Text(title, textAlign: TextAlign.center, style: AppText.title(context)),
            const SizedBox(height: Space.xs),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Text(message, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            ),
            if (actionLabel != null) ...[
              const SizedBox(height: Space.l),
              OutlinedButton(onPressed: onAction, child: Text(actionLabel!)),
            ],
          ],
        ),
      ),
    );
  }
}
