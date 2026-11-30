import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:milkful_app/features/auth/bloc/auth_bloc.dart';
import 'package:milkful_app/features/catalog/models/category.dart';
import 'package:milkful_app/features/catalog/models/product.dart';
import 'package:milkful_app/features/home/presentation/home_screen.dart';
import 'package:milkful_app/features/onboarding/bloc/registration_bloc.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_catalog_repository.dart';
import '../../../fakes/fake_draft_storage.dart';
import '../../../fakes/fake_profile_repository.dart';
import '../../../fakes/fake_registration_repository.dart';
import '../../../fakes/fake_secure_token_storage.dart';
import '../../../helpers/home_providers.dart';

const _milk = Category(id: 'milk', name: 'Fresh Milk');

const _inStock = Product(
  id: 'cow-milk',
  categoryId: 'milk',
  name: 'Cow Milk',
  description: 'Farm-fresh',
  unit: '1L Bottle',
  price: 68,
  stockState: StockState.inStock,
  subscriptionEligible: true,
);

const _soldOut = Product(
  id: 'buffalo-milk',
  categoryId: 'milk',
  name: 'Buffalo Milk',
  description: 'Rich',
  unit: '1L Pouch',
  price: 84,
  stockState: StockState.outOfStock,
  subscriptionEligible: true,
);

final _comingSoon = Product(
  id: 'low-fat-milk',
  categoryId: 'milk',
  name: 'Low Fat Milk',
  description: 'Light',
  unit: '1L Pouch',
  price: 60,
  stockState: StockState.availableFrom,
  availableFrom: DateTime(2026, 12, 5),
);

void main() {
  Future<void> pumpHome(WidgetTester tester) async {
    final authBloc = AuthBloc(
      authRepository: FakeAuthRepository(),
      tokenStorage: FakeSecureTokenStorage(),
      profileRepository: FakeProfileRepository(),
    );
    addTearDown(authBloc.close);
    final router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
        GoRoute(
          path: '/product/:productId',
          builder: (context, state) => const Scaffold(body: Text('PRODUCT')),
        ),
      ],
    );
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: homeRepositoryProviders(
          catalog: FakeCatalogRepository(
            categories: const [_milk],
            productsByCategory: {'milk': [_inStock, _soldOut, _comingSoon]},
          ),
        ),
        child: MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: authBloc),
            BlocProvider<RegistrationBloc>(
              create: (_) => RegistrationBloc(
                repository: FakeRegistrationRepository(),
                draftStorage: FakeDraftStorage(),
              ),
            ),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  FilledButton addButton(WidgetTester tester, String productId) =>
      tester.widget<FilledButton>(find.byKey(Key('bestseller-add-$productId')));

  testWidgets('in-stock card: no badge, Add enabled', (tester) async {
    await pumpHome(tester);

    expect(find.byKey(const Key('bestseller-stock-badge-cow-milk')), findsNothing);
    expect(addButton(tester, 'cow-milk').onPressed, isNotNull);
  });

  testWidgets('out-of-stock card: badge, Add disabled as "Sold out", subscription switch off',
      (tester) async {
    await pumpHome(tester);

    expect(find.byKey(const Key('bestseller-stock-badge-buffalo-milk')), findsOneWidget);
    expect(find.text('OUT OF STOCK'), findsWidgets);
    expect(addButton(tester, 'buffalo-milk').onPressed, isNull);
    expect(find.descendant(
      of: find.byKey(const Key('bestseller-add-buffalo-milk')),
      matching: find.text('Sold out'),
    ), findsOneWidget);
    final toggle = tester.widget<Switch>(
      find.byKey(const Key('bestseller-subscription-toggle-buffalo-milk')),
    );
    expect(toggle.onChanged, isNull);
  });

  testWidgets('available-from card: shows the date and Add waits as "Soon"', (tester) async {
    await pumpHome(tester);

    expect(find.text('AVAILABLE FROM 5 DEC'), findsWidgets);
    expect(addButton(tester, 'low-fat-milk').onPressed, isNull);
  });
}
