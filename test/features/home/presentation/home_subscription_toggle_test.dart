import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:milkful_app/features/auth/bloc/auth_bloc.dart';
import 'package:milkful_app/features/catalog/data/catalog_repository.dart';
import 'package:milkful_app/features/catalog/models/category.dart';
import 'package:milkful_app/features/catalog/models/product.dart';
import 'package:milkful_app/features/home/presentation/home_screen.dart';
import 'package:milkful_app/features/onboarding/bloc/registration_bloc.dart';
import 'package:milkful_app/features/subscriptions/data/subscription_repository.dart';
import 'package:milkful_app/features/subscriptions/models/schedule.dart';
import 'package:milkful_app/features/subscriptions/models/subscription_status.dart';
import 'package:milkful_app/features/subscriptions/models/subscription_view.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_catalog_repository.dart';
import '../../../fakes/fake_draft_storage.dart';
import '../../../fakes/fake_profile_repository.dart';
import '../../../fakes/fake_registration_repository.dart';
import '../../../fakes/fake_secure_token_storage.dart';
import '../../../fakes/fake_subscription_repository.dart';

const _milk = Category(id: 'milk', name: 'Fresh Milk');

const _buffalo = Product(
  id: 'buffalo-milk',
  categoryId: 'milk',
  name: 'Buffalo Milk',
  description: 'Rich',
  unit: '1L Pouch',
  price: 84,
  stockState: StockState.inStock,
  subscriptionEligible: true,
);

const _cow = Product(
  id: 'cow-milk',
  categoryId: 'milk',
  name: 'Cow Milk',
  description: 'Farm-fresh',
  unit: '1L Bottle',
  price: 68,
  stockState: StockState.inStock,
  subscriptionEligible: true,
);

void main() {
  late GoRouter router;
  late String? openedProductLocation;
  late Object? openedProductExtra;

  Future<void> pumpHome(WidgetTester tester, {List<SubscriptionView> subscriptions = const []}) async {
    openedProductLocation = null;
    openedProductExtra = null;
    final authBloc = AuthBloc(
      authRepository: FakeAuthRepository(),
      tokenStorage: FakeSecureTokenStorage(),
      profileRepository: FakeProfileRepository(),
    );
    addTearDown(authBloc.close);
    router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
        GoRoute(
          path: '/product/:productId',
          builder: (context, state) {
            openedProductLocation = state.uri.toString();
            openedProductExtra = state.extra;
            return const Scaffold(body: Text('PRODUCT'));
          },
        ),
        GoRoute(path: '/subscriptions', builder: (context, state) => const Scaffold(body: Text('SCHEDULE'))),
      ],
    );
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<CatalogRepository>.value(
            value: FakeCatalogRepository(
              categories: const [_milk],
              productsByCategory: const {'milk': [_buffalo, _cow]},
            ),
          ),
          RepositoryProvider<SubscriptionRepository>.value(
            value: FakeSubscriptionRepository(subscriptions: subscriptions),
          ),
        ],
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

  Switch toggleFor(WidgetTester tester, String productId) =>
      tester.widget<Switch>(find.byKey(Key('bestseller-subscription-toggle-$productId')));

  testWidgets('a product with a live subscription shows its toggle on; others off', (tester) async {
    await pumpHome(tester, subscriptions: [
      const SubscriptionView(
        id: 'sub-1',
        productId: 'cow-milk',
        quantity: 1,
        schedule: Schedule(type: ScheduleType.daily),
        status: SubscriptionStatus.active,
      ),
      const SubscriptionView(
        id: 'sub-2',
        productId: 'buffalo-milk',
        quantity: 1,
        schedule: Schedule(type: ScheduleType.daily),
        status: SubscriptionStatus.stopped,
      ),
    ]);

    expect(toggleFor(tester, 'cow-milk').value, isTrue);
    expect(toggleFor(tester, 'buffalo-milk').value, isFalse, reason: 'stopped subscriptions do not count');
  });

  testWidgets('switching a toggle on opens the product screen with Daily pre-selected', (tester) async {
    await pumpHome(tester);

    final toggle = find.byKey(const Key('bestseller-subscription-toggle-buffalo-milk'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(find.text('PRODUCT'), findsOneWidget);
    expect(openedProductLocation, '/product/buffalo-milk?plan=daily');
    expect(openedProductExtra, _buffalo);
  });

  testWidgets('switching an on toggle off opens Schedule to manage it, cancelling nothing', (tester) async {
    await pumpHome(tester, subscriptions: [
      const SubscriptionView(
        id: 'sub-1',
        productId: 'cow-milk',
        quantity: 1,
        schedule: Schedule(type: ScheduleType.daily),
        status: SubscriptionStatus.active,
      ),
    ]);

    final toggle = find.byKey(const Key('bestseller-subscription-toggle-cow-milk'));
    await tester.ensureVisible(toggle);
    await tester.pumpAndSettle();
    await tester.tap(toggle);
    await tester.pumpAndSettle();

    expect(find.text('SCHEDULE'), findsOneWidget);
  });
}
