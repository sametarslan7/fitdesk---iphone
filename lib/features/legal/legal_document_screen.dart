import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/layout/responsive.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/app_card.dart';
import '../../core/widgets/app_header.dart';

/// Uygulamadaki yasal metinler. Aynı dosyalardan web sayfaları da üretilir
/// (legal_site/build.js → https://deskfit-2f20d.web.app).
enum LegalDocument {
  privacy('Gizlilik ve KVKK', 'assets/legal/gizlilik-politikasi.md'),
  terms('Kullanım Koşulları', 'assets/legal/kullanim-kosullari.md'),
  health('Sağlık Uyarısı', 'assets/legal/saglik-uyarisi.md');

  const LegalDocument(this.shortTitle, this.asset);

  /// Üst çubukta görünen kısa ad.
  final String shortTitle;
  final String asset;
}

/// Yasal bir metni internet gerektirmeden, uygulamanın içinden gösterir.
class LegalDocumentScreen extends StatefulWidget {
  const LegalDocumentScreen({super.key, required this.document});

  final LegalDocument document;

  static Route<void> route(LegalDocument document) => MaterialPageRoute(
    builder: (_) => LegalDocumentScreen(document: document),
  );

  @override
  State<LegalDocumentScreen> createState() => _LegalDocumentScreenState();
}

class _LegalDocumentScreenState extends State<LegalDocumentScreen> {
  // Her çizimde yeniden okunmasın.
  late final Future<String> _text = rootBundle.loadString(
    widget.document.asset,
  );

  @override
  Widget build(BuildContext context) {
    final document = widget.document;
    final padding = MediaQuery.paddingOf(context);

    return Material(
      color: AppColors.surface,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final inset = Responsive.horizontalInset(constraints.maxWidth);

          return Stack(
            children: [
              FutureBuilder<String>(
                future: _text,
                builder: (context, snapshot) {
                  final text = snapshot.data;
                  return ListView(
                    padding: EdgeInsets.fromLTRB(
                      inset,
                      padding.top + AppHeader.height + 12,
                      inset,
                      padding.bottom + 24,
                    ),
                    children: [
                      if (text == null)
                        const Padding(
                          padding: EdgeInsets.all(32),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else
                        AppCard(
                          padding: const EdgeInsets.fromLTRB(18, 6, 18, 18),
                          child: SelectionArea(child: LegalMarkdown(text)),
                        ),
                    ],
                  );
                },
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AppHeader(
                  title: document.shortTitle,
                  subtitle: 'Yasal & Destek',
                  onBack: () => Navigator.of(context).maybePop(),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Yasal metinlerde kullanılan küçük Markdown alt kümesini çizer:
/// `#`, `##`, paragraf, `- ` ve `1. ` listeleri, `**kalın**`.
/// legal_site/build.js ile aynı kurallar.
class LegalMarkdown extends StatelessWidget {
  const LegalMarkdown(this.source, {super.key});

  final String source;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final body = textTheme.bodyMedium?.copyWith(
      color: AppColors.onSurface,
      height: 1.5,
    );
    final blocks = <Widget>[];
    final paragraph = <String>[];

    void flush() {
      if (paragraph.isEmpty) return;
      blocks.add(
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Text.rich(_inline(paragraph.join('\n')), style: body),
        ),
      );
      paragraph.clear();
    }

    for (final raw in source.split(RegExp(r'\r?\n'))) {
      final line = raw.trimRight();
      final heading = RegExp(r'^(#{1,2}) (.+)').firstMatch(line);
      final item = RegExp(r'^(-|\d+\.) (.+)').firstMatch(line);
      if (line.trim().isEmpty) {
        flush();
      } else if (heading != null) {
        flush();
        final top = heading.group(1) == '#';
        blocks.add(
          Padding(
            padding: EdgeInsets.only(top: top ? 12 : 22),
            child: Semantics(
              header: true,
              child: Text(
                heading.group(2)!,
                style: (top ? textTheme.titleLarge : textTheme.titleMedium)
                    ?.copyWith(
                      color: AppColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ),
        );
      } else if (item != null) {
        flush();
        final marker = item.group(1) == '-' ? '•' : item.group(1)!;
        blocks.add(
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 22,
                  child: Text(
                    marker,
                    style: body?.copyWith(color: AppColors.secondary),
                  ),
                ),
                Expanded(
                  child: Text.rich(_inline(item.group(2)!), style: body),
                ),
              ],
            ),
          ),
        );
      } else {
        paragraph.add(line);
      }
    }
    flush();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: blocks,
    );
  }

  /// `**kalın**` parçalarını kalın yazar; `[metin](bağlantı)` yalnızca metin
  /// olarak gösterilir.
  static TextSpan _inline(String text) {
    final plain = text.replaceAllMapped(
      RegExp(r'\[(.+?)\]\((.+?)\)'),
      (m) => m.group(1)!,
    );
    final parts = plain.split('**');
    return TextSpan(
      children: [
        for (var i = 0; i < parts.length; i++)
          TextSpan(
            text: parts[i],
            style: i.isOdd
                ? const TextStyle(fontWeight: FontWeight.w700)
                : null,
          ),
      ],
    );
  }
}
