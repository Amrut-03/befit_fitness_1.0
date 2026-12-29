import 'package:fitness_app/core/l10n/l10n.dart';
import 'package:fitness_app/core/theme/app_colors.dart';
import 'package:fitness_app/core/widgets/app_header.dart';
import 'package:fitness_app/features/diet/domain/entities/diet_plan_entity.dart';
import 'package:fitness_app/features/diet/domain/entities/meal_entity.dart';
import 'package:fitness_app/features/diet/presentation/bloc/diet_bloc.dart';
import 'package:fitness_app/features/diet/presentation/bloc/diet_event.dart';
import 'package:fitness_app/features/diet/presentation/widgets/diet_plan_header_section.dart';
import 'package:fitness_app/features/diet/presentation/widgets/edit_quantity_bottom_sheet.dart';
import 'package:fitness_app/features/diet/presentation/widgets/food_entry_list.dart';
import 'package:fitness_app/features/diet/presentation/widgets/select_food_bottom_sheet.dart';
import 'package:fitness_app/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

class PlanDietPage extends StatefulWidget {
  final DietPlanEntity? existingPlan;

  const PlanDietPage({super.key, this.existingPlan});

  @override
  State<PlanDietPage> createState() => _PlanDietPageState();
}

class _PlanDietPageState extends State<PlanDietPage> {
  final TextEditingController _nameController = TextEditingController();
  List<MealEntity> meals = [];
  bool _isMacroSectionExpanded = true;
  double get consumedCalories => meals.fold(0, (sum, m) => sum + m.calories);

  double get consumedCarbs => meals.fold(0, (sum, m) => sum + m.carbs);

  double get consumedProtein => meals.fold(0, (sum, m) => sum + m.protein);

  double get consumedFat => meals.fold(0, (sum, m) => sum + m.fat);

  /// What the page opened with, to spot unsaved changes.
  late final String _initialName;
  late final List<MealEntity> _initialMeals;

  // Meals are replaced, never mutated, so comparing the instances is enough.
  bool get _hasUnsavedChanges =>
      _nameController.text.trim() != _initialName.trim() ||
      !listEquals(meals, _initialMeals);

  @override
  void initState() {
    super.initState();

    context.read<DietBloc>().add(LoadDietPlans());

    if (widget.existingPlan != null) {
      _nameController.text = widget.existingPlan!.name;

      meals = List.from(widget.existingPlan!.meals);
    }

    _initialName = _nameController.text;
    _initialMeals = List.of(meals);
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text.trim();

    if (name.isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(context.l10n.dietNameRequired)));
      return;
    }

    final existing = widget.existingPlan;

    context.read<DietBloc>().add(
      SaveDietPlanEvent(
        DietPlanEntity(
          id: existing?.id ?? DateTime.now().millisecondsSinceEpoch.toString(),
          name: name,
          meals: meals,
          activeDate: existing?.activeDate,
        ),
      ),
    );

    context.pop();
  }

  /// Leaves the page, asking first when there are unsaved changes.
  Future<void> _leave() async {
    if (_hasUnsavedChanges) {
      final discard = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: Text(dialogContext.l10n.dietDiscardTitle),
          content: Text(dialogContext.l10n.dietDiscardBody),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(dialogContext.l10n.dietKeepEditing),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(dialogContext.l10n.dietDiscard),
            ),
          ],
        ),
      );
      if (discard != true) return;
    }

    if (mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    // canPop stays false so typing a name doesn't need a rebuild; _leave
    // decides, for both the system back gesture and the app bar's button.
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppHeader(
          title: context.l10n.dietPlanYourDiet,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios),
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: _leave,
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.save),
              onPressed: _save,
              tooltip: context.l10n.dietSavePlan,
            ),
          ],
        ),
        body: Column(
          children: [
            BlocBuilder<ProfileBloc, ProfileState>(
              builder: (context, state) {
                // The plan can be named and saved even if the profile hasn't
                // loaded; only the goals are missing then.
                final profile = state is ProfileLoaded ? state.profile : null;

                return DietPlanHeaderSection(
                  controller: _nameController,

                  isExpanded: _isMacroSectionExpanded,

                  onToggle: () {
                    setState(() {
                      _isMacroSectionExpanded = !_isMacroSectionExpanded;
                    });
                  },

                  calories: consumedCalories,

                  carbs: consumedCarbs,

                  protein: consumedProtein,

                  fat: consumedFat,

                  caloriesGoal: profile?.dailyCalorieGoal.toDouble() ?? 0,

                  carbsGoal: profile?.carbsGoal.toDouble() ?? 0,

                  proteinGoal: profile?.proteinGoal.toDouble() ?? 0,

                  fatGoal: profile?.fatGoal.toDouble() ?? 0,
                );
              },
            ),
            Expanded(
              child: ClipRect(
                child: FoodEntryList(
                  meals: meals,

                  onReorder: (updatedList) {
                    setState(() {
                      meals = updatedList;
                    });
                  },

                  onDelete: (index) {
                    setState(() {
                      meals.removeAt(index);
                    });
                  },

                  onQuantityTap: (index) {
                    showEditQuantityBottomSheet(
                      context: context,

                      meal: meals[index],

                      onUpdated: (updatedMeal) {
                        setState(() {
                          meals[index] = updatedMeal;
                        });
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
        floatingActionButton: FloatingActionButton.extended(
          heroTag: "add_food_button",
          onPressed: () {
            showAddFoodBottomSheet(context, (selectedMeals) {
              setState(() {
                meals.addAll(selectedMeals);
              });
            });
          },
          backgroundColor: AppColors.primary,
          icon: const Icon(Icons.add, color: Colors.black),
          label: Text(
            context.l10n.dietAddFood,
            style: const TextStyle(
              color: Colors.black,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
    );
  }
}
