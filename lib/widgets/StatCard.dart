import 'package:flutter/material.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:provider/provider.dart';
import 'package:staff_work_track/core/constant/division_config.dart';
import 'package:staff_work_track/core/providers/data_refresh_provider.dart';
import 'package:staff_work_track/core/responsive/app_layout.dart';
import 'package:staff_work_track/core/theme/web_theme.dart';
import 'package:staff_work_track/core/widgets/form_popup.dart';
import 'package:staff_work_track/core/widgets/msgsnackbar.dart';
import 'package:staff_work_track/screen/admin/Navigation/my%20work/Task%20status%20tab/admintask_list.dart';
import 'package:staff_work_track/screen/super%20admin/Navigation/Task/edit_goal.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/services/superadmin_service.dart';
import 'package:staff_work_track/utils/app_helper.dart';
import 'package:staff_work_track/utils/goal_assignment.dart';
import 'package:staff_work_track/utils/goal_quantity.dart';
import 'package:staff_work_track/utils/goal_task_enrich.dart';
import 'package:staff_work_track/utils/percent_performance.dart';
import 'package:staff_work_track/utils/goal_achievement.dart';
import 'package:staff_work_track/utils/overdue.dart';
import 'package:staff_work_track/utils/enum.dart';
import 'package:staff_work_track/services/admin_service.dart';
import 'package:staff_work_track/utils/TaskUtils.dart';
import 'package:staff_work_track/utils/jwt_helper.dart';
import 'package:staff_work_track/screen/admin/Navigation/my work/Task status tab/yearly_monthly_goals.dart';

List<Map> taskAssignees(Map task) {
  final raw = task["assignedTo"] ??
      task["AssignedTo"] ??
      task["members"] ??
      task["Members"] ??
      task["assignedMembers"] ??
      task["assignedUsers"] ??
      task["AssignedUsers"];
  if (raw is! List) return const [];
  return raw.whereType<Map>().toList();
}

bool _missingMemberName(String name) {
  final text = name.trim().toLowerCase();
  return text.isEmpty || text == "null" || text == "n/a";
}

String memberUserId(Map user) {
  final nested = user["user"] ?? user["User"];
  final source = nested is Map ? nested : user;
  final raw = (source["userId"] ??
          source["UserId"] ??
          source["id"] ??
          source["Id"] ??
          "")
      .toString()
      .trim();
  if (raw.contains("-")) return raw.split("-").first.trim();
  return raw;
}

String? memberDisplayName(Map user) {
  final nested = user["user"] ?? user["User"];
  final source = nested is Map ? nested : user;
  final name = (source["name"] ??
          source["Name"] ??
          source["staffName"] ??
          source["StaffName"] ??
          source["userName"] ??
          source["UserName"] ??
          source["fullName"] ??
          source["FullName"] ??
          "")
      .toString()
      .trim();
  if (!_missingMemberName(name)) return name;

  final raw = (source["userId"] ?? source["UserId"] ?? "").toString().trim();
  if (raw.contains("-")) {
    final extracted = AppHelpers.extractName(raw).trim();
    if (!_missingMemberName(extracted)) return extracted;
  }
  return null;
}

String taskMemberLabel(Map task) {
  final names = <String>[];
  for (final user in taskAssignees(task)) {
    final name = memberDisplayName(user);
    if (name != null) names.add(name);
  }
  if (names.length == 1) return names.first;
  if (names.length > 1) return names.join(", ");

  final total = task["totalMembers"] ?? task["TotalMembers"];
  final count = total is num ? total.round() : int.tryParse("${total ?? ""}");
  if (count != null && count > 0) return "$count Members";
  return "No members";
}

class SmallStatCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  const SmallStatCard({
    super.key,
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.onTap,
  });

  Widget _tappable(Widget child) {
    if (onTap == null) return child;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (AppLayout.isMobile(context)) {
      return _tappable(Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(14),
          color: color.withAlpha(25),
          border: Border.all(color: color.withAlpha(70), width: 1),
        ),
        child: Padding(
          padding: const EdgeInsets.all(5),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: color),
              const SizedBox(height: 5),
              Text(value, style: Theme.of(context).textTheme.labelSmall),
              const SizedBox(height: 8),
              Text(title, style: Theme.of(context).textTheme.labelSmall),
            ],
          ),
        ),
      ));
    }

    return _tappable(Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: WebTheme.card(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: color, size: 18),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w700,
              color: WebTheme.inkOf(context),
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: WebTheme.mutedOf(context),
            ),
          ),
        ],
      ),
    ));
  }
}

class TaskCard extends StatelessWidget {
  final Map<String, dynamic> task;
  final Color statusColor;
  final Color priorityColor;
  final VoidCallback onTap;
  final String Function(String?) formatDate;

  const TaskCard({
    super.key,
    required this.task,
    required this.statusColor,
    required this.priorityColor,
    required this.onTap,
    required this.formatDate,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context); // Get current theme

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: theme.cardTheme.color, // <-- uses theme card color
          borderRadius: theme.cardTheme.shape is RoundedRectangleBorder
              ? (theme.cardTheme.shape as RoundedRectangleBorder).borderRadius
              : BorderRadius.circular(14),
          border: Border.all(color: theme.colorScheme.secondary, width: 1.2),
        ),
        child: Row(
          children: [
            // Status indicator
            Container(
              width: 4,
              height: 55,
              decoration: BoxDecoration(
                color: statusColor,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(width: 12),

            // Task info
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    task["task"] ?? "",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.headlineLarge,
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(Icons.group),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          taskMemberLabel(task),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    "Due: ${formatDate(task["dueDate"])}",
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ],
              ),
            ),

            // Right section
            Flexible(
              flex: 2,
              child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 120),
              child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: priorityColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        task["priority"] ?? "",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: priorityColor,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    task["status"] ?? "",
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: statusColor,
                      fontSize: 11,
                    ),
                  ),
                ),
              ],
            ),
            ),
            ),
          ],
        ),
      ),
    );
  }
}

class Taskstatus extends StatefulWidget {
  final Map<String, dynamic> task;
  final VoidCallback onTap;
  final Future<void> Function(Map<String, dynamic> task)? onStatusSaved;
  final VoidCallback? onTaskDataUpdated;

  const Taskstatus({
    super.key,
    required this.task,
    required this.onTap,
    this.onStatusSaved,
    this.onTaskDataUpdated,
  });

  @override
  State<Taskstatus> createState() => _TaskCardState();
}

class _TaskCardState extends State<Taskstatus> {
  late TaskStatus selectedStatus;
  bool isUpdating = false;
  bool _canEditStatus = false;
  bool _permissionChecked = false;
  bool _quantityFetchStarted = false;
  int? _userId;

  bool get isCompleted => selectedStatus == TaskStatus.completed;

  bool get _allowSubtasks =>
      widget.task['allowSubtasks'] == true ||
      widget.task['AllowSubtasks'] == true;

  bool get _canCompleteMain {
    final raw = widget.task['canCompleteMain'];
    if (raw == false) return false;
    if (!_allowSubtasks) return true;
    final total = int.tryParse('${widget.task['subtasksTotal'] ?? 0}') ?? 0;
    final done = int.tryParse('${widget.task['subtasksCompleted'] ?? 0}') ?? 0;
    // No subtasks yet: main task can be completed directly.
    return done == total;
  }

  void _notifyGoalRefresh() {
    try {
      final refresh = context.read<DataRefreshNotifier>();
      refresh.refreshTasks();
      refresh.refreshGoals();
    } catch (_) {}
  }

  static const _assignedQtyKeys = [
    "quantity",
    "Quantity",
    "qty",
    "Qty",
    "taskQuantity",
    "TaskQuantity",
  ];

  static const _completedQtyKeys = [
    "completedQuantity",
    "CompletedQuantity",
    "achievedQuantity",
    "AchievedQuantity",
  ];

  void _setStateIfMounted(VoidCallback fn) {
    if (!mounted) return;
    setState(fn);
  }

