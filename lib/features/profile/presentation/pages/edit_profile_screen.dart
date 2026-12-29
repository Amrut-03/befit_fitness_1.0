import 'package:fitness_app/core/l10n/l10n.dart';
import 'package:fitness_app/core/l10n/profile_labels.dart';
import 'package:fitness_app/core/theme/app_colors.dart';
import 'package:fitness_app/core/utils/decimal_input.dart';
import 'package:fitness_app/core/widgets/app_header.dart';
import 'package:fitness_app/features/onboarding/domain/utils/goal_calculator.dart';
import 'package:fitness_app/features/profile/domain/entities/profile_entity.dart';
import 'package:fitness_app/features/profile/presentation/bloc/profile_bloc.dart';
import 'package:fitness_app/features/profile/presentation/widgets/profile_text_field.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class EditProfilePage extends StatefulWidget {
  final ProfileEntity profile;

  const EditProfilePage({super.key, required this.profile});

  @override
  State<EditProfilePage> createState() => _EditProfilePageState();
}

class _EditProfilePageState extends State<EditProfilePage> {
  late TextEditingController _nameController;

  late TextEditingController _weightController;

  late TextEditingController _heightController;

  late TextEditingController _ageController;

  late String goal;

  late String gender;

  late String activityLevel;

  bool _saving = false;

  static const _genders = ['Male', 'Female', 'Prefer Not To Say'];

  static const _activityLevels = [
    'Sedentary',
    'Lightly Active',
    'Active',
    'Athlete',
  ];

  final List<String> goals = [
    'Build Muscle',
    'Lose Weight',
    'Stay Fit',
    'Improve Strength',
    'Fitness Goal',
  ];

