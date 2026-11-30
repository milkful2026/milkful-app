import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:milkful_app/features/auth/data/profile_repository.dart';
import 'package:milkful_app/features/cart/data/cart_repository.dart';
import 'package:milkful_app/features/catalog/data/catalog_repository.dart';
import 'package:milkful_app/features/onboarding/data/registration_repository.dart';
import 'package:milkful_app/features/subscriptions/data/subscription_repository.dart';
import 'package:milkful_app/features/wallet/data/wallet_balance_repository.dart';

import '../fakes/fake_cart_repository.dart';
import '../fakes/fake_catalog_repository.dart';
import '../fakes/fake_profile_repository.dart';
import '../fakes/fake_registration_repository.dart';
import '../fakes/fake_subscription_repository.dart';
import '../fakes/fake_wallet_balance_repository.dart';

/// Every repository [HomeScreen] reads, with fakes for any not given.
List<RepositoryProvider> homeRepositoryProviders({
  CatalogRepository? catalog,
  SubscriptionRepository? subscriptions,
  ProfileRepository? profile,
  WalletBalanceRepository? wallet,
  RegistrationRepository? registration,
  CartRepository? cart,
}) =>
    [
      RepositoryProvider<CatalogRepository>.value(value: catalog ?? FakeCatalogRepository()),
      RepositoryProvider<SubscriptionRepository>.value(
        value: subscriptions ?? FakeSubscriptionRepository(),
      ),
      RepositoryProvider<ProfileRepository>.value(value: profile ?? FakeProfileRepository()),
      RepositoryProvider<WalletBalanceRepository>.value(
        value: wallet ?? FakeWalletBalanceRepository(),
      ),
      RepositoryProvider<RegistrationRepository>.value(
        value: registration ?? FakeRegistrationRepository(),
      ),
      RepositoryProvider<CartRepository>.value(value: cart ?? FakeCartRepository()),
    ];