  @override
  void initState() {
    super.initState();
    selectedStatus = TaskUtils.parseStatus(
      widget.task["status"]!.toString().trim(),
    );
    _loadUserId();
    _loadQuantitySplits();
    _checkPermissions();
    _ensureCompletedQuantity();
  }

  /// Tasks listed inside a goal come with fewer fields than the main task
  /// list, so fill in the performance fields the card needs. Percent values
  /// are always refreshed so a completed task shows its saved result.
  void _fillPerformanceFields(Map details) {
    for (final key in const ['performanceType', 'quantity']) {
      if (widget.task[key] == null && details[key] != null) {
        widget.task[key] = details[key];
      }
    }
    for (final key in const [
      'targetPercent',
      'percentDirection',
      'achievedPercent',
      'percentResult',
    ]) {
      if (details.containsKey(key)) widget.task[key] = details[key];
    }
  }

  Future<void> _loadQuantitySplits() async {
    if (widget.task["quantitySplits"] is List ||
        widget.task["QuantitySplits"] is List) {
      return;
    }
    final code =
        (widget.task["taskCode"] ?? widget.task["TaskCode"])?.toString() ?? "";
    if (code.isEmpty) return;
    try {
      final details = _asTaskMap(await SuperAdminService.getTaskByCode(code));
      final splits = details["quantitySplits"] ?? details["QuantitySplits"];
      if (splits is List) widget.task["quantitySplits"] = splits;
      final people = details["assignedTo"] ?? details["AssignedTo"];
      if (people is List) widget.task["assignedTo"] = people;
      final done = readGoalInt(details, _completedQtyKeys);
      if (done != null) widget.task["completedQuantity"] = done;
      _fillPerformanceFields(details);
      if (details.containsKey('allowSubtasks')) {
        widget.task['allowSubtasks'] = details['allowSubtasks'] == true;
      }
      if (details.containsKey('canCompleteMain')) {
        widget.task['canCompleteMain'] = details['canCompleteMain'] != false;
      }
      if (details['subtasksTotal'] != null) {
        widget.task['subtasksTotal'] = details['subtasksTotal'];
      }
      if (details['subtasksCompleted'] != null) {
        widget.task['subtasksCompleted'] = details['subtasksCompleted'];
      }
      _applyStoredStatus(details);
      if (mounted) setState(() {});
      widget.onTaskDataUpdated?.call();
    } catch (e) {
      debugPrint("Quantity split load failed: $e");
    }
  }

  Future<void> _loadUserId() async {
    final token = await AuthService.getToken();
    if (!mounted || token == null) return;
    final id = int.tryParse(JwtHelper.getuid(token) ?? "");
    if (id == null) return;
    setState(() {
      _userId = id;
      _applyStoredStatus(widget.task);
    });
  }

  void _applyStoredStatus(Map source) {
    final status = source["status"] ?? source["Status"];
    if (status != null && status.toString().trim().isNotEmpty) {
      widget.task["status"] = status.toString();
    }
    final userId = _userId;
    final stored = userId == null
        ? (widget.task["status"] ?? "").toString()
        : viewerTaskStatus(widget.task, userId);
    if (stored.trim().isEmpty) return;
    selectedStatus = TaskUtils.parseStatus(stored);
  }

  int get _myQuantity {
    final userId = _userId;
    if (userId != null) {
      final share = memberShareQuantity(widget.task, userId);
      if (share != null && share > 0) return share;
    }
    return taskAssignedQty(widget.task);
  }

  int get _myCompleted {
    final userId = _userId;
    if (userId != null) {
      final share = memberShareCompleted(widget.task, userId);
      if (share != null) return share;
    }
    return taskAchievedQty(widget.task);
  }

  String get _memberLabel {
    final userId = _userId;
    if (userId == null) return taskMemberLabel(widget.task);
    final ids = quantityShareMemberIds(widget.task, userId);
    if (ids == null || ids.isEmpty) return taskMemberLabel(widget.task);
    final names = <String>[];
    for (final user in taskAssignees(widget.task)) {
      final id = int.tryParse(memberUserId(user));
      if (id == null || !ids.contains(id)) continue;
      final name = memberDisplayName(user);
      if (name != null) names.add(name);
    }
    if (names.isEmpty) return taskMemberLabel(widget.task);
    return names.join(", ");
  }

  Future<void> _checkPermissions() async {
    try {
      final token = await AuthService.getToken();
      if (!mounted) return;
      if (token == null) {
        _setStateIfMounted(() {
          _canEditStatus = false;
          _permissionChecked = true;
        });
        return;
      }

      final loginUserId = JwtHelper.getuid(token)?.toString().trim();
      final userRole = JwtHelper.getRole(token)?.trim();
      final userDepartment = JwtHelper.getDepartment(
        token,
      )?.toLowerCase().trim();
      await SuperAdminService.ensureRolesLoaded();

      if (AppRoles.isConsultant(userRole)) {
        _setStateIfMounted(() {
          _canEditStatus = false;
          _permissionChecked = true;
        });
        return;
      }

      if (loginUserId == null || userRole == null) {
        _setStateIfMounted(() {
          _canEditStatus = false;
          _permissionChecked = true;
        });
        return;
      }

      final assignedTo = taskAssignees(widget.task);
      if (assignedTo.isEmpty) {
        _setStateIfMounted(() {
          _canEditStatus = false;
          _permissionChecked = true;
        });
        return;
      }

      if (AppRoles.isDirector(userRole)) {
        _setStateIfMounted(() {
          _canEditStatus = true;
          _permissionChecked = true;
        });
        return;
      }

      // Check if login user is in the assigned list
      bool isAssignedToUser = false;
      for (final staff in assignedTo) {
        final staffUserId = memberUserId(staff);
        if (staffUserId == loginUserId) {
          isAssignedToUser = true;
          break;
        }
      }

      if (!AppRoles.isManager(userRole)) {
        _setStateIfMounted(() {
          _canEditStatus = isAssignedToUser;
          _permissionChecked = true;
        });
        return;
      }

      // Managers: can edit if assigned to them OR if staff are in their department
      if (isAssignedToUser) {
        _setStateIfMounted(() {
          _canEditStatus = true;
          _permissionChecked = true;
        });
        return;
      }

      if (userDepartment == null) {
        _setStateIfMounted(() {
          _canEditStatus = false;
          _permissionChecked = true;
        });
        return;
      }

      // Check if at least one staff member is in the manager's department
      bool hasStaffInDepartment = false;
      for (final staff in assignedTo) {
        final staffDept =
            (staff["department"] ?? staff["Department"])?.toString().toLowerCase().trim();
        if (staffDept == userDepartment) {
          hasStaffInDepartment = true;
          break;
        }
      }

      _setStateIfMounted(() {
        _canEditStatus = hasStaffInDepartment;
        _permissionChecked = true;
      });
    } catch (e) {
      debugPrint("Permission check error: $e");
      _setStateIfMounted(() {
        _canEditStatus = false;
        _permissionChecked = true;
      });
    }
  }

  void _writeViewerStatus(TaskStatus value) {
    final api = TaskUtils.apiStatus(value);
    widget.task["status"] = api;
    widget.task["userStatus"] = api;
    final userId = _userId;
    final people = widget.task["assignedTo"] ?? widget.task["AssignedTo"];
    if (userId == null || people is! List) return;
    for (final person in people) {
      if (person is! Map) continue;
      final id = int.tryParse("${person["userId"] ?? person["UserId"]}");
      if (id != userId) continue;
      person["userStatus"] = api;
      person["UserStatus"] = api;
    }
  }

