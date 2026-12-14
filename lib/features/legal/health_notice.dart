import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'legal_document_screen.dart';

/// İlk egzersizden önce bir kez gösterilen kısa sağlık uyarısı. "Anladım"a
/// basılırsa `true`; kapatılırsa `false`.
Future<bool> showHealthNotice(BuildContext context) async {
  final accepted = await showModalBottomSheet<bool>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: AppColors.surface,
    builder: (_) => const HealthNoticeSheet(),
  );
  return accepted ?? false;
}

class HealthNoticeSheet extends StatelessWidget {
  const HealthNoticeSheet({super.key});

  static const _points = [
    (
      Icons.info_outline_rounded,
      'Egzersizler genel bilgilendirme amaçlıdır, tıbbi tavsiye değildir.',
    ),
    (
      Icons.back_hand_outlined,
      'Hareketleri yavaş yap, kendini zorlama. Ağrı, uyuşma ya da baş '
          'dönmesi hissedersen hemen dur.',
    ),
    (
      Icons.medical_services_outlined,
      'Boyun, sırt ya da eklem rahatsızlığın, yakın zamanda geçirdiğin bir '
          'ameliyat varsa ya da hamileysen önce doktoruna danış.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Başlamadan önce',
                  style: textTheme.headlineSmall?.copyWith(
                    color: AppColors.primary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 14),
                for (final (icon, text) in _points)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(icon, size: 22, color: AppColors.secondary),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            text,
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.onSurface,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => Navigator.of(
                      context,
                    ).push(LegalDocumentScreen.route(LegalDocument.health)),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.secondary,
                    ),
                    child: const Text('Sağlık Uyarısı’nın tamamını oku'),
                  ),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    minimumSize: const Size.fromHeight(52),
                  ),
                  child: const Text('Anladım, başlayalım'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
