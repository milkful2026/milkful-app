import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../models/legal_document.dart';

/// "By continuing, you agree to our Terms & Conditions and Privacy Policy."
/// with both names as tappable links that open the in-app documents.
class LegalConsentFooter extends StatefulWidget {
  const LegalConsentFooter({super.key});

  @override
  State<LegalConsentFooter> createState() => _LegalConsentFooterState();
}

class _LegalConsentFooterState extends State<LegalConsentFooter> {
  late final TapGestureRecognizer _termsTap;
  late final TapGestureRecognizer _privacyTap;

  @override
  void initState() {
    super.initState();
    _termsTap = TapGestureRecognizer()..onTap = () => _open(LegalDocumentType.terms);
    _privacyTap = TapGestureRecognizer()..onTap = () => _open(LegalDocumentType.privacy);
  }

  @override
  void dispose() {
    _termsTap.dispose();
    _privacyTap.dispose();
    super.dispose();
  }

  void _open(LegalDocumentType type) => context.push('/legal/${type.slug}');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final linkStyle = TextStyle(
      color: theme.colorScheme.primary,
      fontWeight: FontWeight.w600,
      decoration: TextDecoration.underline,
      decorationColor: theme.colorScheme.primary,
    );
    return Text.rich(
      key: const Key('legal-consent-footer'),
      TextSpan(
        children: [
          const TextSpan(text: 'By continuing, you agree to our '),
          TextSpan(text: 'Terms & Conditions', style: linkStyle, recognizer: _termsTap),
          const TextSpan(text: ' and '),
          TextSpan(text: 'Privacy Policy', style: linkStyle, recognizer: _privacyTap),
          const TextSpan(text: '.'),
        ],
      ),
      textAlign: TextAlign.center,
      style: theme.textTheme.bodySmall,
    );
  }
}