  @override
  void didUpdateWidget(covariant Taskstatus oldWidget) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.task["status"] != widget.task["status"]) {
      selectedStatus = TaskUtils.parseStatus(
        widget.task["status"]!.toString().trim(),
      );
      if (isCompleted) {
        _quantityFetchStarted = false;
        _ensureCompletedQuantity();
      }
    }
    final oldCode = oldWidget.task["taskCode"] ?? oldWidget.task["TaskCode"];
    final newCode = widget.task["taskCode"] ?? widget.task["TaskCode"];
    if (oldCode != newCode) {
      _quantityFetchStarted = false;
      _ensureCompletedQuantity();
    }
  }

  bool _mapHasKey(Map task, List<String> keys) {
    for (final key in keys) {
      if (task.containsKey(key) && task[key] != null) return true;
    }
    return false;
  }

  bool get _taskIsPercent => PercentPerformance.read(widget.task).isPercent;

  bool get _taskOverdue => isOverdueItem(
        widget.task,
        statusOverride: isCompleted ? "completed" : "open",
      );

  bool get _taskMeasuresQuantity {
    final type = (widget.task["performanceType"] ??
            widget.task["PerformanceType"] ??
            "")
        .toString()
        .toLowerCase()
        .trim();
    if (type == "qty" || type == "quantity") return true;
    if (type.isNotEmpty) return false;
    return taskAssignedQty(widget.task) > 0 ||
        !_mapHasKey(widget.task, _assignedQtyKeys);
  }

  Future<void> _ensureCompletedQuantity() async {
    if (!isCompleted || _quantityFetchStarted || !_taskMeasuresQuantity) return;
    final hasTarget = _mapHasKey(widget.task, _assignedQtyKeys);
    final hasDone = _mapHasKey(widget.task, _completedQtyKeys);
    if (hasTarget && taskAssignedQty(widget.task) <= 0) return;
    if (hasTarget && hasDone) return;

    _quantityFetchStarted = true;
    await _loadAssignedQuantity(includeCompleted: true);
    _setStateIfMounted(() {});
    widget.onTaskDataUpdated?.call();
  }

  Map<String, dynamic> _asTaskMap(Map raw) {
    for (final key in ["task", "data", "result"]) {
      final nested = raw[key];
      if (nested is Map) return Map<String, dynamic>.from(nested);
    }
    return Map<String, dynamic>.from(raw);
  }

  Future<int> _loadAssignedQuantity({bool includeCompleted = false}) async {
    final current = taskAssignedQty(widget.task);
    final needsCompleted =
        includeCompleted && !_mapHasKey(widget.task, _completedQtyKeys);
    if (current > 0 && !needsCompleted) return current;

    final code =
        (widget.task["taskCode"] ?? widget.task["TaskCode"])?.toString() ?? "";
    if (code.isEmpty) return current;

    try {
      final details = _asTaskMap(await SuperAdminService.getTaskByCode(code));
      final assigned = readGoalInt(details, _assignedQtyKeys);
      if (assigned != null && assigned > 0) {
        widget.task["quantity"] = assigned;
      }
      final type = details["performanceType"] ?? details["PerformanceType"];
      if (type != null) widget.task["performanceType"] = type;
      _fillPerformanceFields(details);
      final achieved = readGoalInt(details, _completedQtyKeys);
      if (achieved != null) {
        widget.task["completedQuantity"] = achieved;
      }
      return taskAssignedQty(widget.task);
    } catch (e) {
      debugPrint("Task quantity load failed: $e");
      return current;
    }
  }

  Future<int?> _loadSavedCompletedQuantity() async {
    final code =
        (widget.task["taskCode"] ?? widget.task["TaskCode"])?.toString() ?? "";
    if (code.isEmpty) return null;
    try {
      final details = _asTaskMap(await SuperAdminService.getTaskByCode(code));
      final splits = details["quantitySplits"] ?? details["QuantitySplits"];
      if (splits is List) widget.task["quantitySplits"] = splits;
      final people = details["assignedTo"] ?? details["AssignedTo"];
      if (people is List) widget.task["assignedTo"] = people;
      _fillPerformanceFields(details);
      _applyStoredStatus(details);
      final taskDone = readGoalInt(details, _completedQtyKeys);
      if (taskDone != null) widget.task["completedQuantity"] = taskDone;
      final userId = _userId;
      if (userId != null) {
        return memberShareCompleted(widget.task, userId) ?? taskDone;
      }
      return taskDone;
    } catch (e) {
      debugPrint("Saved completed quantity load failed: $e");
      return null;
    }
  }

  Future<int?> _askAchievedQuantity(int target) {
    return showDialog<int>(
      context: context,
      useRootNavigator: true,
      barrierDismissible: false,
      builder: (_) => _CompletedQuantityDialog(
        target: target,
        initialValue: "",
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: WebTheme.surfaceOf(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _taskOverdue
                ? const Color(0xFFDC2626)
                : WebTheme.lineOf(context),
            width: _taskOverdue ? 1.6 : 1.2,
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            /// Status bar
            Container(
              width: 4,
              height: 72,
              decoration: BoxDecoration(
                color: WebTheme.brandOf(context),
                borderRadius: BorderRadius.circular(10),
              ),
            ),
            const SizedBox(width: 12),

            /// Task Info
            Expanded(
              flex: 3,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.task["task"],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: WebTheme.inkOf(context),
                    ),
                  ),

                  if (!isCompleted &&
                      _userId != null &&
                      (memberShareQuantity(widget.task, _userId!) ?? 0) > 0) ...[
                    const SizedBox(height: 4),
                    Text(
                      "Your quantity ${formatGoalQty(_myQuantity)}",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: WebTheme.inkOf(context),
                      ),
                    ),
                  ],
                  if (_taskIsPercent) ...[
                    const SizedBox(height: 4),
                    Builder(
                      builder: (context) {
                        final info = PercentPerformance.read(widget.task);
                        final done = isCompleted && info.achieved != null;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              PercentPerformance.targetLabel(
                                info.direction,
                                info.target,
                              ),
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: WebTheme.brandOf(context),
                              ),
                            ),
                            if (isCompleted) ...[
                              const SizedBox(height: 2),
                              Wrap(
                                spacing: 6,
                                runSpacing: 2,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    "Achieved ${PercentPerformance.format(info.achieved)}",
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: done
                                          ? PercentPerformance.resultColor(
                                              info.result,
                                            )
                                          : WebTheme.mutedOf(context),
                                    ),
                                  ),
                                  if (done)
                                    PercentResultChip(
                                      result: info.result,
                                      direction: info.direction,
                                    ),
                                ],
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                  ],
                  if (isCompleted && _taskMeasuresQuantity) ...[
                    const SizedBox(height: 4),
                    Text(
                      _myQuantity > 0
                          ? "Completed Qty ${formatGoalQty(_myCompleted)} of ${formatGoalQty(_myQuantity)}"
                          : "Completed Qty ${formatGoalQty(_myCompleted)}",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: WebTheme.brandOf(context),
                      ),
                    ),
                  ],
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Icon(Icons.group, size: 14, color: WebTheme.brandOf(context)),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          _memberLabel,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: WebTheme.mutedOf(context),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  Text(
                    _taskOverdue
                        ? "Due: ${AppHelpers.formatDate(widget.task["dueDate"])} · Overdue"
                        : "Due: ${AppHelpers.formatDate(widget.task["dueDate"])}",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: _taskOverdue
                          ? const Color(0xFFDC2626)
                          : WebTheme.mutedOf(context),
                    ),
                  ),
                ],
              ),
            ),

            /// Right side
            Flexible(
              flex: 2,
              child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 140),
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: WebTheme.brandOf(context),
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        widget.task["priority"] ?? "",
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: WebTheme.brandOf(context),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                /// STATUS DROPDOWN
                Tooltip(
                  message: !_permissionChecked
                      ? "Loading permissions..."
                      : !_canEditStatus
                      ? "Permission denied: Managers can only edit their department staff tasks"
                      : "Click to change status",
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 2,
                    ),
                    decoration: BoxDecoration(
                      color: WebTheme.brand.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: !_permissionChecked || !_canEditStatus
                          ? Border.all(
                              color: Colors.red.withOpacity(0.3),
                              width: 1,
                            )
                          : null,
                    ),
                    child: DropdownButton<TaskStatus>(
                      value: selectedStatus,
                      underline: const SizedBox(),
                      isDense: true,
                      isExpanded: true,
                      selectedItemBuilder: (context) {
                        return TaskStatus.values.map((status) {
                          return Text(
                            TaskUtils.getStatusText(status),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: WebTheme.inkOf(context),
                            ),
                            overflow: TextOverflow.ellipsis,
                          );
                        }).toList();
                      },
                      icon: Icon(
                        Icons.arrow_drop_down,
                        size: 18,
                        color: !_canEditStatus ? Colors.grey : null,
                      ),
                      items: TaskStatus.values.map((status) {
                        return DropdownMenuItem(
                          value: status,
                          child: Text(
                            TaskUtils.getStatusText(status),
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: TaskUtils.getStatusColor(status),
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        );
                      }).toList(),

                      onChanged:
                          (isUpdating ||
                              isCompleted ||
                              !_canEditStatus ||
                              !_permissionChecked)
                          ? null
                          : (value) async {
                              if (value == null || value == selectedStatus) {
                                return;
                              }
                              final previous = selectedStatus;
                              int? achievedQuantity;
                              double? achievedPercent;
                              if (value == TaskStatus.completed) {
                                if (!_canCompleteMain) {
                                  showAppMessage(
                                    context,
                                    'Complete all subtasks before completing the main task.',
                                  );
                                  return;
                                }
                                final confirmed =
                                    await confirmCompletedStatus(context);
                                if (!mounted || !confirmed) return;
                                await Future<void>.delayed(
                                  const Duration(milliseconds: 300),
                                );
                                if (!mounted) return;
                                if (_taskIsPercent) {
                                  var info =
                                      PercentPerformance.read(widget.task);
                                  if (info.target == null) {
                                    try {
                                      final fresh = _asTaskMap(
                                        await SuperAdminService.getTaskByCode(
                                          (widget.task["taskCode"] ??
                                                  widget.task["TaskCode"])
                                              .toString(),
                                        ),
                                      );
                                      for (final k in const [
                                        "targetPercent",
                                        "percentDirection",
                                      ]) {
                                        if (fresh[k] != null) {
                                          widget.task[k] = fresh[k];
                                        }
                                      }
                                    } catch (e) {
                                      debugPrint("Percent target load failed: $e");
                                    }
                                    info =
                                        PercentPerformance.read(widget.task);
                                  }
                                  if (!mounted) return;
                                  if (info.target != null) {
                                    achievedPercent =
                                        await showAchievedPercentDialog(
                                      context,
                                      target: info.target!,
                                      direction: info.direction,
                                    );
                                    if (!mounted || achievedPercent == null) {
                                      return;
                                    }
                                  }
                                }
                                final assigned = _taskIsPercent
                                    ? 0
                                    : _myQuantity > 0
                                        ? _myQuantity
                                        : await _loadAssignedQuantity();
                                if (!mounted) return;
                                if (assigned > 0) {
                                  achievedQuantity = await _askAchievedQuantity(
                                    assigned,
                                  );
                                  if (!mounted || achievedQuantity == null) {
                                    return;
                                  }
                                }
                              }

                              _setStateIfMounted(() {
                                selectedStatus = value;
                                isUpdating = true;
                              });

                              try {
                                await AdminService.updateTaskStatus(
                                  taskCode: widget.task["taskCode"],
                                  status: value,
                                  achievedQuantity: achievedQuantity,
                                  achievedPercent: achievedPercent,
                                );
                                if (achievedPercent != null) {
                                  final info =
                                      PercentPerformance.read(widget.task);
                                  widget.task["achievedPercent"] =
                                      achievedPercent;
                                  widget.task["percentResult"] =
                                      PercentPerformance.result(
                                    direction: info.direction,
                                    target: info.target,
                                    achieved: achievedPercent,
                                  );
                                }
                                _writeViewerStatus(value);
                                _notifyGoalRefresh();
                                await _loadSavedCompletedQuantity();
                                if (_userId != null) {
                                  final mine = memberShareCompleted(
                                    widget.task,
                                    _userId!,
                                  );
                                  if (mine != null) {
                                    widget.task["myCompletedQuantity"] = mine;
                                  }
                                }
                                await widget.onStatusSaved?.call(widget.task);
                              } catch (e) {
                                if (!mounted) return;
                                _setStateIfMounted(() {
                                  selectedStatus = previous;
                                });
                                final message = e
                                    .toString()
                                    .replaceFirst("Exception: ", "");
                                showAppMessage(context, message);
                              } finally {
                                _setStateIfMounted(() => isUpdating = false);
                              }
                            },
                    ),
                  ),
                ),
              ],
            ),
            ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Warns that Completed cannot be changed later. True when the user confirms.
