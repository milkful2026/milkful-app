import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:milkful_app/core/network/api_client.dart';
import 'package:milkful_app/features/auth/data/profile_repository.dart';
import 'package:milkful_app/features/auth/models/delivery_address.dart';
import 'package:milkful_app/features/auth/models/user_profile.dart';
import 'package:milkful_app/features/onboarding/data/places_repository.dart';
import 'package:milkful_app/features/profile/presentation/address_form_screen.dart';
import 'package:milkful_app/features/profile/presentation/addresses_screen.dart';
import 'package:milkful_app/features/profile/presentation/edit_profile_screen.dart';

import '../../fakes/fake_places_repository.dart';
import '../../fakes/fake_profile_repository.dart';

const _home = DeliveryAddress(
  id: 'addr-1',
  lines: ['45 Residency Road'],
  city: 'Bangalore',
  state: 'Karnataka',
  pincode: '560001',
  lat: 12.97,
  lng: 77.59,
  isDefault: true,
);
const _office = DeliveryAddress(
  id: 'addr-2',
  lines: ['3rd Floor, Prestige Tower'],
  landmark: 'Opp. bus stop',
  city: 'Bangalore',
  state: 'Karnataka',
  pincode: '560025',
  lat: 12.97,
  lng: 77.60,
);

UserProfile _profile({
  List<DeliveryAddress> addresses = const [_home, _office],
}) => UserProfile(
  userId: 'user-1',
  name: 'Vikram Mehta',
  mobile: '+919876543210',
  accountType: 'B2C',
  defaultAddressId: 'addr-1',
  defaultAddress: _home,
  email: 'vikram@example.com',
  addresses: addresses,
);

/// Hosts [screen] one push above a stub page, so the screen can pop back
/// with a result like it does in the app. Returns the popped results.
Future<List<Object?>> _pump(
  WidgetTester tester,
  Widget screen, {
  required FakeProfileRepository repo,
  FakePlacesRepository? places,
}) async {
  final results = <Object?>[];
  final router = GoRouter(
    initialLocation: '/host',
    routes: [
      GoRoute(
        path: '/host',
        builder: (context, _) => Scaffold(
          body: TextButton(
            onPressed: () async =>
                results.add(await context.push<Object?>('/screen')),
            child: const Text('open'),
          ),
        ),
      ),
      GoRoute(path: '/screen', builder: (_, _) => screen),
      GoRoute(
        path: '/profile/addresses/new',
        builder: (_, _) => const AddressFormScreen(),
      ),
      GoRoute(
        path: '/profile/addresses/:id/edit',
        builder: (_, s) =>
            AddressFormScreen(existing: s.extra! as DeliveryAddress),
      ),
    ],
  );
  await tester.pumpWidget(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider<ProfileRepository>.value(value: repo),
        RepositoryProvider<PlacesRepository>.value(
          value: places ?? FakePlacesRepository(),
        ),
      ],
      child: MaterialApp.router(routerConfig: router),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
  return results;
}

