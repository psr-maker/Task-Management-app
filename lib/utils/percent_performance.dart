import 'package:flutter/material.dart';

/// Helpers for the "Percent" performance type (task and goal).
///
/// Incline: achieved >= target is Positive, below is Negative.
/// Decline: achieved <= target is Positive, above is Negative.
class PercentPerformance {
  PercentPerformance._();

  static const String incline = 'Incline';
  static const String decline = 'Decline';

  static bool isPercentType(dynamic type) =>
      (type ?? '').toString().trim().toLowerCase() == 'percent';

  static double? toDouble(dynamic v) {
    if (v == null) return null;
    if (v is num) return v.toDouble();
    return double.tryParse(v.toString());
  }

  /// Text shown to users for a performance type (stored value stays "Percent").
  static String typeLabel(dynamic type) {
    final text = (type ?? '').toString().trim();
    if (isPercentType(text)) return 'Percentage %';
    return text.isEmpty ? 'Default' : text;
  }

  static bool isDecline(dynamic direction) {
    final text = (direction ?? '').toString().trim().toLowerCase();
    return text == 'decline' || text == 'decrease';
  }

  static bool isDecrease(dynamic direction) => isDecline(direction);

  /// Points for a Percentage goal or task.
  ///
  /// Incline: normalScore * achieved / target.
  /// Decline: normalScore * target / achieved.
  /// Returns null when the target is missing or not positive.
  static double? points({
    required dynamic direction,
    required double? target,
    required double? achieved,
    required double normalScore,
  }) {
    if (target == null || achieved == null || target <= 0) return null;
    if (isDecrease(direction)) {
      if (achieved <= 0) return double.infinity;
      return normalScore * target / achieved;
    }
    if (achieved < 0) return 0;
    return normalScore * achieved / target;
  }

  /// Returns "positive", "negative" or null when it cannot be judged.
  static String? result({
    required dynamic direction,
    required double? target,
    required double? achieved,
  }) {
    if (target == null || achieved == null) return null;
    if (isDecrease(direction)) {
      return achieved <= target ? 'positive' : 'negative';
    }
    return achieved >= target ? 'positive' : 'negative';
  }

  static String format(double? value) {
    if (value == null) return '-';
    final text = value == value.roundToDouble()
        ? value.toStringAsFixed(0)
        : value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
    return '$text%';
  }

  /// "Incline to 12%" / "Decline to 5%"
  static String targetLabel(dynamic direction, double? target) {
    final dir = isDecrease(direction) ? decline : incline;
    return '$dir target ${format(target)}';
  }

  /// Decline goals read as Within target / Loss: staying at or below the
  /// target is good, going above it is a loss for the company.
  static String resultLabel(String? result, {dynamic direction}) {
    final decrease = isDecrease(direction);
    switch (result) {
      case 'positive':
        return decrease ? 'Within target' : 'Positive';
      case 'negative':
        return decrease ? 'Loss' : 'Negative';
      default:
        return '';
    }
  }

  static Color resultColor(String? result) {
    return result == 'positive'
        ? const Color(0xFF1B7A3A)
        : const Color(0xFFB91C1C);
  }

  /// Reads percent info from a task or goal payload map.
  static ({
    bool isPercent,
    double? target,
    String? direction,
    double? achieved,
    String? result,
  }) read(Map<dynamic, dynamic> map) {
    final type = map['performanceType'] ?? map['PerformanceType'];
    final target = toDouble(map['targetPercent'] ?? map['TargetPercent']);
    final direction =
        (map['percentDirection'] ?? map['PercentDirection'])?.toString();
    final achieved =
        toDouble(map['achievedPercent'] ?? map['AchievedPercent']);
    final isPercent = isPercentType(type) || target != null;
    final apiResult =
        (map['percentResult'] ?? map['PercentResult'])?.toString();
    return (
      isPercent: isPercent,
      target: target,
      direction: direction,
      achieved: achieved,
      result: apiResult ??
          result(direction: direction, target: target, achieved: achieved),
    );
  }
}

/// Small Positive / Negative chip.
class PercentResultChip extends StatelessWidget {
  final String? result;
  final dynamic direction;
  const PercentResultChip({super.key, required this.result, this.direction});

  @override
  Widget build(BuildContext context) {
    if (result == null) return const SizedBox.shrink();
    final color = PercentPerformance.resultColor(result);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        PercentPerformance.resultLabel(result, direction: direction),
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

/// Dialog asking for the achieved percentage when completing a Percent task.
Future<double?> showAchievedPercentDialog(
  BuildContext context, {
  required double target,
  required String? direction,
}) {
  return showDialog<double>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    builder: (_) => _AchievedPercentDialog(
      target: target,
      direction: direction,
    ),
  );
}

class _AchievedPercentDialog extends StatefulWidget {
  final double target;
  final String? direction;
  const _AchievedPercentDialog({required this.target, required this.direction});

  @override
  State<_AchievedPercentDialog> createState() => _AchievedPercentDialogState();
}

class _AchievedPercentDialogState extends State<_AchievedPercentDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entered = double.tryParse(_controller.text.trim());
    final result = PercentPerformance.result(
      direction: widget.direction,
      target: widget.target,
      achieved: entered,
    );
    return AlertDialog(
      title: const Text('Achieved percentage'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${PercentPerformance.targetLabel(widget.direction, widget.target)}. '
              '${PercentPerformance.isDecrease(widget.direction) ? 'Enter the percentage you achieved. Above the target is a loss.' : 'Enter the percentage you achieved.'}',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) => setState(() => _error = null),
              decoration: const InputDecoration(
                labelText: 'Achieved %',
                suffixText: '%',
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
            if (result != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  Text(
                    'Achieved ${PercentPerformance.format(entered)}  ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  PercentResultChip(result: result, direction: widget.direction),
                ],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Colors.red)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () {
            final value = double.tryParse(_controller.text.trim());
            if (value == null || value < 0 || value > 100000) {
              setState(() => _error = 'Enter an achieved percentage of 0 or more');
              return;
            }
            Navigator.pop(context, value);
          },
          child: const Text('Save'),
        ),
      ],
    );
  }
}
