import 'package:flutter/material.dart';
import 'package:staff_work_track/core/theme/web_theme.dart';

class CustomTextField extends StatelessWidget {
  final TextEditingController controller;
  final bool isEmail;
  final TextInputType? keyboardType;

  const CustomTextField({
    super.key,
    required this.controller,
    this.isEmail = false,
    this.keyboardType,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context); // get current theme

    return TextField(
      controller: controller,
      style: Theme.of(context).textTheme.headlineSmall,
      keyboardType:
          keyboardType ??
          (isEmail ? TextInputType.emailAddress : TextInputType.text),
      decoration: InputDecoration(
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.colorScheme.primary, width: 2),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: theme.colorScheme.primary, width: 1.5),
        ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 10,
          horizontal: 10,
        ),
      ),
    );
  }
}

class CustomFormWidgets {
  /// Colour of the values typed or chosen in form fields: black, or the
  /// theme ink in dark mode so it stays readable.
  static Color dataColor(BuildContext context) =>
      WebTheme.isDark(context) ? WebTheme.inkOf(context) : Colors.black;

  static const double _fieldFont = 13;
  static const EdgeInsets _fieldPadding =
      EdgeInsets.symmetric(vertical: 9, horizontal: 12);

  // ---------- Label ----------
  static Widget label(BuildContext context, String text) {
    return Text(text, style: Theme.of(context).textTheme.headlineLarge);
  }

  // ---------- Text Field ----------
  static Widget textField(
    BuildContext context,
    TextEditingController controller, {
    String? hint,
    int maxLines = 5,
    TextInputType? keyboardType,
  }) {
    return TextField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType ?? TextInputType.text,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: Theme.of(context).textTheme.headlineSmall?.copyWith(fontSize: _fieldFont),
        isDense: true,
        contentPadding: _fieldPadding,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color.fromARGB(255, 25, 77, 38)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color.fromARGB(255, 25, 77, 38)),
        ),
      ),
      style: TextStyle(
        fontSize: _fieldFont,
        fontWeight: FontWeight.w600,
        color: dataColor(context),
      ),
    );
  }

  /// Readable text for the performance type values sent to the API.
  static const Map<String, String> performanceLabels = {
    "Default": "Default - completion only",
    "Qty": "Qty - target quantity",
    "Percent": "Percentage % - target percentage",
  };

  /// Colour used by the priority chips.
  static const Map<String, Color> priorityColors = {
    "Normal": Color(0xFF1B7A3A),
    "Medium": Color(0xFFB45309),
    "High": Color(0xFFB91C1C),
  };

  // ---------- Chip choice (Normal / Medium / High, Increase / Decrease) ----------
  static Widget choiceChips({
    required BuildContext context,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    Map<String, Color>? colors,
    Map<String, String>? labels,
  }) {
    final accent = WebTheme.brandOf(context);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final item in items)
          Builder(
            builder: (context) {
              final selected = item == value;
              final color = colors?[item] ?? accent;
              return Material(
                color: selected ? color : WebTheme.surfaceOf(context),
                borderRadius: BorderRadius.circular(20),
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => onChanged(item),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: selected
                            ? color
                            : color.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      labels?[item] ?? item,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: selected ? Colors.white : color,
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
      ],
    );
  }

  // ---------- Dropdown ----------
  static Widget dropdown({
    required BuildContext context,
    required String? value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    String hint = "Select",
    Map<String, String>? labels,
    bool chips = false,
    Map<String, Color>? colors,
  }) {
    if (chips) {
      return choiceChips(
        context: context,
        value: value,
        items: items,
        onChanged: onChanged,
        colors: colors ?? (items.contains("High") ? priorityColors : null),
        labels: labels,
      );
    }
    final ink = WebTheme.inkOf(context);
    final accent = WebTheme.brandOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
      decoration: BoxDecoration(
        color: WebTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: items.contains(value) ? value : null,
          hint: Text(
            hint,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: WebTheme.mutedOf(context),
            ),
          ),
          isExpanded: true,
          dropdownColor: WebTheme.surfaceOf(context),
          iconEnabledColor: accent,
          style: TextStyle(
            fontSize: _fieldFont,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
          selectedItemBuilder: (context) {
            return items.map((item) {
              return Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  labels?[item] ?? item,
                  style: TextStyle(
                    fontSize: _fieldFont,
                    fontWeight: FontWeight.w600,
                    color: dataColor(context),
                  ),
                ),
              );
            }).toList();
          },
          items: items
              .map(
                (item) => DropdownMenuItem(
                  value: item,
                  child: Text(
                    labels?[item] ?? item,
                    style: TextStyle(
                      fontSize: _fieldFont,
                      fontWeight: FontWeight.w600,
                      color: dataColor(context),
                    ),
                  ),
                ),
              )
              .toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }

  // ---------- Date Field ----------
  static Widget dateField({
    required TextEditingController controller,
    VoidCallback? onTap,
    bool enabled = true,
  }) {
    return Builder(builder: (context) => TextField(
      controller: controller,
      readOnly: true,
      enabled: enabled,
      onTap: enabled ? onTap : null,
      decoration: InputDecoration(
        suffixIcon: Icon(
          Icons.calendar_today,
          color: enabled ? const Color.fromARGB(255, 25, 77, 38) : Colors.grey,
          size: 15,
        ),
        isDense: true,
        contentPadding: _fieldPadding,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color.fromARGB(255, 25, 77, 38)),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade400),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color.fromARGB(255, 25, 77, 38)),
        ),
      ),
      style: TextStyle(
        fontSize: _fieldFont,
        fontWeight: FontWeight.w600,
        color: enabled ? dataColor(context) : dataColor(context).withValues(alpha: 0.65),
      ),
    ));
  }

  static Widget timeField({
    required TextEditingController controller,
    VoidCallback? onTap,
    bool enabled = true,
  }) {
    return Builder(builder: (context) => TextField(
      controller: controller,
      readOnly: true,
      enabled: enabled,
      onTap: enabled ? onTap : null,
      decoration: InputDecoration(
        suffixIcon: Icon(
          Icons.access_time,
          color: enabled ? const Color.fromARGB(255, 25, 77, 38) : Colors.grey,
          size: 18,
        ),
        isDense: true,
        contentPadding: _fieldPadding,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color.fromARGB(255, 25, 77, 38)),
        ),
        disabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.grey.shade400),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color.fromARGB(255, 25, 77, 38)),
        ),
      ),
      style: TextStyle(
        fontSize: _fieldFont,
        fontWeight: FontWeight.w600,
        color: enabled ? dataColor(context) : dataColor(context).withValues(alpha: 0.65),
      ),
    ));
  }
}
