import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:milkful_app/features/catalog/bloc/catalog_bloc.dart';
import 'package:milkful_app/features/catalog/data/catalog_repository.dart';
import 'package:milkful_app/features/catalog/models/category.dart';
import 'package:milkful_app/features/catalog/models/product.dart';
import 'package:milkful_app/features/catalog/presentation/catalog_page.dart';
import 'package:milkful_app/features/catalog/presentation/catalog_screen.dart';

import '../../../fakes/fake_catalog_repository.dart';

const _milk = Category(id: 'milk', name: 'Fresh Milk');
const _curd = Category(id: 'curd', name: 'Yogurt & Curd');

const _cowMilk = Product(
  id: 'cow-milk',
  categoryId: 'milk',
  name: 'Cow Milk',
  description: 'Farm-fresh',
  unit: '1L Bottle',
  price: 68,
  stockState: StockState.inStock,
);

const _curd500 = Product(
  id: 'curd-500g',
  categoryId: 'curd',
  name: 'Fresh Curd',
  description: 'Set curd',
  unit: '500g Cup',
  price: 45,
  stockState: StockState.inStock,
);

FakeCatalogRepository _repository() => FakeCatalogRepository(
      categories: const [_milk, _curd],
      productsByCategory: const {
        'milk': [_cowMilk],
        'curd': [_curd500],
      },
      searchResults: const [_cowMilk, _curd500],
    );

void main() {
  group('CatalogPage entry points', () {
    Future<FakeCatalogRepository> pumpPage(WidgetTester tester, String location) async {
      final repository = _repository();
      final router = GoRouter(
        initialLocation: location,
        routes: [
          GoRoute(
            path: '/catalog',
            builder: (context, state) =>
                CatalogPage(initialCategoryId: state.uri.queryParameters['category']),
          ),
        ],
      );
      await tester.pumpWidget(
        RepositoryProvider<CatalogRepository>.value(
          value: repository,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      return repository;
    }

    testWidgets('"View All" (/catalog) lands on All and shows every product', (tester) async {
      final repository = await pumpPage(tester, '/catalog');

      final bloc = BlocProvider.of<CatalogBloc>(
        tester.element(find.byType(CatalogScreen)),
      );
      expect(bloc.state.showingAll, isTrue);
      expect(repository.requestedCategoryIds, isEmpty,
          reason: 'must not fall back to the first category');
      expect(find.byKey(const Key('product-card-cow-milk')), findsOneWidget);
      expect(find.byKey(const Key('product-card-curd-500g')), findsOneWidget);
      expect(find.text('2 items'), findsOneWidget);
    });

    testWidgets('a category tile (/catalog?category=curd) lands on that category', (tester) async {
      final repository = await pumpPage(tester, '/catalog?category=curd');

      final bloc = BlocProvider.of<CatalogBloc>(
        tester.element(find.byType(CatalogScreen)),
      );
      expect(bloc.state.showingAll, isFalse);
      expect(bloc.state.selectedCategoryId, 'curd');
      expect(repository.requestedCategoryIds, ['curd']);
    });

    testWidgets('an unknown category falls back to All', (tester) async {
      await pumpPage(tester, '/catalog?category=nope');

      final bloc = BlocProvider.of<CatalogBloc>(
        tester.element(find.byType(CatalogScreen)),
      );
      expect(bloc.state.showingAll, isTrue);
    });
  });

  group('filter & sort', () {
    late FakeCatalogRepository repository;

    Future<void> pumpScreen(WidgetTester tester) async {
      repository = _repository();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: BlocProvider(
              create: (_) => CatalogBloc(repository: repository),
              child: const CatalogScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('sort sheet: picking an option sorts; Relevance resets it', (tester) async {
      await pumpScreen(tester);
      expect(find.text('Sort'), findsOneWidget);

      await tester.tap(find.byKey(const Key('catalog-sort-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('catalog-sort-sheet')), findsOneWidget);
      expect(find.text('Relevance'), findsOneWidget);

      await tester.tap(find.byKey(const Key('catalog-sort-priceDesc')));
      await tester.pumpAndSettle();

      expect(repository.searchSorts.last, CatalogSort.priceDesc);
      expect(find.text('Price ↓'), findsOneWidget);

      await tester.tap(find.byKey(const Key('catalog-sort-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('catalog-sort-relevance')));
      await tester.pumpAndSettle();

      expect(find.text('Sort'), findsOneWidget);
      // Back to a plain category browse (no sort → GET /products).
      expect(repository.requestedCategoryIds.length, 2);
    });

    testWidgets('filter sheet applies; active filters show as removable chips with a count', (
      tester,
    ) async {
      await pumpScreen(tester);

      await tester.tap(find.byKey(const Key('catalog-filter-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('catalog-filter-sheet')), findsOneWidget);

      await tester.tap(find.byKey(const Key('filter-category-curd')));
      await tester.tap(find.byKey(const Key('filter-veg')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('catalog-filter-apply')));
      await tester.pumpAndSettle();

      expect(repository.searchFilters.last?.categoryIds, ['curd']);
      expect(repository.searchFilters.last?.vegOnly, isTrue);
      expect(find.byKey(const Key('catalog-filter-count')), findsOneWidget);
      expect(find.byKey(const Key('active-filter-category-curd')), findsOneWidget);
      expect(find.byKey(const Key('active-filter-veg')), findsOneWidget);

      // Remove one chip.
      await tester.tap(find.descendant(
        of: find.byKey(const Key('active-filter-veg')),
        matching: find.byIcon(Icons.close),
      ));
      await tester.pumpAndSettle();
      expect(repository.searchFilters.last?.vegOnly, isFalse);
      expect(find.byKey(const Key('active-filter-veg')), findsNothing);

      // Clear all.
      await tester.tap(find.byKey(const Key('active-filters-clear-all')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('active-filter-category-curd')), findsNothing);
      expect(find.byKey(const Key('catalog-filter-count')), findsNothing);
    });

    testWidgets("the sheet's Clear all resets every choice before applying", (tester) async {
      await pumpScreen(tester);

      await tester.tap(find.byKey(const Key('catalog-filter-toggle')));
      await tester.pumpAndSettle();
      final clear = find.byKey(const Key('catalog-filter-clear'));
      expect(tester.widget<TextButton>(clear).onPressed, isNull, reason: 'nothing to clear yet');

      await tester.tap(find.byKey(const Key('filter-organic')));
      await tester.pumpAndSettle();
      await tester.tap(clear);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('catalog-filter-apply')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('active-filter-organic')), findsNothing);
    });

    testWidgets('toolbar, chips and both sheets fit a phone screen without overflow', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400); // 360 x 800 dp
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await pumpScreen(tester);

      await tester.tap(find.byKey(const Key('catalog-filter-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('filter-category-milk')));
      await tester.tap(find.byKey(const Key('filter-category-curd')));
      await tester.tap(find.byKey(const Key('filter-veg')));
      await tester.tap(find.byKey(const Key('filter-organic')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await tester.tap(find.byKey(const Key('catalog-filter-apply')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('catalog-sort-toggle')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('catalog-sort-priceAsc')));
      await tester.pumpAndSettle();

      expect(find.text('Price ↑'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
