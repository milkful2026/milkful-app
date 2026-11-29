import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:milkful_app/features/catalog/data/catalog_repository.dart';
import 'package:milkful_app/features/catalog/presentation/catalog_page.dart';

import '../../../fakes/fake_catalog_repository.dart';

void main() {
  Future<GoRouter> pumpCatalog(WidgetTester tester, {required bool viaPush}) async {
    final router = GoRouter(
      initialLocation: '/orders',
      routes: [
        GoRoute(path: '/home', builder: (context, state) => const Scaffold(body: Text('HOME'))),
        GoRoute(path: '/orders', builder: (context, state) => const Scaffold(body: Text('ORDERS'))),
        GoRoute(path: '/catalog', builder: (context, state) => const CatalogPage()),
      ],
    );
    await tester.pumpWidget(
      RepositoryProvider<CatalogRepository>.value(
        value: FakeCatalogRepository(),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    viaPush ? router.push('/catalog') : router.go('/catalog');
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets(
      'back goes Home when the catalog was opened with go (nothing to pop) — '
      'e.g. from My Orders / order detail', (tester) async {
    await pumpCatalog(tester, viaPush: false);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('back returns to the previous page when the catalog was pushed', (tester) async {
    await pumpCatalog(tester, viaPush: true);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    expect(find.text('ORDERS'), findsOneWidget);
  });
}
