import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:milkful_app/core/network/api_client.dart';
import 'package:milkful_app/core/router/app_router.dart';
import 'package:milkful_app/features/auth/bloc/auth_bloc.dart';
import 'package:milkful_app/features/auth/bloc/auth_event.dart';
import 'package:milkful_app/features/auth/bloc/auth_state.dart';
import 'package:milkful_app/features/onboarding/bloc/registration_bloc.dart';
import 'package:milkful_app/features/onboarding/data/places_repository.dart';
import 'package:milkful_app/features/onboarding/presentation/address_screen.dart';

import '../../../fakes/fake_auth_repository.dart';
import '../../../fakes/fake_draft_storage.dart';
import '../../../fakes/fake_profile_repository.dart';
import '../../../fakes/fake_secure_token_storage.dart';
import '../../../fakes/fake_places_repository.dart';
import '../../../fakes/fake_registration_repository.dart';

/// Only exercises the screen's non-map chrome (search bar, House/Flat +
/// Landmark fields, Confirm button + RegistrationBloc wiring) — the real
/// GoogleMap widget needs platform channels this harness doesn't provide,
/// so map/geocoding interaction itself isn't covered here; that's what
/// places_repository_test.dart covers at the repository layer instead.
void main() {
  late FakeRegistrationRepository registrationRepository;
  late RegistrationBloc registrationBloc;
  late GoRouter router;

  Future<void> pumpAddressScreen(
    WidgetTester tester, {
    PlacesRepository? placesRepository,
    AuthBloc? authBloc,
  }) async {
    registrationRepository = FakeRegistrationRepository();
    registrationBloc = RegistrationBloc(
      repository: registrationRepository,
      draftStorage: FakeDraftStorage(),
    );
    addTearDown(() => registrationBloc.close());
    // Provided app-wide in main.dart, same as here.
    final auth = authBloc ??
        AuthBloc(
          authRepository: FakeAuthRepository(),
          tokenStorage: FakeSecureTokenStorage(),
          profileRepository: FakeProfileRepository(),
        );
    addTearDown(() => auth.close());
    router = GoRouter(
      initialLocation: '/address',
      refreshListenable: GoRouterRefreshStream(auth.stream),
      // Same /home guard as app_router.dart's: a user with tokens but no
      // profile yet gets bounced from Home back here.
      redirect: (context, state) =>
          auth.state is AuthNeedsRegistration && state.matchedLocation == '/home'
              ? '/address'
              : null,
      routes: [
        GoRoute(path: '/address', builder: (context, state) => const AddressScreen()),
        GoRoute(path: '/slot', builder: (context, state) => const Placeholder()),
        GoRoute(path: '/home', builder: (context, state) => const Text('HOME')),
      ],
    );
    await tester.pumpWidget(
      RepositoryProvider<PlacesRepository>.value(
        value: placesRepository ?? FakePlacesRepository(),
        child: MultiBlocProvider(
          providers: [
            BlocProvider<RegistrationBloc>.value(value: registrationBloc),
            BlocProvider<AuthBloc>.value(value: auth),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      ),
    );
  }

  testWidgets(
      'a signed-in user with no profile yet (AuthNeedsRegistration) lands on Home '
      'once registration succeeds, instead of being bounced back to Address', (tester) async {
    final profileRepository = FakeProfileRepository(
      getMeException: const ApiException(errorCode: 'USER_NOT_FOUND', message: 'not found'),
    );
    final authBloc = AuthBloc(
      authRepository: FakeAuthRepository(),
      tokenStorage: FakeSecureTokenStorage()
        ..accessToken = 'stored-access'
        ..refreshToken = 'stored-refresh'
        ..accessTokenExpiresAt = DateTime.now().add(const Duration(hours: 1)),
      profileRepository: profileRepository,
    )..add(const SessionBootstrapRequested());
    await pumpAddressScreen(tester, authBloc: authBloc);
    await tester.pumpAndSettle();
    expect(authBloc.state, isA<AuthNeedsRegistration>());

    // Registration is about to create the profile, so getMe works from now on.
    profileRepository.getMeException = null;

    await tester.enterText(find.byKey(const Key('house-flat-field')), 'Apt 4B');
    await tester.enterText(find.byKey(const Key('city-field')), 'Bengaluru');
    await tester.enterText(find.byKey(const Key('state-field')), 'Karnataka');
    await tester.enterText(find.byKey(const Key('pincode-field')), '560001');
    await tester.pump();
    final confirmButton = find.widgetWithText(FilledButton, 'Confirm Location');
    await tester.ensureVisible(confirmButton);
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();

    expect(authBloc.state, isA<AuthAuthenticated>());
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets(
    'search bar, House/Flat, City, State, Pincode, and Landmark fields are present',
    (tester) async {
      await pumpAddressScreen(tester);

      expect(find.text('Search for area, street name'), findsOneWidget);
      expect(find.byKey(const Key('house-flat-field')), findsOneWidget);
      expect(find.byKey(const Key('city-field')), findsOneWidget);
      expect(find.byKey(const Key('state-field')), findsOneWidget);
      expect(find.byKey(const Key('pincode-field')), findsOneWidget);
      expect(find.byKey(const Key('landmark-field')), findsOneWidget);
    },
  );

  testWidgets('Confirm Location is disabled until House/Flat, City, State, and a valid '
      'Pincode are all filled in', (tester) async {
    await pumpAddressScreen(tester);

    // Before any camera-idle geocode has resolved (the fake map never fires
    // onCameraIdle in this harness) and with only House/Flat filled in, the
    // button stays disabled.
    await tester.enterText(find.byKey(const Key('house-flat-field')), 'Apt 4B');
    await tester.pump();

    var button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirm Location'));
    expect(button.onPressed, isNull);

    // Filling City/State/Pincode manually — with no geocode ever having
    // resolved — is enough to enable it. This is the point of these fields
    // staying editable rather than read-only: the map/network side is a
    // convenience, not a hard dependency.
    await tester.enterText(find.byKey(const Key('city-field')), 'Bengaluru');
    await tester.enterText(find.byKey(const Key('state-field')), 'Karnataka');
    await tester.enterText(find.byKey(const Key('pincode-field')), '560001');
    await tester.pump();

    button = tester.widget<FilledButton>(find.widgetWithText(FilledButton, 'Confirm Location'));
    expect(button.onPressed, isNotNull);
  });

  testWidgets('Confirm Location submits an AddressDraft built from the manually-entered '
      'fields, forward-geocoding the typed address for lat/lng since no map/search '
      'geocode ever resolved', (tester) async {
    final placesRepository = FakePlacesRepository(
      geocodedAddress: const GeocodedAddress(
        formattedAddress: '1 MG Road, Bengaluru, Karnataka 560001',
        city: 'Bengaluru',
        state: 'Karnataka',
        pincode: '560001',
        lat: 12.9716,
        lng: 77.5946,
      ),
    );
    await pumpAddressScreen(tester, placesRepository: placesRepository);

    await tester.enterText(find.byKey(const Key('house-flat-field')), 'Apt 4B, Building 7');
    await tester.enterText(find.byKey(const Key('landmark-field')), 'Near Central Park West');
    await tester.enterText(find.byKey(const Key('city-field')), 'Bengaluru');
    await tester.enterText(find.byKey(const Key('state-field')), 'Karnataka');
    await tester.enterText(find.byKey(const Key('pincode-field')), '560001');
    await tester.pump();

    final confirmButton = find.widgetWithText(FilledButton, 'Confirm Location');
    await tester.ensureVisible(confirmButton);
    await tester.tap(confirmButton);
    await tester.pumpAndSettle();

    expect(placesRepository.geocodedAddresses, isNotEmpty);
    final registered = registrationBloc.state.draft.address;
    expect(registered, isNotNull);
    expect(registered!.lines, ['Apt 4B, Building 7']);
    expect(registered.landmark, 'Near Central Park West');
    expect(registered.city, 'Bengaluru');
    expect(registered.state, 'Karnataka');
    expect(registered.pincode, '560001');
    expect(registered.lat, 12.9716);
    expect(registered.lng, 77.5946);
  });

  testWidgets(
    'Confirm Location falls back to the map\'s current pin position when both the map\'s '
    'reverse-geocode and the submit-time forward-geocode fail',
    (tester) async {
      final placesRepository = FakePlacesRepository(
        geocodeAddressException: Exception('network down'),
      );
      await pumpAddressScreen(tester, placesRepository: placesRepository);

      await tester.enterText(find.byKey(const Key('house-flat-field')), 'Apt 4B');
      await tester.enterText(find.byKey(const Key('city-field')), 'Bengaluru');
      await tester.enterText(find.byKey(const Key('state-field')), 'Karnataka');
      await tester.enterText(find.byKey(const Key('pincode-field')), '560001');
      await tester.pump();

      final confirmButton = find.widgetWithText(FilledButton, 'Confirm Location');
      await tester.ensureVisible(confirmButton);
      await tester.tap(confirmButton);
      await tester.pumpAndSettle();

      final registered = registrationBloc.state.draft.address;
      expect(registered, isNotNull);
      // Falls back to the fixed default map center (28.6139, 77.2090) since
      // the fake map never fires onCameraIdle in this harness, so
      // _cameraTarget never moves off it.
      expect(registered!.lat, 28.6139);
      expect(registered.lng, 77.2090);
    },
  );
}