Future<bool> confirmCompletedStatus(BuildContext context) async {
  final ok = await showDialog<bool>(
    context: context,
    useRootNavigator: true,
    builder: (ctx) => AlertDialog(
      title: const Text("Mark as completed?"),
      content: const Text(
        "Once this is marked completed, the status cannot be changed.",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text("Cancel"),
        ),
        FilledButton(
          style: FilledButton.styleFrom(backgroundColor: WebTheme.brand),
          onPressed: () => Navigator.pop(ctx, true),
          child: const Text("Complete"),
        ),
      ],
    ),
  );
  return ok == true;
}

/// Asks for the achieved quantity when completing a Qty task.
Future<int?> showCompletedQuantityDialog(
  BuildContext context, {
  required int target,
}) {
  return showDialog<int>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: false,
    builder: (_) => _CompletedQuantityDialog(target: target, initialValue: ""),
  );
}

class _CompletedQuantityDialog extends StatefulWidget {
  final int target;
  final String initialValue;

  const _CompletedQuantityDialog({
    required this.target,
    required this.initialValue,
  });

  @override
  State<_CompletedQuantityDialog> createState() =>
      _CompletedQuantityDialogState();
}

class _CompletedQuantityDialogState extends State<_CompletedQuantityDialog> {
  late final TextEditingController _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final entered = int.tryParse(_controller.text.trim());
    final percent = entered == null
        ? null
        : quantityPercent(entered, widget.target);
    return AlertDialog(
      title: const Text("Completed quantity"),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "Target quantity is ${formatGoalQty(widget.target)}. Enter what was completed.",
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              autofocus: true,
              keyboardType: TextInputType.number,
              onChanged: (_) => setState(() => _error = null),
              decoration: const InputDecoration(
                labelText: "Completed quantity",
                isDense: true,
                border: OutlineInputBorder(),
              ),
            ),
            if (percent != null) ...[
              const SizedBox(height: 8),
              Text(
                "Achieved ${formatGoalQty(entered!)} of ${formatGoalQty(widget.target)} · ${formatQuantityPercent(percent)}",
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: percent >= 100
                      ? const Color(0xFF1B7A3A)
                      : const Color(0xFFB45309),
                ),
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
          child: const Text("Cancel"),
        ),
        TextButton(
          onPressed: () {
            final value = int.tryParse(_controller.text.trim());
            if (value == null || value < 0) {
              setState(() {
                _error = "Enter a completed quantity of 0 or more";
              });
              return;
            }
            Navigator.pop(context, value);
          },
          child: const Text("Save"),
        ),
      ],
    );
  }
}

class GoalCard extends StatefulWidget {
  final Map<String, dynamic> goal;
  final Function(String message, bool isError)? onDelete;
  final VoidCallback? onRefresh;
  final bool expandMonthsInline;
  const GoalCard({
    super.key,
    required this.goal,
    this.onDelete,
    this.onRefresh,
    this.expandMonthsInline = false,
  });

  @override
  State<GoalCard> createState() => _GoalCardState();
}

class _GoalCardState extends State<GoalCard> {
  bool isExpanded = false;
  bool _newestFirst = false;
  int? adminId;
  bool isLoading = true;
  bool isSearching = false;
  bool _enriching = false;
  Map<int, String> _userNamesById = {};
  static Future<Map<int, String>>? _sharedUserNames;
  late final isDark = Theme.of(context).brightness == Brightness.dark;
  final TextEditingController searchController = TextEditingController();
  @override
  void initState() {
    super.initState();
    _syncProgress();
    _enrichTaskQuantities();
    loadAdminId();
    _loadAssigneeNames();
  }

