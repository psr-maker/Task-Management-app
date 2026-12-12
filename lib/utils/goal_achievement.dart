import 'package:flutter/material.dart';
import 'package:staff_work_track/utils/goal_quantity.dart';
import 'package:staff_work_track/utils/percent_performance.dart';

/// How well a goal's target was met (separate from "Tasks completed").
///
/// Only goals with a Qty or Percent target have an achievement.
/// Default goals return null, so nothing misleading is shown.
class GoalAchievement {
  /// "qty" or "percent".
  final String kind;

  /// "exceeded", "met" or "missed". Null while there is nothing to judge.
  final String? result;

  /// Achievement as a percent of target. Not capped at 100.
  /// Null for a Decrease goal that beat its target (see [betterBy]).
  final double? percent;

  /// Decrease goals only: how many points better than the target.
  final double? betterBy;

  /// Decrease goals only: how many points above the target (a loss).
  final double? overBy;

  /// True for a Decrease percent goal (lower is better).
  final bool isDecrease;

  const GoalAchievement({
    required this.kind,
    required this.result,
    this.percent,
    this.betterBy,
    this.overBy,
    this.isDecrease = false,
  });

  String get resultLabel {
    switch (result) {
      case 'exceeded':
        return isDecrease ? 'Better than target' : 'Exceeded';
      case 'met':
        return 'Target met';
      case 'missed':
        return isDecrease ? 'Loss' : 'Target missed';
      default:
        return '';
    }
  }

  Color get resultColor {
    switch (result) {
      case 'exceeded':
        return const Color(0xFF1B7A3A);
      case 'met':
        return const Color(0xFF1B7A3A);
      case 'missed':
        return const Color(0xFFB91C1C);
      default:
        return Colors.grey;
    }
  }
}

/// Percent-type achievement from target, direction and achieved %.
GoalAchievement percentAchievement({
  required String? direction,
  required double target,
  required double? achieved,
}) {
  if (achieved == null) {
    return const GoalAchievement(kind: 'percent', result: null);
  }
  if (PercentPerformance.isDecrease(direction)) {
    if (achieved < target) {
      return GoalAchievement(
        kind: 'percent',
        result: 'exceeded',
        betterBy: target - achieved,
        isDecrease: true,
      );
    }
    if (achieved == target) {
      return const GoalAchievement(
        kind: 'percent',
        result: 'met',
        isDecrease: true,
      );
    }
    return GoalAchievement(
      kind: 'percent',
      result: 'missed',
      percent: achieved <= 0 ? 0 : target / achieved * 100,
      overBy: achieved - target,
      isDecrease: true,
    );
  }
  final percent = target <= 0 ? 100.0 : achieved / target * 100;
  return GoalAchievement(
    kind: 'percent',
    result: achieved > target
        ? 'exceeded'
        : achieved == target
            ? 'met'
            : 'missed',
    percent: percent,
  );
}

/// Achievement for a goal (monthly or yearly). Null for Default goals.
GoalAchievement? goalAchievement(
  Map goal, {
  Iterable<Map>? months,
  Iterable? tasks,
  bool preferMonthTotals = false,
}) {
  final quantity = goalQuantityView(
    goal,
    months: months,
    tasks: tasks,
    preferMonthTotals: preferMonthTotals,
  );
  if (quantity != null) {
    return GoalAchievement(
      kind: 'qty',
      result: quantity.done > quantity.target
          ? 'exceeded'
          : quantity.done == quantity.target
              ? 'met'
              : 'missed',
      percent: quantity.percent.toDouble(),
    );
  }

  final info = PercentPerformance.read(goal);
  if (!info.isPercent || info.target == null) return null;

  var achieved = info.achieved;
  if (achieved == null && months != null) {
    final values = months
        .map((m) => PercentPerformance.read(m).achieved)
        .whereType<double>()
        .toList();
    if (values.isNotEmpty) {
      achieved = values.reduce((a, b) => a + b);
    }
  }
  return percentAchievement(
    direction: info.direction,
    target: info.target!,
    achieved: achieved,
  );
}

/// Short text for the achievement percent, e.g. "120% ↑" or "1 point better".
String achievementText(GoalAchievement a) {
  if (a.overBy != null) {
    final value = a.overBy!;
    final text = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
    return '$text  over (loss)';
  }
  if (a.betterBy != null) {
    final value = a.betterBy!;
    final text = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
    return '$text ${value == 1 ? 'point' : 'points'} better';
  }
  final p = a.percent;
  if (p == null) return '-';
  final rounded = p.round();
  return rounded > 100 ? '$rounded% ↑' : '$rounded%';
}

/// Small coloured chip: "Exceeded", "Target met" or "Target missed".
class AchievementChip extends StatelessWidget {
  final GoalAchievement achievement;
  const AchievementChip({super.key, required this.achievement});

  @override
  Widget build(BuildContext context) {
    if (achievement.result == null) return const SizedBox.shrink();
    final color = achievement.resultColor;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        achievement.resultLabel,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}
