import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:milkful_app/features/account/data/delivery_preferences_repository.dart';
import 'package:milkful_app/features/account/presentation/account_preferences_screen.dart';
import 'package:milkful_app/features/auth/data/profile_repository.dart';
import 'package:milkful_app/features/auth/models/delivery_address.dart';
import 'package:milkful_app/features/auth/models/user_profile.dart';
import 'package:milkful_app/features/onboarding/data/registration_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../fakes/fake_profile_repository.dart';
import '../../fakes/fake_registration_repository.dart';

const _profile = UserProfile(
  userId: 'user-1',
  name: 'Priya',
  mobile: '+919876543210',
  accountType: 'B2C',
  defaultAddressId: 'addr-1',
  defaultAddressZoneId: 'blr-central',
  defaultAddress: DeliveryAddress(
    id: 'addr-1',
    lines: ['C-6-4, Varsha Apartments', 'Sector 6'],
    landmark: 'Near the park',
    city: 'Navi Mumbai',
    state: 'Maharashtra',
    pincode: '400614',
    lat: 0,
    lng: 0,
  ),
);

class _FakePhotoStore implements DoorPhotoStore {
  String? nextPath = '/photos/door.jpg';
  Object? error;
  final deleted = <String>[];

  @override
  Future<String?> pick(String userId, DoorPhotoSource source) async {
    if (error != null) throw error!;
    return nextPath;
  }

  @override
  Future<void> delete(String path) async => deleted.add(path);
}

void main() {
  late _FakePhotoStore photos;
  late GoRouter router;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    photos = _FakePhotoStore();
  });

  Future<void> pumpAccount(WidgetTester tester, {FakeProfileRepository? profile}) async {
    router = GoRouter(
      initialLocation: '/account',
      routes: [
        GoRoute(
          path: '/account',
          builder: (context, state) => AccountPreferencesScreen(photoStore: photos),
        ),
        GoRoute(path: '/profile', builder: (context, state) => const Scaffold(body: Text('PROFILE'))),
        GoRoute(path: '/home', builder: (context, state) => const Scaffold(body: Text('HOME'))),
      ],
    );
    await tester.pumpWidget(
      MultiRepositoryProvider(
        providers: [
          RepositoryProvider<ProfileRepository>.value(
            value: profile ?? FakeProfileRepository(profile: _profile),
          ),
          RepositoryProvider<RegistrationRepository>.value(
            value: FakeRegistrationRepository(
              slots: const [
                DeliverySlot(id: 'evening-6-8', label: 'Evening 6-8 PM'),
                DeliverySlot(id: 'morning-6-8', label: 'Morning 6-8 AM'),
              ],
            ),
          ),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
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

  testWidgets('shows profile, full address and the morning delivery slot', (tester) async {
    await pumpAccount(tester);

    expect(find.text('Account & Preferences'), findsOneWidget);
    expect(find.text('+91 98765 43210'), findsOneWidget);
    expect(
      find.text(
        'C-6-4, Varsha Apartments, Sector 6, Near the park, Navi Mumbai, Maharashtra 400614',
      ),
      findsOneWidget,
    );
    expect(find.text('Morning (6-8 AM)'), findsOneWidget);
  });

  testWidgets('My Profile opens the profile', (tester) async {
    await pumpAccount(tester);
    await tapKey(tester, 'account-profile');
    expect(find.text('PROFILE'), findsOneWidget);
  });

  testWidgets('toggles are saved and survive reopening the screen', (tester) async {
    await pumpAccount(tester);
    expect(tester.widget<Switch>(find.byKey(const Key('pref-call-before'))).value, isFalse);
    expect(tester.widget<Switch>(find.byKey(const Key('pref-ring-bell'))).value, isTrue);

    await tapKey(tester, 'pref-call-before');
    await tapKey(tester, 'pref-ring-bell');

    // Reopen from scratch.
    await tester.pumpWidget(const SizedBox());
    await pumpAccount(tester);

    expect(tester.widget<Switch>(find.byKey(const Key('pref-call-before'))).value, isTrue);
    expect(tester.widget<Switch>(find.byKey(const Key('pref-ring-bell'))).value, isFalse);
  });

  testWidgets('delivery instructions can be added', (tester) async {
    await pumpAccount(tester);
    await tapKey(tester, 'pref-instructions');

    await tester.enterText(find.byKey(const Key('instructions-field')), 'Leave at the door');
    await tester.tap(find.byKey(const Key('instructions-save')));
    await tester.pumpAndSettle();

    expect(
      tester.widget<Text>(find.byKey(const Key('pref-instructions-text'))).data,
      'Leave at the door',
    );
  });

  testWidgets('door photo: add, then remove', (tester) async {
    await pumpAccount(tester);
    await tapKey(tester, 'door-photo-add');
    await tester.tap(find.byKey(const Key('door-photo-gallery')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('door-photo-image')), findsOneWidget);

    await tapKey(tester, 'door-photo-remove');
    expect(find.byKey(const Key('door-photo-add')), findsOneWidget);
    expect(find.byKey(const Key('door-photo-image')), findsNothing);
    expect(photos.deleted, ['/photos/door.jpg']);
  });

  testWidgets('door photo: a picker failure shows a message', (tester) async {
    photos.error = Exception('no camera');
    await pumpAccount(tester);

    await tapKey(tester, 'door-photo-add');
    await tester.tap(find.byKey(const Key('door-photo-camera')));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't add the photo. Please try again."), findsOneWidget);
    expect(find.byKey(const Key('door-photo-add')), findsOneWidget);
  });

  testWidgets('a failed profile load offers Retry', (tester) async {
    final profile = FakeProfileRepository(getMeException: Exception('down'));
    await pumpAccount(tester, profile: profile);
    expect(find.byKey(const Key('account-retry')), findsOneWidget);

    profile.getMeException = null;
    profile.profile = _profile;
    await tester.tap(find.byKey(const Key('account-retry')));
    await tester.pumpAndSettle();

    expect(find.text('Morning (6-8 AM)'), findsOneWidget);
  });

  testWidgets('fits a phone screen without overflow', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await pumpAccount(tester);
    await tester.scrollUntilVisible(find.byKey(const Key('door-photo-add')), 300, scrollable: find.byType(Scrollable).first);
    expect(tester.takeException(), isNull);
  });
}
