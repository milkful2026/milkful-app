import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:milkful_app/features/auth/bloc/auth_bloc.dart';
import 'package:milkful_app/features/menu/presentation/menu_screen.dart';

import '../../fakes/fake_auth_repository.dart';
import '../../fakes/fake_profile_repository.dart';
import '../../fakes/fake_secure_token_storage.dart';

void main() {
  late GoRouter router;
  late FakeAuthRepository authRepository;
  late FakeSecureTokenStorage tokenStorage;

  Future<void> pumpMenu(WidgetTester tester) async {
    authRepository = FakeAuthRepository();
    tokenStorage = FakeSecureTokenStorage()
      ..accessToken = 'stored-access'
      ..refreshToken = 'stored-refresh';
    final authBloc = AuthBloc(
      authRepository: authRepository,
      tokenStorage: tokenStorage,
      profileRepository: FakeProfileRepository(),
    );
    addTearDown(authBloc.close);
    Widget page(String name) => Scaffold(body: Text(name));
    router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (context, state) => page('HOME')),
        GoRoute(path: '/menu', builder: (context, state) => const MenuScreen()),
        GoRoute(path: '/catalog', builder: (context, state) => page('CATALOG')),
        GoRoute(path: '/subscriptions', builder: (context, state) => page('SCHEDULE')),
        GoRoute(path: '/orders', builder: (context, state) => page('ORDERS')),
        GoRoute(path: '/wallet', builder: (context, state) => page('WALLET')),
        GoRoute(path: '/wallet/transactions', builder: (context, state) => page('TRANSACTIONS')),
        GoRoute(path: '/account', builder: (context, state) => page('ACCOUNT')),
        GoRoute(
          path: '/legal/:document',
          builder: (context, state) => page('LEGAL ${state.pathParameters['document']}'),
        ),
      ],
    );
    await tester.pumpWidget(
      BlocProvider<AuthBloc>.value(
        value: authBloc,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    router.push('/menu');
    await tester.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester tester, String key) async {
    final finder = find.byKey(Key(key));
    // Lazily-built list: scroll the row into existence first.
    await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('shows the three shortcut sections and the account rows', (tester) async {
    await pumpMenu(tester);

    expect(find.text('Menu'), findsOneWidget);
    for (final title in ['Products and Subscriptions', 'Orders and Billing', 'Rewards']) {
      expect(find.text(title), findsOneWidget);
    }
    for (final label in [
      'Products',
      'My Subscriptions',
      'Set Vacation',
      'My Orders',
      'Transactions',
      'Monthly Bill',
      'Refer',
      'Offer Zone',
      'Account & Preferences',
      'Legal',
      'Log out',
    ]) {
      await tester.scrollUntilVisible(find.text(label), 200, scrollable: find.byType(Scrollable).first);
      expect(find.text(label), findsOneWidget, reason: label);
    }
  });

  for (final (key, destination) in [
    ('menu-products', 'CATALOG'),
    ('menu-subscriptions', 'SCHEDULE'),
    ('menu-vacation', 'SCHEDULE'),
    ('menu-orders', 'ORDERS'),
    ('menu-transactions', 'TRANSACTIONS'),
    ('menu-account', 'ACCOUNT'),
    ('menu-wallet', 'WALLET'),
  ]) {
    testWidgets('$key opens $destination', (tester) async {
      await pumpMenu(tester);
      await tapKey(tester, key);
      expect(find.text(destination), findsOneWidget);
    });
  }

  testWidgets('shortcuts without a feature yet say "coming soon"', (tester) async {
    await pumpMenu(tester);
    await tapKey(tester, 'menu-monthly-bill');
    expect(find.text('Monthly Bill is coming soon'), findsOneWidget);
  });

  testWidgets('Legal offers Terms and Privacy', (tester) async {
    await pumpMenu(tester);
    await tapKey(tester, 'menu-legal');
    await tester.tap(find.byKey(const Key('menu-legal-privacy')));
    await tester.pumpAndSettle();
    expect(find.text('LEGAL privacy'), findsOneWidget);
  });

  testWidgets('back returns Home', (tester) async {
    await pumpMenu(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('Cancel in the logout dialog leaves the session intact', (tester) async {
    await pumpMenu(tester);
    await tapKey(tester, 'logout-action');
    expect(find.text('Log out?'), findsOneWidget);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(authRepository.loggedOutWith, isEmpty);
    expect(tokenStorage.accessToken, 'stored-access');
  });

  testWidgets('Confirming in the logout dialog logs out and clears storage', (tester) async {
    await pumpMenu(tester);
    await tapKey(tester, 'logout-action');

    await tester.tap(find.widgetWithText(TextButton, 'Log out'));
    await tester.pumpAndSettle();

    expect(authRepository.loggedOutWith, ['stored-refresh']);
    expect(tokenStorage.accessToken, isNull);
  });
}
