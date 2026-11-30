import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../data/legal_content.dart';
import '../models/legal_document.dart';

/// Full-screen, modal-style reader for the Terms and Conditions and the
/// Privacy Policy, opened from the Welcome screen's footer links and from
/// Profile. Content is bundled with the app ([legalDocumentFor]) so it
/// opens instantly and works offline — including before sign-in.
class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({required this.type, super.key});

  final LegalDocumentType type;

  static const _pageBackground = Color(0xFFEFF3F1);
  static const _headingColor = Color(0xFF34406B);

  void _close(BuildContext context) {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final document = legalDocumentFor(type);
    final theme = Theme.of(context);
    final bodyStyle = theme.textTheme.bodyMedium?.copyWith(
      color: const Color(0xFF6B7280),
      height: 1.55,
    );

    return Scaffold(
      key: Key('legal-document-${type.slug}'),
      backgroundColor: _pageBackground,
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        automaticallyImplyLeading: false,
        leadingWidth: 96,
        leading: TextButton(
          key: const Key('legal-document-cancel'),
          onPressed: () => _close(context),
          style: TextButton.styleFrom(foregroundColor: theme.colorScheme.onSurface),
          child: const Text('Cancel', style: TextStyle(fontSize: 16)),
        ),
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 16, 12, 24),
          children: [
            Container(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    document.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1F2A2E),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Last updated: ${document.lastUpdated}',
                    style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFF9CA3AF)),
                  ),
                  for (final section in document.sections)
                    _SectionView(section: section, bodyStyle: bodyStyle),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionView extends StatelessWidget {
  const _SectionView({required this.section, required this.bodyStyle});

  final LegalSection section;
  final TextStyle? bodyStyle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            section.heading,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: LegalDocumentScreen._headingColor,
                ),
          ),
          for (final paragraph in section.paragraphs)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text.rich(TextSpan(children: richSpans(paragraph)), style: bodyStyle),
            ),
          for (final clause in section.clauses)
            _ClauseView(clause: clause, bodyStyle: bodyStyle),
        ],
      ),
    );
  }
}

class _ClauseView extends StatelessWidget {
  const _ClauseView({required this.clause, required this.bodyStyle});

  final LegalClause clause;
  final TextStyle? bodyStyle;

  static const _romans = ['i', 'ii', 'iii', 'iv', 'v', 'vi', 'vii', 'viii', 'ix', 'x'];

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 44,
            child: Text(clause.number, style: bodyStyle?.copyWith(fontWeight: FontWeight.w500)),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(TextSpan(children: richSpans(clause.text)), style: bodyStyle),
                for (var i = 0; i < clause.bullets.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(top: 8, left: 4),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SizedBox(
                          width: 30,
                          child: Text(
                            '${i < _romans.length ? _romans[i] : '${i + 1}'}.',
                            style: bodyStyle,
                          ),
                        ),
                        Expanded(
                          child: Text.rich(
                            TextSpan(children: richSpans(clause.bullets[i])),
                            style: bodyStyle,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Splits `**bold**` markup into spans. Unbalanced markers are rendered
/// literally rather than swallowing the rest of the text.
@visibleForTesting
List<TextSpan> richSpans(String text) {
  final parts = text.split('**');
  if (parts.length.isEven) return [TextSpan(text: text)];
  return [
    for (var i = 0; i < parts.length; i++)
      if (parts[i].isNotEmpty)
        TextSpan(
          text: parts[i],
          style: i.isOdd
              ? const TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF4B5563))
              : null,
        ),
  ];
}
