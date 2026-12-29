import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:food_data/common_foods.dart';
import 'package:protein_calculator/core/backup.dart';
import 'package:protein_calculator/core/database/app_database.dart';
import 'package:protein_calculator/core/database/products_dao.dart';
import 'package:protein_calculator/core/database/protein_amounts.dart';
import 'package:protein_calculator/core/domain/daily_routine.dart';
import 'package:protein_calculator/core/domain/entry_mode.dart';
import 'package:protein_calculator/core/domain/product_kind.dart';
import 'package:protein_calculator/core/domain/product_sort.dart';
import 'package:protein_calculator/core/domain/protein_amount.dart';
import 'package:protein_calculator/core/watch/watch_addition.dart';
import 'package:protein_calculator/core/watch/watch_state.dart';
import 'package:protein_calculator/features/entry_form/suggestions.dart';

import 'test_database.dart';

void main() {
  late AppDatabase db;
  final now = DateTime(2026, 12, 20, 10);

  setUp(() => db = openTestDatabase());

  Future<Product> creatine() async =>
      (await db.productsDao.getCreatineProduct())!;

  Future<List<Entry>> entries() => db.select(db.entries).get();

  group('the creatine product', () {
    test('comes with creatine tracked, once', () async {
      expect(await db.productsDao.getCreatineProduct(), isNull);

      await db.settingsDao.setCreatineEnabled(true);
      await db.settingsDao.setCreatineEnabled(false);
      await db.settingsDao.setCreatineEnabled(true);

      final products = await db.select(db.products).get();
      expect(products, hasLength(1));
      expect(products.single.kind, ProductKind.creatine);
      expect(products.single.creatineDoses, 1);
      expect(products.single.amount, const DirectAmount(0));
    });

    test('keeps its name for itself, and its name key', () async {
      await db.settingsDao.setCreatineEnabled(true);

      for (final name in [
        'Créatine',
        'creatine',
        ' CREATINE ',
        '\u0001Créatine',
      ]) {
        await expectLater(
          db.productsDao.insertProduct(
            name: name,
            amount: const DirectAmount(0),
            createdAt: now,
            creatineDoses: 1,
          ),
          throwsA(isA<DuplicateProductNameException>()),
          reason: name,
        );
      }
      final whey = await db.productsDao.insertProduct(
        name: 'Whey',
        amount: const DirectAmount(24),
        createdAt: now,
      );
      await expectLater(
        db.productsDao.updateProduct(
          (await db.productsDao.getProduct(whey))!.copyWith(name: 'Créatine'),
        ),
        throwsA(isA<DuplicateProductNameException>()),
      );
      await expectLater(
        db.recipesDao.saveRecipe(
          name: 'Creatine',
          parts: 1,
          amount: const DirectAmount(0),
          ingredients: const [],
          now: now,
        ),
        throwsA(isA<DuplicateProductNameException>()),
      );
      expect(await db.select(db.products).get(), hasLength(2));
    });

    test('a product named Créatine before it came keeps its name', () async {
      // As 1.7.0 left it, the name not yet kept.
      final id = await db
          .into(db.products)
          .insert(
            ProductsCompanion.insert(
              name: 'Créatine',
              nameKey: 'creatine',
              mode: EntryMode.direct,
              proteinGrams: const Value(0),
              creatineDoses: const Value(1),
              createdAt: now,
            ),
          );
      await db.settingsDao.setCreatineEnabled(true);
      final own = (await db.productsDao.getProduct(id))!;

      await db.productsDao.updateProduct(own.copyWith(creatineDoses: 2));
      expect((await db.productsDao.getProduct(id))!.creatineDoses, 2);

      // Deleted, then put back.
      final deleted = (await db.productsDao.deleteProduct(id))!;
      await db.productsDao.restoreProduct(deleted.$1, ingredients: deleted.$2);
      expect((await db.productsDao.getProduct(id))!.name, 'Créatine');
    });

    test('is never deleted, nor the favorite, nor renamed', () async {
      await db.settingsDao.setCreatineEnabled(true);
      final product = await creatine();

      expect(await db.productsDao.deleteProduct(product.id), isNull);
      await db.productsDao.setFavorite(product.id, favorite: true);
      await db.productsDao.updateProduct(
        product.copyWith(name: 'Autre', creatineDoses: 3),
      );

      final saved = await creatine();
      expect(saved.isFavorite, isFalse);
      expect(saved.name, creatineProductName);
      expect(saved.nameKey, creatineProductKey);
      expect(saved.creatineDoses, 3);
    });

    test('comes under the favorite, whatever the sort', () async {
      await db.settingsDao.setCreatineEnabled(true);
      final whey = await db.productsDao.insertProduct(
        name: 'Whey',
        amount: const DirectAmount(24),
        createdAt: now,
      );
      await db.productsDao.insertProduct(
        name: 'Avoine',
        amount: const DirectAmount(10),
        createdAt: now,
      );
      await db.productsDao.setFavorite(whey, favorite: true);

      for (final sort in ProductSort.values) {
        final sorted = await db.productsDao.watchAll(sort).first;
        expect(sorted.map((p) => p.name).take(2), [
          'Whey',
          creatineProductName,
        ]);
      }
    });

    test('adds creatine alone, without a name', () async {
      await db.settingsDao.setCreatineEnabled(true);
      final product = await creatine();
      await db.productsDao.updateProduct(product.copyWith(creatineDoses: 2));

      await db.entriesDao.addPortion(await creatine(), createdAt: now);

      final entry = (await entries()).single;
      expect(entry.name, isNull);
      expect(entry.proteinGrams, 0);
      expect(entry.creatineDoses, 2);
    });

    test('its routine pauses while creatine is not tracked', () async {
      await db.settingsDao.setCreatineEnabled(true);
      final product = await creatine();
      await db.productsDao.setRoutine(
        product.id,
        DailyRoutine.autoAdd,
        minutes: 8 * 60,
        now: DateTime(2026, 12, 18, 20),
      );
      await db.settingsDao.setCreatineEnabled(false);

      await db.entriesDao.addRoutineEntries(now);
      expect(await entries(), isEmpty);

      // Back on, the days without it are not caught up.
      await db.settingsDao.setCreatineEnabled(true, now: now);
      await db.entriesDao.addRoutineEntries(now);
      expect(await entries(), isEmpty);
      await db.entriesDao.addRoutineEntries(DateTime(2026, 12, 21, 9));
      expect(await entries(), hasLength(1));
    });

    test('is not added while creatine is not tracked', () async {
      await db.settingsDao.setCreatineEnabled(true);
      final product = await creatine();
      expect(await db.productsDao.canAdd(product), isTrue);

      await db.settingsDao.setCreatineEnabled(false);

      expect(await db.productsDao.canAdd(product), isFalse);
      final whey = await db.productsDao.insertProduct(
        name: 'Whey',
        amount: const DirectAmount(24),
        createdAt: now,
      );
      expect(
        await db.productsDao.canAdd((await db.productsDao.getProduct(whey))!),
        isTrue,
      );
    });

    test('its notification removes the creatine it added', () async {
      await db.settingsDao.setCreatineEnabled(true);
      final product = await creatine();
      await db.productsDao.setRoutine(
        product.id,
        DailyRoutine.autoAdd,
        minutes: 8 * 60,
        now: DateTime(2026, 12, 20, 7),
      );
      // A dose taken by hand at the same time stays.
      await db.entriesDao.addCreatineDose(createdAt: DateTime(2026, 12, 20, 9));

      await db.entriesDao.removeRoutineEntry(product.id, now);

      final left = await entries();
      expect(left.single.createdAt, DateTime(2026, 12, 20, 9));
    });

    test('is never suggested', () async {
      await db.settingsDao.setCreatineEnabled(true);
      final products = await db.select(db.products).get();

      final suggestions = matchSuggestions(
        query: 'creat',
        products: products,
        foods: const <CommonFood>[],
        languageCode: 'fr',
      );

      expect(suggestions, isEmpty);
    });
  });

  group('backup', () {
    test('keeps the creatine product and its routine', () async {
      await db.settingsDao.setCreatineEnabled(true);
      final product = await creatine();
      await db.productsDao.setRoutine(
        product.id,
        DailyRoutine.reminder,
        minutes: 8 * 60,
        now: now,
      );
      final backup = parseBackup(await exportBackup(db, now));
      final target = openTestDatabase();

      await restoreBackup(target, backup, now: now);

      final restored = (await target.productsDao.getCreatineProduct())!;
      expect(restored.nameKey, creatineProductKey);
      expect(restored.routine, DailyRoutine.reminder);
      expect(restored.routineMinutes, 8 * 60);
    });

    test('no other product takes its name key', () async {
      await db.productsDao.insertProduct(
        name: 'Whey',
        amount: const DirectAmount(24),
        createdAt: now,
      );
      final text = (await exportBackup(
        db,
        now,
      )).replaceFirst('"name": "Whey"', '"name": "\\u0001creatine"');

      expect(() => parseBackup(text), throwsA(isA<InvalidBackupException>()));
    });

    test('an older backup with creatine tracked gets the product', () async {
      await db.settingsDao.setCreatineEnabled(true);
      final backup = parseBackup(await exportBackup(db, now));
      await db.delete(db.products).go();
      final withoutProduct = Backup(
        entries: backup.entries,
        products: const [],
        dailyGoal: backup.dailyGoal,
        productSort: backup.productSort,
        creatineEnabled: true,
        creatineDoseGrams: backup.creatineDoseGrams,
      );

      await restoreBackup(db, withoutProduct, now: now);

      expect(await db.productsDao.getCreatineProduct(), isNotNull);
    });
  });

  group('watch', () {
    test('names the creatine product, and leaves it out untracked', () async {
      await db.settingsDao.setCreatineEnabled(true);
      final products = await db.productsDao
          .watchAll(ProductSort.alphabetical)
          .first;

      WatchState state({required bool creatineEnabled}) => WatchState.of(
        dayKey: 20261220,
        dayStartHour: 3,
        entries: const [],
        goal: 140,
        products: products,
        handled: const [],
        creatineEnabled: creatineEnabled,
        creatineName: 'Creatine',
      );

      expect(state(creatineEnabled: true).products.single.name, 'Creatine');
      expect(state(creatineEnabled: false).products, isEmpty);
    });

    test('adds the creatine product by its id, without a name', () async {
      await db.settingsDao.setCreatineEnabled(true);
      final product = await creatine();

      final status = await db.watchDao.add(
        WatchAddition(
          id: 'w1',
          productId: product.id,
          name: 'Creatine',
          protein: 0,
          addedAt: DateTime(2026, 12, 20, 8),
          creatineDoses: 1,
        ),
        now,
      );

      expect(status, WatchAdditionStatus.added);
      final entry = (await entries()).single;
      expect(entry.name, isNull);
      expect(entry.creatineDoses, 1);
      expect(entry.fromWatch, isTrue);
    });

    test('adds no creatine once it is no longer tracked', () async {
      await db.settingsDao.setCreatineEnabled(true);
      final product = await creatine();
      await db.settingsDao.setCreatineEnabled(false);

      final status = await db.watchDao.add(
        WatchAddition(
          id: 'w1',
          productId: product.id,
          name: 'Creatine',
          protein: 0,
          addedAt: DateTime(2026, 12, 20, 8),
          creatineDoses: 1,
        ),
        now,
      );

      expect(status, WatchAdditionStatus.invalid);
      expect(await entries(), isEmpty);
    });
  });
}
