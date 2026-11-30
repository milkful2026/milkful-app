import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:milkful_app/features/auth/bloc/auth_bloc.dart';
import 'package:milkful_app/features/catalog/models/product.dart';
import 'package:milkful_app/features/home/presentation/home_screen.dart';
import 'package:milkful_app/features/onboarding/bloc/registration_bloc.dart';
import 'package:milkful_app/features/onboarding/bloc/registration_event.dart';
import 'package:milkful_app/features/onboarding/data/registration_repository.dart';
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
import '../../../helpers/home_providers.dart';

const _cow = Product(
  id: 'cow-milk',
  categoryId: 'milk',
  name: 'Cow Milk',
  description: 'Farm-fresh',
  unit: '1L Bottle',
  price: 68,
  stockState: StockState.inStock,
);

DateTime _day(int offset) {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day + offset);
}

SubscriptionView _dailyCow({List<DateTime> skippedDates = const []}) => SubscriptionView(
      id: 'sub-1',
      productId: 'cow-milk',
      quantity: 2,
      schedule: const Schedule(type: ScheduleType.daily),
      status: SubscriptionStatus.active,
      startDate: _day(0),
      skippedDates: skippedDates,
    );

void main() {
  late GoRouter router;

  Future<void> pumpHome(
    WidgetTester tester, {
    List<SubscriptionView> subscriptions = const [],
    RegistrationBloc? registrationBloc,
  }) async {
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
        GoRoute(path: '/catalog', builder: (context, state) => const Scaffold(body: Text('CATALOG'))),
        GoRoute(path: '/subscriptions', builder: (context, state) => const Scaffold(body: Text('SCHEDULE'))),
      ],
    );
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: homeRepositoryProviders(
          catalog: FakeCatalogRepository(productsById: const {'cow-milk': _cow}),
          subscriptions: FakeSubscriptionRepository(subscriptions: subscriptions),
        ),
        child: MultiBlocProvider(
          providers: [
            BlocProvider<AuthBloc>.value(value: authBloc),
            BlocProvider<RegistrationBloc>(
              create: (_) =>
                  registrationBloc ??
                  RegistrationBloc(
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

  Finder inDayItems(Finder finder) =>
      find.descendant(of: find.byKey(const Key('delivery-day-items')), matching: finder);

  testWidgets('a running subscription shows on the calendar: a dot on every delivery day and '
      "tomorrow's items listed by name", (tester) async {
    await pumpHome(tester, subscriptions: [_dailyCow()]);

    expect(find.byKey(const Key('delivery-calendar')), findsOneWidget);
    expect(find.byKey(const Key('delivery-dot-scheduled')), findsNWidgets(7));
    expect(inDayItems(find.text('Cow Milk')), findsOneWidget);
    expect(inDayItems(find.text('Qty 2 · Delivers Daily')), findsOneWidget);
    expect(inDayItems(find.text('Scheduled')), findsOneWidget);
    expect(find.text('Deliveries for tomorrow'), findsOneWidget);
  });

  testWidgets('a skipped day shows as skipped', (tester) async {
    await pumpHome(tester, subscriptions: [_dailyCow(skippedDates: [_day(1)])]);

    expect(find.byKey(const Key('delivery-dot-skipped')), findsOneWidget);
    expect(inDayItems(find.text('Skipped')), findsOneWidget);
  });

  testWidgets('selecting another day shows that day', (tester) async {
    await pumpHome(tester, subscriptions: [_dailyCow(skippedDates: [_day(1)])]);

    final day3 = find.byKey(const Key('delivery-day-3'));
    await tester.ensureVisible(day3);
    await tester.tap(day3);
    await tester.pumpAndSettle();

    expect(inDayItems(find.text('Scheduled')), findsOneWidget);
  });

  testWidgets('no subscriptions: "No deliveries for tomorrow" with ADD opening the catalog', (
    tester,
  ) async {
    await pumpHome(tester);

    expect(find.text('No deliveries for tomorrow'), findsOneWidget);
    expect(find.byKey(const Key('delivery-dot-scheduled')), findsNothing);

    final add = find.byKey(const Key('delivery-calendar-add'));
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pumpAndSettle();

    expect(find.text('CATALOG'), findsOneWidget);
  });

  testWidgets('Manage opens the Schedule tab', (tester) async {
    await pumpHome(tester, subscriptions: [_dailyCow()]);

    final manage = find.byKey(const Key('delivery-calendar-manage'));
    await tester.ensureVisible(manage);
    await tester.tap(manage);
    await tester.pumpAndSettle();

    expect(find.text('SCHEDULE'), findsOneWidget);
  });

  testWidgets('morning only: no slot chips, just the morning window — even when the zone '
      'also has an evening slot', (tester) async {
    final registrationBloc = RegistrationBloc(
      repository: FakeRegistrationRepository(
        slots: const [
          DeliverySlot(id: 'evening-6-8', label: 'Evening 6-8 PM'),
          DeliverySlot(id: 'morning-6-8', label: 'Morning 6-8 AM'),
        ],
      ),
      draftStorage: FakeDraftStorage(),
    );
    registrationBloc.add(const DeliverySlotsRequested('blr-central'));
    await pumpHome(tester, registrationBloc: registrationBloc);

    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.textContaining('Evening'), findsNothing);
    expect(find.text('Morning delivery · 6-8 AM'), findsOneWidget);
  });
}