  @override
  void didUpdateWidget(covariant GoalCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.goal, widget.goal)) {
      _syncProgress();
      _enrichTaskQuantities();
    }
  }

  void _syncProgress() {
    syncGoalTreeProgress(widget.goal);
  }

  void _refreshProgress() {
    if (!mounted) return;
    setState(_syncProgress);
  }

  Future<void> _enrichTaskQuantities() async {
    if (_enriching) return;
    _enriching = true;
    try {
      final changed = await enrichGoalTaskQuantities(widget.goal);
      if (!mounted) return;
      if (changed) {
        setState(_syncProgress);
      } else {
        _syncProgress();
        if (mounted) setState(() {});
      }
    } finally {
      _enriching = false;
    }
  }

  Future<void> _loadAssigneeNames() async {
    if (_yearlyAssigneeNames(widget.goal).isNotEmpty) return;
    if (yearlyAssigneeIds(widget.goal).isEmpty) return;
    _sharedUserNames ??= SuperAdminService.getAllUsers().then((users) {
      return {
        for (final user in users)
          if (user.userId > 0 && user.displayName.trim().isNotEmpty)
            user.userId: user.displayName.trim(),
      };
    }).catchError((_) {
      _sharedUserNames = null;
      return <int, String>{};
    });
    final names = await _sharedUserNames;
    if (!mounted || names == null) return;
    setState(() => _userNamesById = names);
  }

  Future<void> loadAdminId() async {
    try {
      final id = await getAdminIdFromToken();

      if (!mounted) return;

      setState(() {
        adminId = id;
        isLoading = false;
      });
    } catch (e) {
      debugPrint(e.toString());
      if (!mounted) return;
      setState(() => isLoading = false);
    }
  }

  Future<int> getAdminIdFromToken() async {
    final token = await AuthService.getToken();

    if (token == null) {
      throw Exception("Token not found");
    }

    final decodedToken = JwtDecoder.decode(token);

    return int.parse(decodedToken['UserId'].toString());
  }

  Color getProgressColor(int progress) {
    if (progress <= 30) {
      return Theme.of(context).colorScheme.error;
    } else if (progress <= 70) {
      return Colors.orange;
    } else {
      return isDark
          ? Theme.of(context).colorScheme.onSecondary
          : Theme.of(context).colorScheme.secondary;
    }
  }

  int getStarCount(int points) {
    if (points >= 81) return 5;
    if (points >= 61) return 4;
    if (points >= 41) return 3;
    if (points >= 21) return 2;
    if (points > 0) return 1;
    return 0;
  }

  void _notifyGoalRefresh() {
    try {
      context.read<DataRefreshNotifier>().refreshGoals();
    } catch (_) {}
  }

  String _ownerId(dynamic raw) {
    final text = raw?.toString().trim() ?? '';
    if (text.isEmpty || text.toLowerCase() == 'null') return '';
    return text.contains('-') ? text.split('-').first.trim() : text;
  }

  Future<bool> _isGoalCreator() async {
    final token = await AuthService.getToken();
    final loginUserId = token == null ? null : JwtHelper.getuid(token);
    if (loginUserId == null || loginUserId.trim().isEmpty) return false;
    final owner = _ownerId(
      widget.goal["createdBy"] ??
          widget.goal["CreatedBy"] ??
          widget.goal["createdById"] ??
          widget.goal["CreatedById"] ??
          widget.goal["assignBy"] ??
          widget.goal["createdByName"],
    );
    return owner.isNotEmpty && owner == loginUserId.trim();
  }

  Future<void> _showGoalDialog() async {
    if (!await _isGoalCreator()) {
      if (!mounted) return;
      showAppMessage(
        context,
        "Only the person who created this goal can edit or delete it",
      );
      return;
    }
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(
          _displayTitle(),
          style: Theme.of(context).textTheme.headlineLarge,
        ),
        content: const Text("What do you want to do with this goal?"),
        actions: [
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton.icon(
                onPressed: () async {
                  Navigator.pop(dialogContext);

                  final result = await openFormPage(
                    context,
                    EditGoalPage(goal: widget.goal),
                  );
                  if (!mounted) return;
                  if (result != null && result != false) {
                    if (result is Map) {
                      setState(() {
                        widget.goal["title"] =
                            result["title"] ?? widget.goal["title"];
                        widget.goal["dueDate"] =
                            result["dueDate"] ?? widget.goal["dueDate"];
                        widget.goal["priority"] =
                            result["priority"] ?? widget.goal["priority"];
                        if (result.containsKey("targetQuantity")) {
                          widget.goal["targetQuantity"] =
                              result["targetQuantity"];
                        }
                        if (result["assignedUsers"] is List) {
                          widget.goal["assignedUsers"] =
                              result["assignedUsers"];
                        }
                      });
                    }
                    _notifyGoalRefresh();
                    widget.onRefresh?.call();
                  }
                },

                label: Text(
                  "Edit",
                  style: Theme.of(context).textTheme.displaySmall,
                ),
              ),
              if ((widget.goal["status"] ?? "").toString().toLowerCase() !=
                  "completed")
                TextButton.icon(
                  onPressed: () async {
                    Navigator.pop(dialogContext);

                    final confirmed = await showDeleteConfirmDialog(context);
                    if (confirmed != true) return;
                    if (!mounted) return;

                    widget.onDelete?.call(
                      "Goal deleted successfully",
                      false,
                    );

                    final goalCode =
                        (widget.goal["goalCode"] ??
                                widget.goal["GoalCode"] ??
                                "")
                            .toString()
                            .trim();

                    final success = await SuperAdminService.deleteGoal(
                      goalCode,
                    );

                    if (!success && mounted) {
                      widget.onDelete?.call(
                        "Failed to delete goal",
                        true,
                      );
                      return;
                    }

                    _notifyGoalRefresh();
                    widget.onRefresh?.call();
                  },

                  label: Text(
                    "Delete",
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final statusEnum = TaskUtils.parseStatus(
      widget.goal["status"]?.toString().trim() ?? "",
    );

    final statusColor = TaskUtils.getStatusColor(statusEnum);

    final priorityColor = TaskUtils.getPriorityColor(
      widget.goal["priority"]?.toString() ?? "",
    );
    final goalPointsRaw = widget.goal["goalpoints"] ?? 0;
    final goalPoints = goalPointsRaw is num
        ? goalPointsRaw.round()
        : int.tryParse("$goalPointsRaw") ?? 0;
    final goalType = (widget.goal["goalType"] ?? "").toString();
    final createdBy = (widget.goal["createdByName"] ??
            widget.goal["assignBy"] ??
            "")
        .toString();
    final tasks = widget.goal["tasks"] is List ? widget.goal["tasks"] : [];
    final monthlyGoals = _monthlyGoalsOf(widget.goal);
    final isYearly =
        goalType.toLowerCase() == 'yearly' || monthlyGoals.isNotEmpty;
    final assignedTo = isYearly
        ? _yearlyAssignedTo(widget.goal)
        : _assignedToNames(widget.goal);
    final quantity = goalQuantityView(
      widget.goal,
      months: isYearly ? monthlyGoals : null,
      tasks: isYearly ? null : tasks,
      preferMonthTotals: isYearly,
    );
    final shownProgress = goalProgressPercent(
      widget.goal,
      months: isYearly ? monthlyGoals : null,
      tasks: isYearly ? null : tasks,
      preferMonthTotals: isYearly,
    );
    final taskCounts = goalTaskCounts(
      widget.goal,
      months: isYearly ? monthlyGoals : null,
      tasks: isYearly ? null : tasks,
    );
    final achievement = goalAchievement(
      widget.goal,
      months: isYearly ? monthlyGoals : null,
      tasks: isYearly ? null : tasks,
      preferMonthTotals: isYearly,
    );
    final warranty = _isWarrantyGoal(widget.goal);
    final warrantyCount = warranty ? _warrantyCount(widget.goal) : 0;
    final warrantyOverdue = !warranty && isOverdueItem(widget.goal);
    // Result chip only once all tasks are finished.
    final allTasksDone =
        taskCounts.total > 0 && taskCounts.done >= taskCounts.total;

    return GestureDetector(
      onLongPress: _showGoalDialog,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 5),
        decoration: BoxDecoration(
          color: WebTheme.surfaceOf(context),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: warrantyOverdue
                ? const Color(0xFFDC2626)
                : WebTheme.lineOf(context),
            width: warrantyOverdue ? 1.6 : 1.2,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () async {
                if (isYearly && !widget.expandMonthsInline) {
                  await Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => YearlyMonthlyGoalsPage(
                        yearlyGoal: widget.goal,
                        monthlyGoals: monthlyGoals,
                        onDelete: widget.onDelete,
                        onRefresh: widget.onRefresh,
                      ),
                    ),
                  );
                  widget.onRefresh?.call();
                  return;
                }
                setState(() {
                  _syncProgress();
                  isExpanded = !isExpanded;
                });
              },
              child: Padding(
                padding: const EdgeInsets.all(15),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  _displayTitle(),
                                  style: Theme.of(
                                    context,
                                  ).textTheme.displaySmall?.copyWith(
                                    fontSize: 13,
                                  ),
                                  maxLines: 3,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Icon(
                                isYearly && !widget.expandMonthsInline
                                    ? Icons.chevron_right
                                    : isExpanded
                                        ? Icons.keyboard_arrow_up
                                        : Icons.keyboard_arrow_down,
                                color: Theme.of(context).iconTheme.color,
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          if (goalPoints != 0)
                            Row(
                              children: [
                                buildStars(goalPoints),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    "$goalPoints points",
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(
                                      context,
                                    ).textTheme.headlineSmall,
                                  ),
                                ),
                              ],
                            ),
                          const SizedBox(height: 10),
                          if (warranty)
                            _warrantyProgress(warrantyCount),
                          if (!warranty && achievement == null)
                          Wrap(
                            alignment: WrapAlignment.spaceBetween,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: 8,
                            runSpacing: 2,
                            children: [
                              Text(
                                "Tasks completed",
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineSmall,
                              ),
                              Text(
                                taskCounts.total > 0
                                    ? "${taskCounts.done} of ${taskCounts.total} tasks · $shownProgress%"
                                    : "$shownProgress%",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: getProgressColor(shownProgress),
                                ),
                              ),
                            ],
                          ),
                          if (!warranty && achievement == null) ...[
                            const SizedBox(height: 6),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(6),
                              child: LinearProgressIndicator(
                                minHeight: 8,
                                value: (shownProgress / 100).clamp(0.0, 1.0),
                                backgroundColor: Colors.grey.shade300,
                                color: getProgressColor(shownProgress),
                              ),
                            ),
                          ],
                          if (!warranty && achievement != null) ...[
                            SizedBox(
                              height: 0,
                            ),
                            Row(
                              children: [
                                Text(
                                  "Target achieved",
                                  style: Theme.of(
                                    context,
                                  ).textTheme.headlineSmall,
                                ),
                                const SizedBox(width: 8),
                                if (allTasksDone)
                                  AchievementChip(achievement: achievement),
                              ],
                            ),
                            const SizedBox(height: 8),
                          ],
                          if (!warranty && quantity != null) ...[
                            _quantityStrip(quantity),
                            if (taskCounts.total > 0) ...[
                              const SizedBox(height: 6),
                              Text(
                                "${taskCounts.done} of ${taskCounts.total} tasks completed",
                                style: TextStyle(
                                  fontSize: 11,
                                  color: WebTheme.mutedOf(context),
                                ),
                              ),
                            ],
                          ],
                          if (!warranty && quantity == null && achievement != null) ...[
                            _percentBar(achievement),
                            if (taskCounts.total > 0) ...[
                              const SizedBox(height: 6),
                              Text(
                                "${taskCounts.done} of ${taskCounts.total} tasks completed",
                                style: TextStyle(
                                  fontSize: 11,
                                  color: WebTheme.mutedOf(context),
                                ),
                              ),
                            ],
                            const SizedBox(height: 8),
                            _percentStrip(achievement),
                          ],
                          if (isYearly) _monthAchievementBars(monthlyGoals),
                          const SizedBox(height: 12),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  if (goalType.isNotEmpty)
                                    _badge(
                                      goalType,
                                      Theme.of(context).colorScheme.secondary,
                                    ),
                                  if (!warranty || warrantyCount > 0)
                                    _badge(
                                      warranty
                                          ? "Negative"
                                          : (widget.goal["status"] ?? ""),
                                      warranty
                                          ? const Color(0xFFB91C1C)
                                          : statusColor,
                                    ),
                                  _badge(
                                    widget.goal["priority"] ?? "",
                                    priorityColor,
                                  ),
                                  if (warrantyOverdue)
                                    _badge(
                                      "Overdue",
                                      const Color(0xFFDC2626),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.person, size: 16),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      "By : ${AppHelpers.extractName(createdBy)}",
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelMedium?.copyWith(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.person_outline, size: 16),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      "To: $assignedTo",
                                      style: Theme.of(
                                        context,
                                      ).textTheme.labelMedium?.copyWith(fontSize: 12),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 10,
                                runSpacing: 6,
                                children: [
                                  _dateLabel(
                                    Icons.calendar_today,
                                    "Start: ${AppHelpers.formatDate(widget.goal["startDate"]?.toString())}",
                                  ),
                                  _dateLabel(
                                    Icons.event,
                                    "Due: ${AppHelpers.formatDate(widget.goal["dueDate"]?.toString())}",
                                    iconColor: Colors.red,
                                  ),
                                ],
                              ),
                              if (isYearly) ...[
                                const SizedBox(height: 10),
                                Text(
                                  monthlyGoals.isEmpty
                                      ? "No monthly goals yet"
                                      : widget.expandMonthsInline
                                      ? "${monthlyGoals.length} monthly goals  •  tap to show"
                                      : "${monthlyGoals.length} monthly goals  •  tap to open",
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: Theme.of(context).colorScheme.secondary,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (isExpanded && isYearly && widget.expandMonthsInline)
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 8, 8),
                child: Column(
                  children: [
                    for (final month in monthlyGoals)
                      GoalCard(
                        goal: month,
                        onDelete: widget.onDelete,
                        onRefresh: widget.onRefresh,
                      ),
                  ],
                ),
              ),
            if (isExpanded && !isYearly) ...[
              _taskOrderBar(),
              Alltasklist(
                tasks: _orderedTasks(tasks),
                searchQuery: searchController.text,
                onStatusSaved: (task) async {
                  await _onGoalTaskStatusSaved(tasks);
                },
                onTaskDataUpdated: _refreshProgress,
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _taskOrderBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(15, 4, 4, 0),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _newestFirst ? 'Last created to first' : 'First created to last',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: WebTheme.mutedOf(context),
              ),
            ),
          ),
          IconButton(
            tooltip: _newestFirst
                ? 'Show first created first'
                : 'Show last created first',
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() => _newestFirst = !_newestFirst),
            icon: Icon(
              _newestFirst ? Icons.arrow_downward : Icons.arrow_upward,
              size: 18,
              color: WebTheme.brandOf(context),
            ),
          ),
        ],
      ),
    );
  }

  List _orderedTasks(List tasks) {
    final ordered = [...tasks];
    ordered.sort((a, b) {
      final compared = _taskCreatedAt(a).compareTo(_taskCreatedAt(b));
      return _newestFirst ? -compared : compared;
    });
    return ordered;
  }

  DateTime _taskCreatedAt(dynamic task) {
    if (task is! Map) return DateTime.fromMillisecondsSinceEpoch(0);
    final parsed = DateTime.tryParse(
      '${task['createdAt'] ?? task['CreatedAt'] ?? ''}',
    );
    if (parsed != null) return parsed;
    final id = int.tryParse('${task['id'] ?? task['Id'] ?? task['taskCode'] ?? ''}');
    if (id != null) return DateTime.fromMillisecondsSinceEpoch(id);
    return DateTime.fromMillisecondsSinceEpoch(0);
  }

  /// One target-achieved bar for each month of a yearly quantity or
  /// percentage goal.
  Widget _monthAchievementBars(List<Map<String, dynamic>> months) {
    final sorted = [...months]..sort((a, b) {
        final ad = DateTime.tryParse(
              '${a['startDate'] ?? a['StartDate'] ?? ''}',
            ) ??
            DateTime(1900);
        final bd = DateTime.tryParse(
              '${b['startDate'] ?? b['StartDate'] ?? ''}',
            ) ??
            DateTime(1900);
        return ad.compareTo(bd);
      });
    final rows = <Widget>[];
    for (final month in sorted) {
      if (_isWarrantyGoal(month)) {
        final count = _warrantyCount(month);
        rows.add(
          _monthBar(
            label: _monthLabel(month),
            fill: count <= 0 ? 0 : (count / 100).clamp(0.0, 1.0),
            color: count <= 0
                ? Colors.grey.shade500
                : const Color(0xFFB91C1C),
            detail: count <= 0
                ? '0 complaints'
                : '$count complaints · Negative',
          ),
        );
        continue;
      }
      final tasks = month['tasks'] ?? month['Tasks'];
      final quantity = goalQuantityView(
        month,
        tasks: tasks is List ? tasks : null,
      );
      if (quantity != null) {
        final met = quantity.percent >= 100;
        rows.add(
          _monthBar(
            label: _monthLabel(month),
            fill: quantity.fraction,
            color: met
                ? const Color(0xFF1B7A3A)
                : const Color(0xFFB45309),
            detail:
                '${formatGoalQty(quantity.done)} of ${formatGoalQty(quantity.target)}',
          ),
        );
        continue;
      }
      final info = PercentPerformance.read(month);
      if (!info.isPercent || info.target == null) continue;
      final achieved = info.achieved ?? 0;
      final target = info.target!;
      final scale = achieved > target ? achieved : (target <= 0 ? 1 : target);
      final fill = scale <= 0 ? 0.0 : (achieved / scale).clamp(0.0, 1.0);
      final decline = PercentPerformance.isDecline(info.direction);
      final met = info.achieved == null
          ? null
          : decline
              ? achieved <= target
              : achieved >= target;
      rows.add(
        _monthBar(
          label: _monthLabel(month),
          fill: fill.toDouble(),
          color: met == null
              ? WebTheme.brandOf(context)
              : met
                  ? const Color(0xFF1B7A3A)
                  : const Color(0xFFB91C1C),
          detail:
              '${PercentPerformance.format(info.achieved)} of ${PercentPerformance.format(target)}',
        ),
      );
    }
    if (rows.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Each month',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: WebTheme.mutedOf(context),
            ),
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const SizedBox(height: 6),
            rows[i],
          ],
        ],
      ),
    );
  }

  String _monthLabel(Map month) {
    final title = (month['title'] ?? month['Title'] ?? '').toString().trim();
    if (title.isNotEmpty) return title;
    final start = DateTime.tryParse(
      '${month['startDate'] ?? month['StartDate'] ?? ''}',
    );
    if (start == null) return 'Month';
    const names = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${names[start.month - 1]} ${start.year}';
  }

  Widget _monthBar({
    required String label,
    required double fill,
    required Color color,
    required String detail,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: WebTheme.inkOf(context),
            ),
          ),
        ),
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              minHeight: 8,
              value: fill.clamp(0.0, 1.0),
              backgroundColor: Colors.grey.shade300,
              color: color,
            ),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 88,
          child: Text(
            detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ),
      ],
    );
  }

  bool _isWarrantyGoal(Map goal) {
    final type = (goal['performanceType'] ?? goal['PerformanceType'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    if (type == 'warranty') return true;
    final title = (goal['title'] ?? goal['Title'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    return title == 'warranty complaints' ||
        title.startsWith('warranty complaints ');
  }

  String _displayTitle() {
    final title = (widget.goal["title"] ?? "").toString();
    if (!_isWarrantyGoal(widget.goal)) return title;
    final goalType =
        (widget.goal["goalType"] ?? widget.goal["GoalType"] ?? "")
            .toString()
            .toLowerCase();
    if (goalType != 'yearly' && _monthlyGoalsOf(widget.goal).isEmpty) {
      return title;
    }
    final start = DateTime.tryParse(
      '${widget.goal["startDate"] ?? widget.goal["StartDate"] ?? ''}',
    );
    if (start == null) return title.isEmpty ? 'Warranty Complaints' : title;
    if (title.contains('${start.year}')) return title;
    return 'Warranty Complaints ${start.year}';
  }

  int _warrantyCount(Map goal) {
    final achieved = goal['achievedPercent'] ?? goal['AchievedPercent'];
    if (achieved is num) return achieved.round();
    return int.tryParse('$achieved') ?? 0;
  }

  Widget _warrantyProgress(int count) {
    final color = count <= 0 ? Colors.grey.shade700 : const Color(0xFFB91C1C);
    final fill = count <= 0 ? 0.0 : (count / 100).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 2,
          children: [
            Text(
              'Warranty complaints',
              style: Theme.of(context).textTheme.headlineSmall,
            ),
            Text(
              '$count',
              style: TextStyle(fontWeight: FontWeight.w800, color: color),
            ),
            if (count > 0)
              Text(
                'Negative',
                style: TextStyle(fontWeight: FontWeight.w800, color: color),
              ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            minHeight: 8,
            value: fill,
            backgroundColor: Colors.grey.shade300,
            color: color,
          ),
        ),
      ],
    );
  }

  /// Bar of the goal's achieved % (sum of its tasks) against the target.
  /// The tick marks the target. For a Decrease goal, going past the tick
  /// turns the bar red (loss).
  Widget _percentBar(GoalAchievement achievement) {
    final info = PercentPerformance.read(widget.goal);
    final achieved = _percentAchievedOf(info) ?? 0;
    final target = info.target ?? 0;
    final scale = achieved > target ? achieved : target;
    final fill = scale <= 0 ? 0.0 : (achieved / scale).clamp(0.0, 1.0);
    final tick = scale <= 0 ? 1.0 : (target / scale).clamp(0.0, 1.0);
    final color = achievement.result == null
        ? WebTheme.brandOf(context)
        : achievement.resultColor;
    // Difference from the target: Decrease over = loss, under = saved.
    final decrease = PercentPerformance.isDecrease(info.direction);
    final difference = achieved - target;
    final amount = PercentPerformance.format(difference.abs());
    final differenceText = decrease
        ? (difference > 0 ? "$amount over (loss)" : "$amount under target")
        : (difference >= 0 ? "$amount extra" : "$amount to go");
    final differenceColor = decrease
        ? (difference > 0
            ? const Color(0xFFB91C1C)
            : const Color(0xFF1B7A3A))
        : (difference >= 0
            ? const Color(0xFF1B7A3A)
            : const Color(0xFFB45309));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 2,
          children: [
            Text(
              "${PercentPerformance.format(achieved)} out of "
              "${PercentPerformance.format(info.target)}",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
            if (difference != 0)
              Text(
                differenceText,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: differenceColor,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return SizedBox(
              height: 12,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    top: 2,
                    bottom: 2,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: fill,
                        backgroundColor: Colors.grey.shade300,
                        color: color,
                      ),
                    ),
                  ),
                  Positioned(
                    left: (width * tick - 1).clamp(0.0, width - 2),
                    top: 0,
                    bottom: 0,
                    child: Container(width: 2, color: Colors.black87),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _percentStrip(GoalAchievement achievement) {
    final info = PercentPerformance.read(widget.goal);
    final achieved = _percentAchievedOf(info);
    final color = achievement.result == null
        ? null
        : achievement.resultColor;
    return _figureRow([
      _qtyText(
        PercentPerformance.isDecrease(info.direction)
            ? "Target (decline)"
            : "Target (incline)",
        PercentPerformance.format(info.target),
      ),
      _qtyText(
        "Achieved %",
        PercentPerformance.format(achieved),
        valueColor: color,
      ),
      _qtyText(
        achievement.betterBy != null || achievement.overBy != null
            ? "Result"
            : "Target achieved %",
        achievement.result == null ? "-" : achievementText(achievement),
        valueColor: color,
      ),
    ]);
  }

  /// Figures side by side when there is room, otherwise two per line,
  /// so labels are never squeezed or hidden in a narrow board column.
  Widget _figureRow(List<Widget> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 8.0;
        final columns = constraints.maxWidth >= 420 ? items.length : 2;
        final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
        return Wrap(
          spacing: gap,
          runSpacing: 8,
          children: [
            for (final item in items) SizedBox(width: width, child: item),
          ],
        );
      },
    );
  }

  double? _percentAchievedOf(
    ({
      bool isPercent,
      double? target,
      String? direction,
      double? achieved,
      String? result,
    }) info,
  ) {
    var achieved = info.achieved;
    if (achieved == null) {
      // Yearly goal: sum of its monthly goals' achieved %.
      final values = _monthlyGoalsOf(widget.goal)
          .map((m) => PercentPerformance.read(m).achieved)
          .whereType<double>()
          .toList();
      if (values.isNotEmpty) {
        achieved = values.reduce((a, b) => a + b);
      }
    }
    return achieved;
  }
  Widget _quantityStrip(GoalQuantityView quantity) {
    final percentColor = quantity.percent >= 100
        ? const Color(0xFF1B7A3A)
        : const Color(0xFFB45309);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "${formatGoalQty(quantity.done)} of ${formatGoalQty(quantity.target)} · ${formatQuantityPercent(quantity.percent)}",
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            color: percentColor,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            minHeight: 8,
            value: quantity.fraction,
            backgroundColor: Colors.grey.shade300,
            color: percentColor,
          ),
        ),
        const SizedBox(height: 8),
        _figureRow([
          _qtyFigure("Target", quantity.target),
          _qtyFigure("Achieved", quantity.done),
          quantity.extra > 0
              ? _qtyFigure(
                  "Extra",
                  quantity.extra,
                  valueColor: const Color(0xFF1B7A3A),
                )
              : _qtyFigure("Pending", quantity.pending),
          _qtyText(
            "Achieved %",
            formatQuantityPercent(quantity.percent),
            valueColor: percentColor,
          ),
        ]),
      ],
    );
  }

  Widget _qtyFigure(String label, int value, {Color? valueColor}) {
    return _qtyText(label, formatGoalQty(value), valueColor: valueColor);
  }

  Widget _qtyText(String label, String value, {Color? valueColor}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  Future<void> _onGoalTaskStatusSaved(List tasks) async {
    if (!mounted) return;
    setState(() {
      syncGoalProgress(widget.goal, tasks: tasks);
    });
    _notifyGoalRefresh();
    widget.onRefresh?.call();
  }

  List<Map<String, dynamic>> _monthlyGoalsOf(Map<String, dynamic> goal) {
    final raw = goal["monthlyGoals"] ?? goal["MonthlyGoals"];
    if (raw is! List) return [];
    final result = <Map<String, dynamic>>[];
    for (var i = 0; i < raw.length; i++) {
      final item = raw[i];
      if (item is! Map) continue;
      final month = item is Map<String, dynamic>
          ? item
          : Map<String, dynamic>.from(item);
      if (!identical(item, month)) raw[i] = month;
      month["goalType"] = "Monthly";
      if (month["monthlyGoals"] is! List) {
        month["monthlyGoals"] = <Map<String, dynamic>>[];
      }
      if (month["tasks"] is! List) month["tasks"] = [];
      result.add(month);
    }
    return result;
  }

  String _assignedToNames(Map<String, dynamic> goal) {
    final names = _memberNamesOf(goal);
    if (names.isNotEmpty) return names.join(", ");
    return AppHelpers.extractName(goal["assignTo"]?.toString() ?? "");
  }

  String _yearlyAssignedTo(Map<String, dynamic> yearly) {
    final names = _yearlyAssigneeNames(yearly);
    if (names.isNotEmpty) return names.join(", ");
    final resolved = <String>[];
    for (final id in yearlyAssigneeIds(yearly)) {
      final name = _userNamesById[id]?.trim() ?? "";
      if (name.isEmpty) continue;
      resolved.add(name);
    }
    if (resolved.isNotEmpty) return resolved.join(", ");
    return "No members";
  }

  List<String> _yearlyAssigneeNames(Map<String, dynamic> yearly) {
    final named = <int, String>{};
    final loose = <String>[];

    void collect(dynamic raw) {
      if (raw is! List) return;
      for (final item in raw) {
        if (item is Map) {
          final user = Map<String, dynamic>.from(item);
          final id = int.tryParse(memberUserId(user));
          final name = memberDisplayName(user)?.trim() ?? "";
          if (name.isEmpty) continue;
          if (id != null && id > 0) {
            named[id] = name;
          } else {
            loose.add(name);
          }
          continue;
        }
        final text = item.toString().trim();
        if (!text.contains("-")) continue;
        final id = int.tryParse(text.split("-").first.trim());
        final name = AppHelpers.extractName(text).trim();
        if (name.isEmpty || name.toLowerCase() == "n/a") continue;
        if (id != null && id > 0) {
          named[id] = name;
        } else {
          loose.add(name);
        }
      }
    }

    for (final key in const [
      "yearlyAssignedUsers",
      "YearlyAssignedUsers",
      "yearlyAssignedUserIds",
      "YearlyAssignedUserIds",
      "assignedUsers",
      "AssignedUsers",
      "assignedTo",
      "AssignedTo",
    ]) {
      collect(yearly[key]);
    }

    final ids = yearlyAssigneeIds(yearly);
    if (ids.isEmpty) return {...named.values, ...loose}.toList();
    final names = <String>[];
    for (final id in ids) {
      final name = named[id];
      if (name != null && name.isNotEmpty) names.add(name);
    }
    return names;
  }

  List<String> _memberNamesOf(Map<String, dynamic> goal) {
    final names = <String>[];
    final seen = <String>{};

    void addName(String raw, [String? id]) {
      final name = AppHelpers.extractName(raw).trim();
      if (name.isEmpty || name.toLowerCase() == "n/a") return;
      final key = (id ?? name).toLowerCase();
      if (!seen.add(key)) return;
      names.add(name);
    }

    final users = goal["assignedUsers"] ?? goal["AssignedUsers"];
    if (users is List) {
      for (final user in users) {
        if (user is Map) {
          final named = memberDisplayName(Map<String, dynamic>.from(user));
          if (named != null) {
            addName(
              named,
              (user["userId"] ?? user["UserId"] ?? user["id"] ?? "").toString(),
            );
          }
        } else {
          final text = user.toString().trim();
          if (text.contains('-')) addName(text);
        }
      }
    }

    addName(goal["assignTo"]?.toString() ?? "");

    return names;
  }

  Widget _dateLabel(IconData icon, String text, {Color? iconColor}) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: iconColor),
        const SizedBox(width: 4),
        Text(
          text,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _badge(String text, Color color) {
    if (text.trim().isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget buildStars(int points) {
    int starCount = getStarCount(points);

    return Row(
      children: List.generate(5, (index) {
        return Icon(
          Icons.star,
          size: 18,
          color: index < starCount ? Colors.amber : Colors.grey.shade300,
        );
      }),
    );
  }
}

class StatusChip extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color color;

  const StatusChip({
    super.key,
    required this.icon,
    required this.text,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 6),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