void main() {
  group('EditProfileScreen', () {
    testWidgets('shows current values; mobile is read-only', (tester) async {
      final repo = FakeProfileRepository(profile: _profile());
      await _pump(tester, const EditProfileScreen(), repo: repo);

      expect(
        find.widgetWithText(TextFormField, 'Vikram Mehta'),
        findsOneWidget,
      );
      expect(
        find.widgetWithText(TextFormField, 'vikram@example.com'),
        findsOneWidget,
      );
      final mobile = tester.widget<TextFormField>(
        find.byKey(const Key('editProfile.mobile')),
      );
      expect(mobile.enabled, isFalse);
      expect(find.text("Your mobile number can't be changed"), findsOneWidget);
    });

    testWidgets('saves name and email, then goes back', (tester) async {
      final repo = FakeProfileRepository(profile: _profile());
      final results = await _pump(
        tester,
        const EditProfileScreen(),
        repo: repo,
      );

      await tester.enterText(
        find.byKey(const Key('editProfile.name')),
        'Vikram S Mehta',
      );
      await tester.enterText(
        find.byKey(const Key('editProfile.email')),
        'vikram.new@example.com',
      );
      await tester.tap(find.byKey(const Key('editProfile.save')));
      await tester.pumpAndSettle();

      expect(repo.calls, [
        'updateProfile:Vikram S Mehta:vikram.new@example.com',
      ]);
      expect(results, [true]);
      expect(find.text('open'), findsOneWidget); // back on the host page
    });

    testWidgets('invalid email is caught before saving', (tester) async {
      final repo = FakeProfileRepository(profile: _profile());
      await _pump(tester, const EditProfileScreen(), repo: repo);

      await tester.enterText(
        find.byKey(const Key('editProfile.email')),
        'not-an-email',
      );
      await tester.tap(find.byKey(const Key('editProfile.save')));
      await tester.pumpAndSettle();

      expect(find.text('Enter a valid email address'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });

    testWidgets('server error is shown and the screen stays', (tester) async {
      final repo = FakeProfileRepository(profile: _profile())
        ..editException = const ApiException(
          errorCode: 'VALIDATION_ERROR',
          message: 'Name rejected',
        );
      await _pump(tester, const EditProfileScreen(), repo: repo);

      await tester.tap(find.byKey(const Key('editProfile.save')));
      await tester.pumpAndSettle();

      expect(find.text('Name rejected'), findsOneWidget);
      expect(find.text('Edit Profile'), findsOneWidget);
    });
  });

  group('AddressesScreen', () {
    testWidgets('lists addresses with the default marked', (tester) async {
      await _pump(
        tester,
        const AddressesScreen(),
        repo: FakeProfileRepository(profile: _profile()),
      );

      expect(find.text('45 Residency Road'), findsOneWidget);
      expect(find.text('3rd Floor, Prestige Tower'), findsOneWidget);
      expect(find.text('Landmark: Opp. bus stop'), findsOneWidget);
      expect(find.text('Default'), findsOneWidget);
    });

    testWidgets('the default address offers no Delete or Make default', (
      tester,
    ) async {
      await _pump(
        tester,
        const AddressesScreen(),
        repo: FakeProfileRepository(profile: _profile()),
      );

      await tester.tap(find.byKey(const Key('addresses.menu.addr-1')));
      await tester.pumpAndSettle();

      expect(find.text('Edit'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
      expect(find.text('Make default'), findsNothing);
    });

    testWidgets('make another address the default', (tester) async {
      final repo = FakeProfileRepository(profile: _profile());
      await _pump(tester, const AddressesScreen(), repo: repo);

      await tester.tap(find.byKey(const Key('addresses.menu.addr-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make default'));
      await tester.pumpAndSettle();

      expect(repo.calls, ['setDefaultAddress:addr-2']);
      expect(find.text('Default address updated'), findsOneWidget);
      expect(repo.profile!.defaultAddress!.id, 'addr-2');
    });

    testWidgets('delete a non-default address after confirming', (
      tester,
    ) async {
      final repo = FakeProfileRepository(profile: _profile());
      await _pump(tester, const AddressesScreen(), repo: repo);

      await tester.tap(find.byKey(const Key('addresses.menu.addr-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('addresses.confirmDelete')));
      await tester.pumpAndSettle();

      expect(repo.calls, ['deleteAddress:addr-2']);
      expect(find.text('3rd Floor, Prestige Tower'), findsNothing);
    });

    testWidgets('add an address as the new default', (tester) async {
      final repo = FakeProfileRepository(profile: _profile());
      final places = FakePlacesRepository();
      await _pump(tester, const AddressesScreen(), repo: repo, places: places);

      await tester.tap(find.byKey(const Key('addresses.add')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('addressForm.line1')),
        'Flat 9, Lake View',
      );
      await tester.enterText(
        find.byKey(const Key('addressForm.city')),
        'Bangalore',
      );
      await tester.enterText(
        find.byKey(const Key('addressForm.state')),
        'Karnataka',
      );
      await tester.enterText(
        find.byKey(const Key('addressForm.pincode')),
        '560034',
      );
      await tester.tap(find.byKey(const Key('addressForm.makeDefault')));
      await tester.tap(find.byKey(const Key('addressForm.save')));
      await tester.pumpAndSettle();

      expect(places.geocodedAddresses.single, contains('560034'));
      expect(repo.calls, ['addAddress:560034:true']);
      expect(
        find.text('Flat 9, Lake View'),
        findsOneWidget,
      ); // back on the refreshed list
      expect(repo.profile!.defaultAddress!.lines, ['Flat 9, Lake View']);
    });

    testWidgets('edit an address', (tester) async {
      final repo = FakeProfileRepository(profile: _profile());
      await _pump(tester, const AddressesScreen(), repo: repo);

      await tester.tap(find.byKey(const Key('addresses.menu.addr-2')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(
        find.widgetWithText(TextFormField, '3rd Floor, Prestige Tower'),
        findsOneWidget,
      );
      await tester.enterText(
        find.byKey(const Key('addressForm.line1')),
        '4th Floor, Prestige Tower',
      );
      await tester.tap(find.byKey(const Key('addressForm.save')));
      await tester.pumpAndSettle();

      expect(repo.calls, ['updateAddress:addr-2']);
      expect(find.text('4th Floor, Prestige Tower'), findsOneWidget);
    });
  });

  group('AddressFormScreen', () {
    testWidgets(
      'an address we do not deliver to shows the reason and is not saved',
      (tester) async {
        final repo = FakeProfileRepository(profile: _profile())
          ..editException = const ApiException(
            errorCode: 'NOT_SERVICEABLE',
            message: "Sorry, we don't deliver to pincode 999999 yet",
          );
        await _pump(tester, const AddressFormScreen(), repo: repo);

        await tester.enterText(
          find.byKey(const Key('addressForm.line1')),
          'Somewhere',
        );
        await tester.enterText(
          find.byKey(const Key('addressForm.city')),
          'Far',
        );
        await tester.enterText(
          find.byKey(const Key('addressForm.state')),
          'Away',
        );
        await tester.enterText(
          find.byKey(const Key('addressForm.pincode')),
          '999999',
        );
        await tester.tap(find.byKey(const Key('addressForm.save')));
        await tester.pumpAndSettle();

        expect(
          find.text("Sorry, we don't deliver to pincode 999999 yet"),
          findsOneWidget,
        );
        expect(find.text('Add Address'), findsWidgets); // still on the form
      },
    );

    testWidgets('a new address that cannot be found on the map is refused', (
      tester,
    ) async {
      final repo = FakeProfileRepository(profile: _profile());
      final places = FakePlacesRepository(
        geocodeAddressException: Exception('no match'),
      );
      await _pump(
        tester,
        const AddressFormScreen(),
        repo: repo,
        places: places,
      );

      await tester.enterText(
        find.byKey(const Key('addressForm.line1')),
        'Nowhere 1',
      );
      await tester.enterText(find.byKey(const Key('addressForm.city')), 'X');
      await tester.enterText(find.byKey(const Key('addressForm.state')), 'Y');
      await tester.enterText(
        find.byKey(const Key('addressForm.pincode')),
        '560099',
      );
      await tester.tap(find.byKey(const Key('addressForm.save')));
      await tester.pumpAndSettle();

      expect(
        find.textContaining("Couldn't find this address on the map"),
        findsOneWidget,
      );
      expect(repo.calls, isEmpty);
    });

    testWidgets('requires a 6-digit pincode', (tester) async {
      final repo = FakeProfileRepository(profile: _profile());
      await _pump(tester, const AddressFormScreen(), repo: repo);

      await tester.enterText(
        find.byKey(const Key('addressForm.line1')),
        'Flat 1',
      );
      await tester.enterText(find.byKey(const Key('addressForm.city')), 'Pune');
      await tester.enterText(find.byKey(const Key('addressForm.state')), 'MH');
      await tester.enterText(
        find.byKey(const Key('addressForm.pincode')),
        '4110',
      );
      await tester.tap(find.byKey(const Key('addressForm.save')));
      await tester.pumpAndSettle();

      expect(find.text('Enter a 6-digit pincode'), findsOneWidget);
      expect(repo.calls, isEmpty);
    });
  });
}
