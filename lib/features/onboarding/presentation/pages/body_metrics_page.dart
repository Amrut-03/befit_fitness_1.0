import 'package:fitness_app/core/l10n/l10n.dart';
import 'package:fitness_app/core/routes/routes.dart';
import 'package:fitness_app/core/theme/app_colors.dart';
import 'package:fitness_app/features/onboarding/domain/utils/goal_calculator.dart';
import 'package:fitness_app/features/onboarding/presentation/bloc/onboarding_bloc.dart';
import 'package:fitness_app/features/onboarding/presentation/bloc/onboarding_event.dart';
import 'package:fitness_app/features/onboarding/presentation/bloc/onboarding_state.dart';
import 'package:fitness_app/features/onboarding/presentation/widgets/onboarding_step_guard.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

class BodyMetricsPage extends StatelessWidget {
  const BodyMetricsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,

      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,

            end: Alignment.bottomRight,

            colors: [
              AppColors.background,
              AppColors.surfaceNavy,
              AppColors.background,
            ],
          ),
        ),

        child: SafeArea(
          child: SingleChildScrollView(
            physics: const BouncingScrollPhysics(),

            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.w),

              child: BlocBuilder<OnboardingProfileBloc, OnboardingProfileState>(
                builder: (context, state) {
                  if (state.selectedGoal == null ||
                      state.selectedGender == null) {
                    return const OnboardingStepGuard(
                      canProceed: false,
                      fallbackRoute: Routes.genderSelection,
                      child: SizedBox.shrink(),
                    );
                  }

                  return Column(
                    children: [
                      SizedBox(
                        height: MediaQuery.of(context).size.height * 0.08,
                      ),

                      /// TITLE
                      Text(
                        context.l10n.onbMetricsTitle,

                        textAlign: TextAlign.center,

                        style: TextStyle(
                          color: Colors.white,

                          fontSize: 34.sp,

                          fontWeight: FontWeight.bold,
                        ),
                      ),

                      SizedBox(height: 12.h),

                      /// SUBTITLE
                      Text(
                        context.l10n.onbMetricsSubtitle,

                        textAlign: TextAlign.center,

                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.6),

                          fontSize: 15.sp,
                        ),
                      ),

                      SizedBox(height: 50.h),

                      /// WEIGHT
                      _MetricCard(
                        title: context.l10n.metricWeight,

                        value: state.weight.round(),

                        unit: context.l10n.unitKgShort,

                        icon: Icons.monitor_weight,

                        min: ProfileLimits.minWeight,

                        max: ProfileLimits.maxWeight,

                        onChanged: (value) {
                          context.read<OnboardingProfileBloc>().add(
                            UpdateWeightEvent(value),
                          );
                        },
                      ),

                      SizedBox(height: 24.h),

                      /// HEIGHT
                      _MetricCard(
                        title: context.l10n.metricHeight,

                        value: state.height.round(),

                        unit: context.l10n.unitCmShort,

                        icon: Icons.height,

                        min: ProfileLimits.minHeight,

                        max: ProfileLimits.maxHeight,

                        onChanged: (value) {
                          context.read<OnboardingProfileBloc>().add(
                            UpdateHeightEvent(value),
                          );
                        },
                      ),

                      SizedBox(height: 24.h),

                      /// AGE
                      _MetricCard(
                        title: context.l10n.metricAge,

                        value: state.age.round(),

                        unit: context.l10n.unitYearsShort,

                        icon: Icons.cake,

                        min: ProfileLimits.minAge,

                        max: ProfileLimits.maxAge,

                        onChanged: (value) {
                          context.read<OnboardingProfileBloc>().add(
                            UpdateAgeEvent(value),
                          );
                        },
                      ),

                      SizedBox(height: 40.h),

                      /// CONTINUE BUTTON
                      SizedBox(
                        width: double.infinity,

                        height: 58.h,

                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.primary,

                            elevation: 12,

                            shadowColor: AppColors.primary.withValues(
                              alpha: 0.4,
                            ),

                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22.r),
                            ),
                          ),

                          onPressed: () {
                            context.push(Routes.activityLevel);
                          },

                          child: Text(
                            context.l10n.commonContinue,

                            style: TextStyle(
                              color: Colors.black,

                              fontSize: 17.sp,

                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),

                      SizedBox(height: 40.h),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final String title;

  final int value;

  final String unit;

  final IconData icon;

  final double min;

  final double max;

  final Function(double) onChanged;

  const _MetricCard({
    required this.title,

    required this.value,

    required this.unit,

    required this.icon,

    required this.min,

    required this.max,

    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(22.w),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(28.r),

        gradient: LinearGradient(
          colors: [
            Colors.white.withValues(alpha: 0.05),

            Colors.white.withValues(alpha: 0.02),
          ],
        ),

        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),

      child: Column(
        children: [
          Row(
            children: [
              Icon(icon, color: AppColors.primary, size: 28.sp),

              SizedBox(width: 12.w),

              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),

              Text(
                "$value $unit",

                style: TextStyle(
                  color: AppColors.primary,

                  fontSize: 24.sp,

                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),

          SizedBox(height: 20.h),

          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppColors.primary,

              inactiveTrackColor: Colors.white.withValues(alpha: 0.08),

              thumbColor: AppColors.primary,

              overlayColor: AppColors.primary.withValues(alpha: 0.15),
            ),

            child: Slider(
              value: value.toDouble().clamp(min, max),

              min: min,

              max: max,

              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