  @override
  void initState() {
    super.initState();

    _nameController = TextEditingController(text: widget.profile.name);

    _weightController = TextEditingController(
      text: widget.profile.weight == 0
          ? ''
          : formatDecimal(widget.profile.weight, digits: 2),
    );

    _heightController = TextEditingController(
      text: widget.profile.height == 0
          ? ''
          : formatDecimal(widget.profile.height, digits: 2),
    );

    _ageController = TextEditingController(
      text: widget.profile.age == 0
          ? ''
          : widget.profile.age.round().toString(),
    );

    goal = goals.contains(widget.profile.goal)
        ? widget.profile.goal
        : goals.first;

    gender = widget.profile.gender;

    activityLevel = widget.profile.activityLevel;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _weightController.dispose();
    _heightController.dispose();
    _ageController.dispose();
    super.dispose();
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: Colors.red,
        ),
      );
  }

  void _save() {
    final weight = parseDecimal(_weightController.text);
    final height = parseDecimal(_heightController.text);
    final age = int.tryParse(_ageController.text.trim());

    if (weight == null || !ProfileLimits.isValidWeight(weight)) {
      return _showError(context.l10n.profileInvalidWeight);
    }
    if (height == null || !ProfileLimits.isValidHeight(height)) {
      return _showError(context.l10n.profileInvalidHeight);
    }
    if (age == null || !ProfileLimits.isValidAge(age)) {
      return _showError(context.l10n.profileInvalidAge);
    }

    final goals = GoalCalculator.dailyGoals(
      goal: goal,
      gender: gender,
      weight: weight,
      height: height,
      age: age,
      activityLevel: activityLevel,
    );

    setState(() => _saving = true);

    context.read<ProfileBloc>().add(
      UpdateProfileEvent(
        ProfileEntity(
          name: _nameController.text.trim(),
          email: widget.profile.email,
          goal: goal,
          streak: widget.profile.streak,
          weight: weight,
          height: height,
          age: age.toDouble(),
          gender: gender,
          photoUrl: widget.profile.photoUrl,
          dailyStepGoal: goals.steps,
          dailyCalorieGoal: goals.calories,
          proteinGoal: goals.protein,
          carbsGoal: goals.carbs,
          fatGoal: goals.fat,
          activityLevel: activityLevel,
        ),
      ),
    );
  }

  /// Closes the page only once the save has gone through.
  void _onProfileState(BuildContext context, ProfileState state) {
    if (!_saving) return;
    if (state is ProfileLoaded) {
      _saving = false;
      Navigator.pop(context);
    } else if (state is ProfileError) {
      setState(() => _saving = false);
      _showError(state.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocListener<ProfileBloc, ProfileState>(
      listener: _onProfileState,
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppHeader(title: context.l10n.profileEdit),
        body: SingleChildScrollView(
          padding: EdgeInsets.all(20.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: CircleAvatar(
                  radius: 52.r,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    _nameController.text.trim().isNotEmpty
                        ? _nameController.text.trim()[0].toUpperCase()
                        : "A",
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 38.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 30.h),
              _label(context.l10n.profileFullName),
              ProfileTextField(
                controller: _nameController,
                hint: context.l10n.profileEnterName,
              ),
              SizedBox(height: 18.h),
              _label(context.l10n.profileGoal),
              _dropdown(
                value: goal,
                items: goals,
                labelOf: (e) => e == 'Fitness Goal'
                    ? context.l10n.goalFitnessGoal
                    : goalLabel(context.l10n, e),
                onChanged: (value) => setState(() => goal = value),
              ),
              SizedBox(height: 18.h),
              _label(context.l10n.profileWeightKg),
              ProfileTextField(
                controller: _weightController,
                hint: context.l10n.profileEnterWeight,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              SizedBox(height: 18.h),
              _label(context.l10n.profileHeightCm),
              ProfileTextField(
                controller: _heightController,
                hint: context.l10n.profileEnterHeight,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
              ),
              SizedBox(height: 18.h),
              _label(context.l10n.metricAge),
              ProfileTextField(
                controller: _ageController,
                hint: context.l10n.profileEnterAge,
                keyboardType: TextInputType.number,
              ),
              SizedBox(height: 18.h),
              _label(context.l10n.profileGender),
              SizedBox(height: 10.h),
              Row(
                children: [
                  for (final (i, g) in _genders.indexed) ...[
                    if (i > 0) SizedBox(width: 12.w),
                    _genderButton(g),
                  ],
                ],
              ),
              SizedBox(height: 18.h),
              _label(context.l10n.calcActivityLevel),
              _dropdown(
                value: activityLevel,
                items: {..._activityLevels, activityLevel},
                labelOf: (e) => activityLabel(context.l10n, e),
                onChanged: (value) => setState(() => activityLevel = value),
              ),
              SizedBox(height: 18.h),
              Text(
                context.l10n.goalsMedicalNote,
                style: TextStyle(color: Colors.white70, fontSize: 12.sp),
              ),
              SizedBox(height: 40.h),
              SizedBox(
                width: double.infinity,
                height: 55.h,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18.r),
                    ),
                  ),
                  onPressed: _saving ? null : _save,
                  child: Text(
                    context.l10n.profileSave,
                    style: TextStyle(
                      color: Colors.black,
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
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

  Widget _label(String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Text(
        text,
        style: TextStyle(
          color: Colors.white,
          fontSize: 14.sp,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _dropdown({
    required String value,
    required Iterable<String> items,
    required String Function(String) labelOf,
    required ValueChanged<String> onChanged,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(18.r),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          dropdownColor: AppColors.surfaceHigh,
          value: value,
          isExpanded: true,
          style: const TextStyle(color: Colors.white),
          items: [
            for (final e in items)
              DropdownMenuItem(value: e, child: Text(labelOf(e))),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        ),
      ),
    );
  }

  Widget _genderButton(String value) {
    final isSelected = gender == value;

    return Expanded(
      child: Semantics(
        button: true,
        selected: isSelected,
        inMutuallyExclusiveGroup: true,
        child: GestureDetector(
          onTap: () {
            setState(() {
              gender = value;
            });
          },
          child: Container(
            padding: EdgeInsets.symmetric(vertical: 14.h, horizontal: 6.w),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary
                  : Colors.white.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(18.r),
            ),
            child: Center(
              child: Text(
                genderLabel(context.l10n, value),
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: isSelected ? Colors.black : Colors.white,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
