import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';

import '../../models/food_items_model.dart';

class FoodItemLocalDataSource {
  final Box box;

  FoodItemLocalDataSource(this.box);

  static const String cacheKey = 'food_items';

  Future<void> cacheFoodItems(List<FoodItemModel> foods) async {
    final jsonList = foods.map((e) => e.toJson()).toList();

    await box.put(cacheKey, jsonList);
  }

  Future<List<FoodItemModel>> getCachedFoodItems() async {
    final data = box.get(cacheKey);

    if (data is! List) return [];

    // After a restart Hive returns Map<dynamic, dynamic>, so each entry has to
    // be converted. The cache only speeds up the first paint: if it can't be
    // read, the live list still loads.
    try {
      return [
        for (final e in data)
          FoodItemModel.fromJson(Map<String, dynamic>.from(e as Map)),
      ];
    } catch (e) {
      debugPrint('Food cache unreadable, ignoring it: ${e.runtimeType}');
      return [];
    }
  }
}
