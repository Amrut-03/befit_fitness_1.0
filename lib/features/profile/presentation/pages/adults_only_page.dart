import 'package:fitness_app/core/l10n/l10n.dart';
import 'package:fitness_app/core/routes/routes.dart';
import 'package:fitness_app/core/theme/app_colors.dart';
import 'package:fitness_app/features/profile/domain/entities/profile_entity.dart';
import 'package:fitness_app/features/profile/presentation/widgets/delete_account_tile.dart';
import 'package:fitness_app/features/profile/presentation/widgets/profile_settings_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';

/// Shown instead of Home when the saved age is under 18. Older versions
/// accepted ages from 10, so these profiles exist. The age can be corrected,
/// and the account and its data can be deleted.
class AdultsOnlyPage extends StatelessWidget {
  const AdultsOnlyPage({super.key, required this.profile});

  final ProfileEntity profile;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surfaceDim,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(24.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: 60.h),
              Text(
                context.l10n.adultsOnlyTitle,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 24.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 12.h),
              Text(
                context.l10n.adultsOnlyBody,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white70, fontSize: 14.sp),
              ),
              SizedBox(height: 32.h),
              SettingsTile(
                icon: Icons.edit,
                title: context.l10n.adultsOnlyFixAge,
                onTap: () => context.push(Routes.editProfile, extra: profile),
              ),
              SettingsTile(
                icon: Icons.logout,
                title: context.l10n.profileLogout,
                onTap: () => confirmAndLogout(context),
              ),
              const DeleteAccountTile(),
            ],
          ),
        ),
      ),
    );
  }
}
