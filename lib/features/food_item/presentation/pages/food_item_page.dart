import 'package:fitness_app/core/l10n/l10n.dart';
import 'package:fitness_app/core/widgets/app_header.dart';
import 'package:fitness_app/core/widgets/app_loader.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_bloc.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_event.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_state.dart';
import 'package:fitness_app/features/food_item/presentation/widgets/add_food_items_bottom_sheet.dart';
import 'package:fitness_app/features/food_item/presentation/widgets/empty_food_view.dart';
import 'package:fitness_app/features/food_item/presentation/widgets/food_list_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class FoodItemsPage extends StatefulWidget {
  const FoodItemsPage({super.key});

  @override
  State<FoodItemsPage> createState() => _FoodItemsPageState();
}

class _FoodItemsPageState extends State<FoodItemsPage> {
  @override
  void initState() {
    super.initState();

    context.read<FoodItemsBloc>().add(const LoadFoodItems());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppHeader(title: context.l10n.foodItemsTitle),
      body: BlocBuilder<FoodItemsBloc, FoodItemsState>(
        builder: (context, state) {
          if (state.isLoading) {
            return const AppLoader();
          }

          if (state.items.isEmpty && state.error != null) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    state.error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => context.read<FoodItemsBloc>().add(
                      const LoadFoodItems(),
                    ),
                    child: Text(context.l10n.commonRetry),
                  ),
                ],
              ),
            );
          }

          if (state.items.isEmpty) {
            return const EmptyFoodView();
          }

          return FoodListView(items: state.items);
        },
      ),

      floatingActionButton: FloatingActionButton(
        onPressed: () => showAddFoodItemsBottomSheet(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}
