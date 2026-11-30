import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:milkful_app/core/router/app_router.dart';
import 'package:milkful_app/features/auth/bloc/auth_bloc.dart';
import 'package:milkful_app/features/legal/data/legal_content.dart';
import 'package:milkful_app/features/legal/models/legal_document.dart';
import 'package:milkful_app/features/legal/presentation/legal_document_screen.dart';

import '../../fakes/fake_auth_repository.dart';
import '../../fakes/fake_profile_repository.dart';
import '../../fakes/fake_secure_token_storage.dart';

void main() {
  /// The real app router, signed out — the legal links live on the Welcome
  /// screen, so they must work before anyone has a session.
  Future<GoRouter> pumpSignedOut(WidgetTester tester) async {
    final authBloc = AuthBloc(
      authRepository: FakeAuthRepository(),
      tokenStorage: FakeSecureTokenStorage(),
      profileRepository: FakeProfileRepository(),
    );
    addTearDown(authBloc.close);
    final router = buildAppRouter(authBloc);
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    return router;
  }

  Future<void> tapFooterLink(WidgetTester tester, String text) async {
    final footer = find.byKey(const Key('legal-consent-footer'));
    await tester.ensureVisible(footer);
    await tester.pumpAndSettle();
    await tester.tapOnText(find.textRange.ofSubstring(text));
    await tester.pumpAndSettle();
  }

  testWidgets('Welcome footer "Terms & Conditions" opens the Terms; Cancel returns to Welcome', (
    tester,
  ) async {
    final router = await pumpSignedOut(tester);

    await tapFooterLink(tester, 'Terms & Conditions');

    expect(router.state.matchedLocation, '/legal/terms');
    expect(find.byKey(const Key('legal-document-terms')), findsOneWidget);
    expect(find.text('Terms and Conditions'), findsOneWidget);
    expect(find.text('1. About Freshoza'), findsOneWidget);

    await tester.tap(find.byKey(const Key('legal-document-cancel')));
    await tester.pumpAndSettle();

    expect(router.state.matchedLocation, '/');
    expect(find.byKey(const Key('legal-consent-footer')), findsOneWidget);
  });

  testWidgets('Welcome footer "Privacy Policy" opens the Privacy Policy', (tester) async {
    final router = await pumpSignedOut(tester);

    await tapFooterLink(tester, 'Privacy Policy');

    expect(router.state.matchedLocation, '/legal/privacy');
    expect(find.byKey(const Key('legal-document-privacy')), findsOneWidget);
    expect(find.text('1. About this policy'), findsOneWidget);
  });

  testWidgets('an unknown legal document slug redirects to Welcome', (tester) async {
    final router = await pumpSignedOut(tester);

    router.go('/legal/cookies');
    await tester.pumpAndSettle();

    expect(router.state.matchedLocation, '/');
  });

  testWidgets('the Terms render every section at phone size without overflow', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: LegalDocumentScreen(type: LegalDocumentType.terms)),
    );
    final lastHeading = find.text(termsAndConditions.sections.last.heading);
    await tester.scrollUntilVisible(lastHeading, 600);

    expect(lastHeading, findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('both documents have content, sequential section numbers and unique clause numbers', () {
    for (final document in [termsAndConditions, privacyPolicy]) {
      expect(document.sections, isNotEmpty);
      final clauseNumbers = <String>{};
      for (final (index, section) in document.sections.indexed) {
        expect(section.heading, startsWith('${index + 1}. '), reason: document.title);
        expect(section.paragraphs.isNotEmpty || section.clauses.isNotEmpty, isTrue);
        for (final clause in section.clauses) {
          expect(clause.number, startsWith('${index + 1}.'), reason: clause.number);
          expect(clauseNumbers.add(clause.number), isTrue, reason: 'duplicate ${clause.number}');
        }
      }
    }
  });

  test('richSpans bolds **marked** runs and leaves unbalanced markers literal', () {
    final spans = richSpans('A "**Customer**" means you.');
    expect(spans.map((s) => s.text), ['A "', 'Customer', '" means you.']);
    expect(spans[1].style?.fontWeight, FontWeight.w700);
    expect(spans[0].style, isNull);

    expect(richSpans('odd ** marker').single.text, 'odd ** marker');
  });
}
