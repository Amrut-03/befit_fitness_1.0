part of 'ai_insights_bloc.dart';

abstract class AIInsightsState {}

class AIInsightsInitial extends AIInsightsState {}

/// Nothing was sent: the user hasn't turned cloud AI on.
class AIInsightsConsentRequired extends AIInsightsState {}

class AIInsightsLoading extends AIInsightsState {}

class AIInsightsLoaded extends AIInsightsState {
  final List<AIInsightEntity> insights;

  AIInsightsLoaded(this.insights);
}

class AIInsightsError extends AIInsightsState {
  final String message;
  final bool offline;

  AIInsightsError(this.message, {this.offline = false});
}
