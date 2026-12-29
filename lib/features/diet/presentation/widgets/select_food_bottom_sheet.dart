import 'package:fitness_app/core/l10n/l10n.dart';
import 'package:fitness_app/core/l10n/profile_labels.dart';
import 'package:fitness_app/core/routes/routes.dart';
import 'package:fitness_app/core/utils/decimal_input.dart';
import 'package:fitness_app/core/widgets/app_loader.dart';
import 'package:fitness_app/features/diet/domain/entities/meal_entity.dart';
import 'package:fitness_app/features/food_item/domain/entities/food_items_entity.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_bloc.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_event.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_state.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

void showAddFoodBottomSheet(
  BuildContext context,
  Function(List<MealEntity>) onSelected,
) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.black,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (_) => _AddFoodSheet(onSelected: onSelected),
  );
}

class _AddFoodSheet extends StatefulWidget {
  final Function(List<MealEntity>) onSelected;

  const _AddFoodSheet({required this.onSelected});

  @override
  State<_AddFoodSheet> createState() => _AddFoodSheetState();
}

class _AddFoodSheetState extends State<_AddFoodSheet> {
  String search = "";
  Set<String> selectedIds = {};

  @override
  void initState() {
    super.initState();

    context.read<FoodItemsBloc>().add(const LoadFoodItems());
  }

  void toggle(MealEntity meal) {
    setState(() {
      if (selectedIds.contains(meal.id)) {
        selectedIds.remove(meal.id);
      } else {
        selectedIds.add(meal.id);
      }
    });
  }

  void submit(List<FoodItemEntity> foods) {
    final selectedFoods = foods
        .where((food) => selectedIds.contains(food.id))
        .toList();

    final now = DateTime.now().microsecondsSinceEpoch;

    final selectedMeals = selectedFoods.asMap().entries.map((entry) {
      final food = entry.value;

      return MealEntity(
        id: '${food.id}_${now}_${entry.key}',
        name: food.name,
        calories: food.calories ?? 0,
        protein: food.protein ?? 0,
        carbs: food.carbs ?? 0,
        fat: food.fat ?? 0,
        quantity: food.quantity ?? 100,
        unit: food.unit ?? 'g',
        consumedAt: null,
      );
    }).toList();

    Navigator.pop(context);

    widget.onSelected(selectedMeals);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      padding: EdgeInsets.all(16.w),
      child: Column(
        children: [
          Container(
            width: 40.w,
            height: 4.h,
            decoration: BoxDecoration(
              color: Colors.white24,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          SizedBox(height: 16.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                context.l10n.dietSelectFood,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              IconButton(
                tooltip: context.l10n.commonClose,
                icon: const Icon(Icons.close, color: Colors.white),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          TextField(
            style: const TextStyle(color: Colors.white),
            onChanged: (val) => setState(() => search = val),
            decoration: InputDecoration(
              hintText: context.l10n.dietSearchFood,
              hintStyle: const TextStyle(color: Colors.white54),
              filled: true,
              fillColor: Colors.white10,
              prefixIcon: const Icon(Icons.search, color: Colors.white54),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
          ),
          SizedBox(height: 16.h),
          Expanded(
            child: BlocBuilder<FoodItemsBloc, FoodItemsState>(
              builder: (context, state) {
                if (state.isLoading && state.items.isEmpty) {
                  return const AppLoader();
                }

                final foods = state.items.where((food) {
                  if (search.isEmpty) {
                    return true;
                  }

                  return food.name.toLowerCase().contains(search.toLowerCase());
                }).toList();

                if (foods.isEmpty) {
                  return Center(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            context.l10n.dietNoFoodFound,
                            textAlign: TextAlign.center,
                            style: const TextStyle(color: Colors.white),
                          ),
                          SizedBox(height: 16.h),
                          // These open above this sheet; the new food is
                          // listed here when the user comes back.
                          ElevatedButton.icon(
                            onPressed: () =>
                                context.push(Routes.manualFoodEntry),
                            icon: const Icon(Icons.edit_note_rounded),
                            label: Text(context.l10n.foodAddManually),
                          ),
                          SizedBox(height: 8.h),
                          OutlinedButton.icon(
                            onPressed: () =>
                                context.push(Routes.barcodeScanner),
                            icon: const Icon(Icons.qr_code_scanner_rounded),
                            label: Text(context.l10n.foodScanBarcode),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.builder(
                  itemCount: foods.length,

                  itemBuilder: (_, index) {
                    final item = foods[index];

                    final selected = selectedIds.contains(item.id);

                    return Container(
                      margin: EdgeInsets.only(bottom: 10.h),

                      decoration: BoxDecoration(
                        color: selected
                            ? Colors.teal.withValues(alpha: 0.2)
                            : Colors.white.withValues(alpha: 0.05),

                        borderRadius: BorderRadius.circular(12),

                        border: Border.all(
                          color: selected ? Colors.teal : Colors.white12,
                        ),
                      ),

                      child: Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          title: Text(
                            item.name,

                            style: const TextStyle(color: Colors.white),
                          ),

                          subtitle: Text(
                            "${context.l10n.unitKcal(formatDecimal(item.calories ?? 0))} · "
                            "${formatDecimal(item.quantity ?? 100, digits: 2)} "
                            "${foodUnitLabel(context.l10n, item.unit ?? 'g')}",

                            style: const TextStyle(color: Colors.white70),
                          ),

                          trailing: Checkbox(
                            value: selected,

                            onChanged: (_) {
                              setState(() {
                                if (selected) {
                                  selectedIds.remove(item.id);
                                } else {
                                  selectedIds.add(item.id);
                                }
                              });
                            },
                          ),

                          onTap: () {
                            setState(() {
                              if (selected) {
                                selectedIds.remove(item.id);
                              } else {
                                selectedIds.add(item.id);
                              }
                            });
                          },
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          if (selectedIds.isNotEmpty)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  final state = context.read<FoodItemsBloc>().state;

                  submit(state.items);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.tealAccent,
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                ),
                child: Text(
                  context.l10n.dietAddNFood(selectedIds.length),
                  style: const TextStyle(color: Colors.black),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
