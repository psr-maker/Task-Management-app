import 'package:flutter/material.dart';
import 'package:staff_work_track/core/responsive/web_shell_controller.dart';
import 'package:staff_work_track/core/theme/web_theme.dart';

class AppMenuDrawer extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final List<WebMenuItem> items;

  const AppMenuDrawer({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    final grouped = <String, List<WebMenuItem>>{};
    for (final item in items) {
      final key = item.group.trim().isEmpty ? 'Menu' : item.group;
      grouped.putIfAbsent(key, () => []).add(item);
    }
    final green =
        Theme.of(context).appBarTheme.backgroundColor ??
        Theme.of(context).primaryColor;
    final iconColor = Theme.of(context).brightness == Brightness.dark
        ? Colors.white
        : green;

    return Drawer(
      backgroundColor: WebTheme.canvasOf(context),
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 22),
            decoration: BoxDecoration(
              color: green,
              borderRadius: const BorderRadius.only(
                bottomRight: Radius.circular(28),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(icon, color: green, size: 26),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: _DrawerGroups(grouped: grouped, iconColor: iconColor),
          ),
        ],
      ),
    );
  }
}

class _DrawerGroups extends StatefulWidget {
  final Map<String, List<WebMenuItem>> grouped;
  final Color iconColor;

  const _DrawerGroups({required this.grouped, required this.iconColor});

  @override
  State<_DrawerGroups> createState() => _DrawerGroupsState();
}

class _DrawerGroupsState extends State<_DrawerGroups> {
  String? _openGroup;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 20),
      children: [
        for (final entry in widget.grouped.entries) ...[
          Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => setState(() {
                _openGroup = _openGroup == entry.key ? null : entry.key;
              }),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.key.toUpperCase(),
                        style: TextStyle(
                          color: WebTheme.mutedOf(context),
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                    Icon(
                      _openGroup == entry.key
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 18,
                      color: WebTheme.mutedOf(context),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (_openGroup == entry.key)
            for (final item in entry.value)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Material(
                  color: item.selected
                      ? WebTheme.brand
                      : WebTheme.surfaceOf(context),
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.pop(context);
                      item.onTap();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: item.selected
                                  ? Colors.white
                                  : WebTheme.brandSoftOf(context),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              item.icon,
                              size: 18,
                              color: item.selected
                                  ? WebTheme.brand
                                  : widget.iconColor,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              item.label,
                              style: TextStyle(
                                color: item.selected
                                    ? Colors.white
                                    : WebTheme.inkOf(context),
                                fontSize: 14,
                                fontWeight: item.selected
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                          ),
                          Icon(
                            Icons.chevron_right,
                            size: 18,
                            color: item.selected
                                ? Colors.white
                                : WebTheme.mutedOf(context),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
        ],
      ],
    );
  }
}
