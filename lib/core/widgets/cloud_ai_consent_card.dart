import 'package:fitness_app/core/ai/cloud_ai_consent.dart';
import 'package:fitness_app/core/l10n/l10n.dart';
import 'package:fitness_app/core/theme/app_colors.dart';
import 'package:fitness_app/core/utils/privacy_policy.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// Says what cloud AI sends to Google and lets the user turn it on.
class CloudAiConsentCard extends StatelessWidget {
  const CloudAiConsentCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      padding: EdgeInsets.all(18.w),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.04),
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            context.l10n.cloudAiTitle,
            style: TextStyle(
              color: Colors.white,
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            context.l10n.cloudAiBody,
            style: TextStyle(color: Colors.white70, fontSize: 13.sp),
          ),
          SizedBox(height: 12.h),
          Wrap(
            spacing: 8.w,
            children: [
              ElevatedButton(
                onPressed: () =>
                    context.read<CloudAiConsentCubit>().setAllowed(true),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.black,
                ),
                child: Text(context.l10n.cloudAiTurnOn),
              ),
              TextButton(
                onPressed: () => openPrivacyPolicy(context),
                child: Text(context.l10n.privacyPolicy),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// The on/off switch in Profile, so consent is as easy to withdraw as to give.
class CloudAiTile extends StatelessWidget {
  const CloudAiTile({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.only(bottom: 14.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20.r),
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        type: MaterialType.transparency,
        child: SwitchListTile(
          value: context.watch<CloudAiConsentCubit>().state,
          onChanged: context.read<CloudAiConsentCubit>().setAllowed,
          secondary: const Icon(Icons.auto_awesome, color: AppColors.primary),
          title: Text(
            context.l10n.cloudAiTile,
            style: TextStyle(
              color: Colors.white,
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          subtitle: Text(
            context.l10n.cloudAiTileHint,
            style: TextStyle(color: Colors.white60, fontSize: 12.sp),
          ),
        ),
      ),
    );
  }
}
