import 'dart:io';

import 'package:fitness_app/features/food_item/data/datasources/local/food_item_local_datasource.dart';
import 'package:fitness_app/features/food_item/data/datasources/remote/food_item_remote_datasource_impl.dart';
import 'package:fitness_app/features/food_item/data/models/food_items_model.dart';
import 'package:fitness_app/features/food_item/data/repositories/food_items_repository_impl.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

class _Remote extends Fake implements FoodItemsRemoteDataSource {
  List<FoodItemModel> live = const [];
  FoodItemModel? saved;

  @override
  Stream<List<FoodItemModel>> getFoodItems() => Stream.value(live);

  @override
  Future<void> saveFoodItem(FoodItemModel item) async => saved = item;
}

void main() {
  late Directory dir;
  late Box box;
  late _Remote remote;

  final egg = FoodItemModel(
    id: 'f1',
    name: 'Boiled egg',
    brand: 'Farm',
    imageUrl: 'https://example.com/egg.png',
    source: 'barcode',
    barcode: '8901234567890',
    calories: 78,
    protein: 6.3,
    carbs: 0.6,
    fat: 5.3,
    quantity: 1,
    unit: 'piece',
    createdAt: DateTime(2026, 12, 1, 9, 30),
  );
  const rice = FoodItemModel(id: 'f2', name: 'Rice', source: 'manual');

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('hive_food');
    Hive.init(dir.path);
    box = await Hive.openBox('food');
    remote = _Remote();
  });

  tearDown(() async {
    await Hive.close();
    await dir.delete(recursive: true);
  });

  /// Closes Hive and reads the box from disk again, as after an app restart.
  Future<void> restart() async {
    await Hive.close();
    Hive.init(dir.path);
    box = await Hive.openBox('food');
  }

  FoodItemsRepositoryImpl repository() =>
      FoodItemsRepositoryImpl(remote, FoodItemLocalDataSource(box));

  test('cached foods keep every field after a restart', () async {
    await FoodItemLocalDataSource(box).cacheFoodItems([egg, rice]);
    await restart();

    // Proves the box was really re-read from disk: the conversion used before
    // the fix can't handle what Hive returns now.
    final raw = box.get(FoodItemLocalDataSource.cacheKey);
    expect(
      () => List<Map<String, dynamic>>.from(raw as List),
      throwsA(isA<TypeError>()),
    );

    expect(await FoodItemLocalDataSource(box).getCachedFoodItems(), [
      egg,
      rice,
    ]);
  });

  test('after a restart: cached list first, then the live list', () async {
    await FoodItemLocalDataSource(box).cacheFoodItems([egg]);
    await restart();
    remote.live = [egg, rice];

    expect(await repository().getFoodItems().toList(), [
      [egg.toEntity()],
      [egg.toEntity(), rice.toEntity()],
    ]);

    // The live list is what the next start shows.
    await restart();
    expect(await FoodItemLocalDataSource(box).getCachedFoodItems(), [
      egg,
      rice,
    ]);
  });

  final unreadable = <String, Object>{
    'not a list': 'garbage',
    'entries that are not maps': [1, 'two'],
    'an entry without the required fields': [
      {'calories': 78},
    ],
    'a field of the wrong type': [
      {'id': 'f1', 'name': 'Egg', 'source': 'manual', 'calories': 'many'},
    ],
  };
  unreadable.forEach((name, value) {
    test('unreadable cache ($name) still lets the live list through', () async {
      await box.put(FoodItemLocalDataSource.cacheKey, value);
      await restart();
      remote.live = [egg];

      expect(await repository().getFoodItems().toList(), [
        [egg.toEntity()],
      ]);
    });
  });

  test(
    'saving a food sends every field, including serving and barcode',
    () async {
      await repository().saveFoodItem(egg.toEntity());

      final saved = remote.saved!;
      expect(saved.quantity, 1);
      expect(saved.unit, 'piece');
      expect(saved.barcode, '8901234567890');
      expect(saved.toEntity(), egg.toEntity());
    },
  );
}
