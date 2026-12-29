import 'package:fitness_app/core/l10n/l10n.dart';
import 'package:fitness_app/core/l10n/profile_labels.dart';
import 'package:fitness_app/core/utils/decimal_input.dart';
import 'package:fitness_app/features/diet/domain/entities/meal_entity.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class FoodEntryCard extends StatelessWidget {
  final MealEntity entry;
  final int index;

  final VoidCallback? onDelete;
  final VoidCallback? onQuantityTap;

  const FoodEntryCard({
    super.key,
    required this.entry,
    required this.index,
    this.onDelete,
    this.onQuantityTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 20.h),
      child: Material(
        color: Colors.transparent,
        child: Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: Colors.black,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  ReorderableDragStartListener(
                    index: index,
                    child: const Icon(
                      Icons.drag_handle,
                      color: Colors.cyanAccent,
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Text(
                      mealLabel(context.l10n, entry.name),
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 14.sp,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.l10n.commonDelete,
                    icon: const Icon(Icons.delete, color: Colors.red),
                    onPressed: onDelete,
                  ),
                ],
              ),
              SizedBox(height: 12.h),
              Row(
                children: [
                  _macro(context.l10n.macroCalShort, entry.calories),
                  _macro(context.l10n.macroCarbShort, entry.carbs),
                  _macro(context.l10n.macroProtShort, entry.protein),
                  _macro(context.l10n.macroFat, entry.fat),
                ],
              ),
              SizedBox(height: 12.h),
              Semantics(
                button: true,
                child: GestureDetector(
                  onTap: onQuantityTap,
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 48),
                    alignment: Alignment.center,
                    padding: EdgeInsets.all(8.w),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.cyanAccent),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Text(
                      "${formatDecimal(entry.quantity, digits: 2)} "
                      "${foodUnitLabel(context.l10n, entry.unit)}",
                      style: const TextStyle(color: Colors.cyanAccent),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _macro(String label, num value) {
    return Expanded(
      child: Column(
        children: [
          Text(
            label,
            style: TextStyle(color: Colors.white60, fontSize: 10.sp),
          ),
          Text(
            formatDecimal(value),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }
}
