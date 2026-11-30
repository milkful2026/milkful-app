import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:milkful_app/features/auth/bloc/auth_bloc.dart';
import 'package:milkful_app/features/auth/bloc/auth_event.dart';
import 'package:milkful_app/features/auth/models/delivery_address.dart';
import 'package:milkful_app/features/auth/models/user_profile.dart';
import 'package:milkful_app/features/cart/models/cart_line_item.dart';
import 'package:milkful_app/features/cart/models/cart_view.dart';
import 'package:milkful_app/features/cart/models/frequency.dart';
import 'package:milkful_app/features/home/presentation/home_screen.dart';
import 'package:milkful_app/features/onboarding/bloc/registration_bloc.dart';
import 'package:milkful_app/features/onboarding/data/registration_repository.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_cart_repository.dart';
import '../../../fakes/fake_draft_storage.dart';
import '../../../fakes/fake_profile_repository.dart';
import '../../../fakes/fake_registration_repository.dart';
import '../../../fakes/fake_secure_token_storage.dart';
import '../../../fakes/fake_wallet_balance_repository.dart';
import '../../../helpers/home_providers.dart';

const _profile = UserProfile(
  userId: 'user-1',
  name: 'Priya',
  mobile: '+919876543210',
  accountType: 'B2C',
  defaultAddressId: 'addr-1',
  defaultAddressZoneId: 'blr-central',
  defaultAddress: DeliveryAddress(
    id: 'addr-1',
    lines: ['C-6-4, Varsha Apartments'],
    city: 'Bengaluru',
    state: 'Karnataka',
    pincode: '560001',
    lat: 0,
    lng: 0,
  ),
);

const _oneLineCart = CartView(
  items: [
    CartLineItem(
      id: 'li-1',
      productId: 'cow-milk',
      quantity: 1,
      frequency: Frequency.oneTime,
      addedAt: '2026-08-31T10:00:00.000Z',
    ),
  ],
  cartVersion: 1,
);

void main() {
  late GoRouter router;

  Future<void> pumpHome(
    WidgetTester tester, {
    FakeProfileRepository? profile,
    FakeCartRepository? cart,
    int walletBalance = 0,
    List<DeliverySlot> slots = const [],
  }) async {
    final authBloc = AuthBloc(
      authRepository: FakeAuthRepository(),
      tokenStorage: FakeSecureTokenStorage()
        ..accessToken = 'stored-access'
        ..refreshToken = 'stored-refresh',
      profileRepository: FakeProfileRepository(),
    );
    addTearDown(authBloc.close);
    router = GoRouter(
      initialLocation: '/home',
      routes: [
        GoRoute(path: '/home', builder: (context, state) => const HomeScreen()),
        GoRoute(path: '/cart', builder: (context, state) => const Scaffold(body: Text('CART'))),
        GoRoute(path: '/menu', builder: (context, state) => const Scaffold(body: Text('MENU'))),
        GoRoute(path: '/wallet', builder: (context, state) => const Scaffold(body: Text('WALLET'))),
        GoRoute(path: '/profile', builder: (context, state) => const Placeholder()),
      ],
    );
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: homeRepositoryProviders(
          profile: profile ?? FakeProfileRepository(profile: _profile),
          cart: cart,
          wallet: FakeWalletBalanceRepository(balance: walletBalance),
          registration: FakeRegistrationRepository(slots: slots),
        ),
        child: BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: BlocProvider<RegistrationBloc>(
            create: (_) => RegistrationBloc(
              repository: FakeRegistrationRepository(),
              draftStorage: FakeDraftStorage(),
            ),
            child: MaterialApp.router(routerConfig: router),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('B2B account shows the role indicator chip', (tester) async {
    final tokenStorage = FakeSecureTokenStorage()
      ..refreshToken = 'stored-refresh'
      ..accessToken = 'stored-access'
      ..accessTokenExpiresAt = DateTime.now().add(const Duration(hours: 1));
    final authBloc = AuthBloc(
      authRepository: FakeAuthRepository(),
      tokenStorage: tokenStorage,
      profileRepository: FakeProfileRepository(
        profile: const UserProfile(
          userId: 'user-1',
          name: 'B2B Buyer',
          mobile: '+919876543210',
          accountType: 'B2B',
          defaultAddressId: 'addr-1',
        ),
      ),
    );
    addTearDown(authBloc.close);
    // SessionBootstrapRequested is the real path that resolves
    // accountType via GET /users/me — the same one app startup uses.
    authBloc.add(const SessionBootstrapRequested());
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: homeRepositoryProviders(),
        child: BlocProvider<AuthBloc>.value(
          value: authBloc,
          child: BlocProvider<RegistrationBloc>(
            create: (_) => RegistrationBloc(
              repository: FakeRegistrationRepository(),
              draftStorage: FakeDraftStorage(),
            ),
            child: const MaterialApp(home: HomeScreen()),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('B2B account'), findsOneWidget);
  });

  testWidgets('header shows the morning window, the default address and the wallet balance', (
    tester,
  ) async {
    await pumpHome(
      tester,
      walletBalance: 1250,
      slots: const [
        DeliverySlot(id: 'evening-6-8', label: 'Evening 6-8 PM'),
        DeliverySlot(id: 'morning-6-8', label: 'Morning 6-8 AM'),
      ],
    );

    expect(
      tester.widget<Text>(find.byKey(const Key('home-header-window'))).data,
      '6-8 AM',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('home-header-address'))).data,
      'C-6-4, Varsha Apartments, Bengaluru',
    );
    expect(
      tester.widget<Text>(find.byKey(const Key('home-wallet-balance'))).data,
      '₹1,250',
    );
  });

  testWidgets('header degrades gracefully when the profile fails to load', (tester) async {
    await pumpHome(tester, profile: FakeProfileRepository(getMeException: Exception('down')));

    expect(
      tester.widget<Text>(find.byKey(const Key('home-header-address'))).data,
      'Set your delivery address',
    );
    expect(tester.widget<Text>(find.byKey(const Key('home-header-window'))).data, '6-8 AM');
  });

  testWidgets('the avatar opens the Menu', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('home-menu-button')));
    await tester.pumpAndSettle();

    expect(find.text('MENU'), findsOneWidget);
  });

  testWidgets('the wallet badge opens the Wallet', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.byKey(const Key('home-wallet')));
    await tester.pumpAndSettle();

    expect(find.text('WALLET'), findsOneWidget);
  });

  testWidgets('cart bar: hidden when the cart is empty', (tester) async {
    await pumpHome(tester);

    expect(find.byKey(const Key('cart-fab')), findsNothing);
  });

  testWidgets('cart bar: shows the item count and opens the cart', (tester) async {
    await pumpHome(tester, cart: FakeCartRepository(getCartResult: _oneLineCart));

    expect(find.text('Cart'), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('cart-bar-count'))).data, '1 item');

    await tester.tap(find.byKey(const Key('cart-fab')));
    await tester.pumpAndSettle();

    expect(find.text('CART'), findsOneWidget);
  });

  testWidgets('coming back to Home refreshes the cart count', (tester) async {
    final cart = FakeCartRepository();
    await pumpHome(tester, cart: cart);
    expect(find.byKey(const Key('cart-fab')), findsNothing);

    router.push('/menu');
    await tester.pumpAndSettle();
    cart.getCartResult = _oneLineCart;
    router.pop();
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('cart-fab')), findsOneWidget);
  });

  testWidgets('MA-147: the Profile tab navigates to /profile', (tester) async {
    await pumpHome(tester);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();

    expect(router.state.uri.path, '/profile');
  });
}
