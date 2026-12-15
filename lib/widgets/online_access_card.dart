import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import 'fox_worker_animation.dart';
import '../l10n/app_locale.dart';

/// Riquadro mostrato nella sezione Online quando non si può ancora
/// giocare online: distingue "devi accedere" da "servizio non
/// disponibile", con pulsante Accedi diretto nel primo caso.
class OnlineAccessCard extends StatelessWidget {
  const OnlineAccessCard({
    super.key,
    required this.onChanged,
    this.onPlayLocal,
  });

  /// Chiamata al ritorno dalla schermata di accesso, per aggiornare
  /// la schermata di gioco.
  final VoidCallback onChanged;

  /// Se presente, mostra anche il pulsante per giocare in locale.
  final VoidCallback? onPlayLocal;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final auth = AuthService.instance;
    final signedOut = auth.onlineState == OnlineState.signedOut;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!signedOut) ...[
          FoxWorkerAnimation(
            error: true,
            size: 150,
            message: tr(
                'Servizio online inceppato: la volpe sta controllando i fili.'),
          ),
          const SizedBox(height: 12),
        ],
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Theme.of(context)
                .colorScheme
                .surfaceContainerHighest
                .withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            signedOut
                ? tr('Accedi con il tuo account per giocare online. '
                    'È lo stesso account del sito.')
                : tr('Servizio online momentaneamente non disponibile. '
                    'Puoi giocare in locale e riprovare tra poco.'),
          ),
        ),
        const SizedBox(height: 12),
        if (signedOut)
          FilledButton.icon(
            onPressed: () async {
              await Navigator.pushNamed(context, '/accedi');
              onChanged();
            },
            icon: const Icon(Icons.login),
            label: Text(tr('Accedi')),
          ),
        if (onPlayLocal != null) ...[
          if (signedOut) const SizedBox(height: 8),
          OutlinedButton(
            onPressed: onPlayLocal,
            child: Text(tr('Gioca in locale')),
          ),
        ],
      ],
    );
  }
}
