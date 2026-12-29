import 'package:fitness_app/core/l10n/l10n.dart';
import 'package:fitness_app/core/theme/app_colors.dart';
import 'package:fitness_app/features/food_item/domain/entities/food_items_entity.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_bloc.dart';
import 'package:fitness_app/features/food_item/presentation/bloc/food_item_event.dart';
import 'package:fitness_app/features/food_scanner/domain/entities/scanned_food_entity.dart'
    as scanned;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

Future<void> showProductBottomSheet(
  BuildContext context,
  scanned.FoodItemEntity product,
) {
  return showModalBottomSheet(
    context: context,
    backgroundColor: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
    ),
    builder: (_) {
      return Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (product.imageUrl != null)
              ClipRRect(
                borderRadius: BorderRadius.circular(20.r),
                child: Image.network(
                  product.imageUrl!,
                  height: 120.h,
                  fit: BoxFit.cover,
                ),
              ),
            SizedBox(height: 18.h),
            Text(
              product.name,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white,
                fontSize: 22.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 8.h),
            if (product.brand != null)
              Text(
                product.brand!,
                style: TextStyle(color: Colors.white54, fontSize: 13.sp),
              ),
            SizedBox(height: 24.h),
            Text(
              context.l10n.foodPer('100', 'g'),
              style: TextStyle(color: Colors.white54, fontSize: 12.sp),
            ),
            SizedBox(height: 8.h),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _macroItem(
                  context.l10n.statCalories,
                  "${product.calories.toInt()}",
                  Colors.orangeAccent,
                ),
                _macroItem(
                  context.l10n.macroProtein,
                  "${product.protein.toInt()}g",
                  Colors.greenAccent,
                ),
                _macroItem(
                  context.l10n.macroCarbs,
                  "${product.carbs.toInt()}g",
                  Colors.blueAccent,
                ),
                _macroItem(
                  context.l10n.macroFat,
                  "${product.fat.toInt()}g",
                  Colors.pinkAccent,
                ),
              ],
            ),
            SizedBox(height: 28.h),
            SizedBox(
              width: double.infinity,
              height: 54.h,
              child: ElevatedButton(
                onPressed: () {
                  final food = FoodItemEntity(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),

                    name: product.name,

                    brand: product.brand,

                    imageUrl: product.imageUrl,

                    calories: product.calories,

                    protein: product.protein,

                    carbs: product.carbs,

                    fat: product.fat,

                    barcode: product.barcode,

                    source: "barcode",

                    createdAt: DateTime.now(),
                  );

                  context.read<FoodItemsBloc>().add(SaveFoodItems(food));

                  // Saving a food doesn't log it, so say what happens next.
                  final messenger = ScaffoldMessenger.of(context);
                  final message = context.l10n.foodScannedSaved;

                  context.pop();
                  context.pop();

                  messenger.showSnackBar(SnackBar(content: Text(message)));
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18.r),
                  ),
                ),
                child: Text(
                  context.l10n.foodAddTitle,
                  style: TextStyle(
                    color: Colors.black,
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            SizedBox(height: 20.h),
          ],
        ),
      );
    },
  );
}

Widget _macroItem(String title, String value, Color color) {
  return Column(
    children: [
      Text(
        value,
        style: TextStyle(
          color: color,
          fontSize: 16.sp,
          fontWeight: FontWeight.bold,
        ),
      ),
      SizedBox(height: 4.h),
      Text(
        title,
        style: TextStyle(color: Colors.white54, fontSize: 11.sp),
      ),
    ],
  );
}
