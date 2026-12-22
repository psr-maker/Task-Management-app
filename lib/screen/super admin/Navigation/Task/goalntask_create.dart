import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:staff_work_track/Models/getusers.dart';
import 'package:staff_work_track/core/constant/division_config.dart';
import 'package:staff_work_track/core/responsive/app_layout.dart';
import 'package:staff_work_track/services/admin_service.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/services/superadmin_service.dart';
import 'package:staff_work_track/core/widgets/buttons.dart';
import 'package:staff_work_track/core/theme/web_theme.dart';
import 'package:staff_work_track/core/widgets/web_ui.dart';
import 'package:staff_work_track/core/providers/data_refresh_provider.dart';
import 'package:staff_work_track/utils/goal_quantity.dart';
import 'package:staff_work_track/utils/time_utils.dart';
import 'package:staff_work_track/utils/jwt_helper.dart';
import 'package:staff_work_track/utils/role_hierarchy.dart';
import 'package:staff_work_track/widgets/staff_picker.dart';
import 'package:staff_work_track/widgets/customfieldwidget.dart';
import 'package:staff_work_track/core/widgets/msgsnackbar.dart';

class Createtask extends StatefulWidget {
  final List<int> assignedToIds;
  final List<UserModel> assignedUsers;
  final List<String>? assignedDepartments;
  final String? initialTaskName;
  final String? initialDescription;
  final String? initialGoalCode;
  final String? initialPriority;
  final String initialPerformanceType; 
  final int? initialQuantity;
  final DateTime? initialAssignedAt;
  final DateTime? initialDueDate;
  final String? initialStartTime;
  final String? initialEndTime;
  final bool initialIsTask;

  const Createtask({
    super.key,
    required this.assignedToIds,
    this.assignedUsers = const [],
    this.assignedDepartments,
    this.initialTaskName,
    this.initialDescription,
    this.initialGoalCode,
    this.initialPriority,
    this.initialPerformanceType = "Default",
    this.initialQuantity,
    this.initialAssignedAt,
    this.initialDueDate,
    this.initialStartTime,
    this.initialEndTime,
    this.initialIsTask = false,
  });

  @override
  State<Createtask> createState() => _CreateTaskPageState();
}

class _CreateTaskPageState extends State<Createtask> {
  // Controllers
  final TextEditingController nameController = TextEditingController();
  final TextEditingController descriController = TextEditingController();
  final TextEditingController createdDateController = TextEditingController();
  final TextEditingController dueDateController = TextEditingController();

  final TextEditingController goalTitleController = TextEditingController();
  final TextEditingController goalQuantityController = TextEditingController();
  final TextEditingController goalStartController = TextEditingController();
  final TextEditingController goalDueController = TextEditingController();

  String? selectedGoalCode;
  List<dynamic> goals = [];
  bool isGoalLoading = false;

  DateTime? goalStartDate;
  DateTime? goalDueDate;
  String? selectedPriority;
  late String selectedPerformanceType;
  final TextEditingController quantityController = TextEditingController();
  final TextEditingController startTimeController = TextEditingController();
  final TextEditingController endTimeController = TextEditingController();
  final TextEditingController _repeatUntilController = TextEditingController();
  bool _repeatDaily = false;
  DateTime? _repeatUntil;
  TimeOfDay? startTime;
  TimeOfDay? endTime;
  bool _allowSubtasks = false;
  // Percent performance (task)
  String _percentDirection = 'Incline';
  final TextEditingController percentTargetController = TextEditingController();
  // Goal performance: Default | Qty | Percent
  String _goalPerformanceType = 'Default';
  String _goalPercentDirection = 'Incline';
  final TextEditingController goalPercentController = TextEditingController();
  bool _isLoading = false;
  DateTime? createdDate;
  DateTime? dueDate;
  String? _topMessage;
  bool _isErrorMessage = true;
  bool _showTopMessage = false;
  bool isTask = false;
  bool _taskOnly = false;
  List<dynamic> goalsList = [];
  String _goalType = 'Monthly';
  bool _loadingUsers = true;
  List<UserModel> _assignableUsers = [];
  final Map<int, UserModel> _knownById = {};
  List<UserModel> _yearlyAssignableUsers = [];
  final Map<int, String> _namesById = {};
  final Set<int> _monthlyAssignedIds = {};
  final Set<int> _yearlyAssignedIds = {};
  final Set<int> _taskAssignedIds = {};
  final List<_QuantityShare> _quantityShares = [];
  final List<_MonthlySubGoal> _subGoals = [];
  bool _monthsWereGenerated = false;

  Future<void> _lockConsultantToTask() async {
    final token = await AuthService.getToken();
    final role = token == null ? null : JwtHelper.getRole(token);
    await SuperAdminService.ensureRolesLoaded();
    if (!AppRoles.isConsultant(role)) return;
    if (!mounted) return;
    setState(() {
      _taskOnly = true;
      isTask = true;
    });
  }

  TimeOfDay? _parseTimeOfDay(String? value) {
    if (value == null || value.isEmpty) return null;
    final upper = value.trim().toUpperCase();
    if (upper.endsWith('AM') || upper.endsWith('PM')) {
      final isPm = upper.endsWith('PM');
      final hm = upper.replaceAll('AM', '').replaceAll('PM', '').trim().split(':');
      if (hm.length < 2) return null;
      var hour = int.tryParse(hm[0].trim());
      final minute = int.tryParse(hm[1].trim());
      if (hour == null || minute == null) return null;
      if (isPm && hour < 12) hour += 12;
      if (!isPm && hour == 12) hour = 0;
      return TimeOfDay(hour: hour, minute: minute);
    }
    final parts = value.split(':');
    if (parts.length < 2) return null;
    final hour = int.tryParse(parts[0]);
    final minute = int.tryParse(parts[1]);
    if (hour == null || minute == null) return null;
    return TimeOfDay(hour: hour, minute: minute);
  }

  @override
  void initState() {
    super.initState();

    isTask =
        widget.initialIsTask ||
        widget.initialTaskName != null ||
        widget.initialGoalCode != null ||
        widget.initialQuantity != null ||
        widget.initialAssignedAt != null ||
        widget.initialDueDate != null;

    selectedPerformanceType = widget.initialPerformanceType;
    selectedGoalCode = widget.initialGoalCode;
    selectedPriority = widget.initialPriority ?? "Normal";
    quantityController.text = widget.initialQuantity?.toString() ?? "";
    nameController.text = widget.initialTaskName ?? "";
    descriController.text = widget.initialDescription ?? "";

    createdDate = widget.initialAssignedAt;
    if (createdDate != null) {
      createdDateController.text = TimeUtils.formatDate(createdDate!);
    }

    dueDate = widget.initialDueDate;
    if (dueDate != null) {
      dueDateController.text = TimeUtils.formatDate(dueDate!);
    }

    startTime = _parseTimeOfDay(widget.initialStartTime);
    if (widget.initialStartTime != null) {
      startTimeController.text = TimeUtils.formatTime12(widget.initialStartTime);
    }

    endTime = _parseTimeOfDay(widget.initialEndTime);
    if (widget.initialEndTime != null) {
      endTimeController.text = TimeUtils.formatTime12(widget.initialEndTime);
    }

    loadGoals();
    _lockConsultantToTask();
    for (final user in widget.assignedUsers) {
      _rememberUser(user);
    }
    _monthlyAssignedIds.addAll(widget.assignedToIds);
    _yearlyAssignedIds.addAll(widget.assignedToIds);
    _taskAssignedIds.addAll(widget.assignedToIds);
    _loadAssignableUsers();
  }

  @override
  void dispose() {
    nameController.dispose();
    descriController.dispose();
    createdDateController.dispose();
    dueDateController.dispose();
    goalTitleController.dispose();
    goalQuantityController.dispose();
    percentTargetController.dispose();
    goalPercentController.dispose();
    goalStartController.dispose();
    goalDueController.dispose();
    quantityController.dispose();
    startTimeController.dispose();
    endTimeController.dispose();
    _repeatUntilController.dispose();
    for (final share in _quantityShares) {
      share.dispose();
    }
    for (final goal in _subGoals) {
      goal.dispose();
    }
    super.dispose();
  }

  Future<void> _loadAssignableUsers() async {
    try {
      final token = await AuthService.getToken();
      var department =
          (token != null ? JwtHelper.getDepartment(token) : null)?.trim();
      final loginRole = token != null ? JwtHelper.getRole(token) : null;
      final loginUserId = int.tryParse(
        (token != null ? JwtHelper.getuid(token) : null)?.toString() ?? '',
      );

      if ((department == null || department.isEmpty) && loginUserId != null) {
        try {
          final details = await SuperAdminService.getAdminDetails(loginUserId);
          if (details.department.trim().isNotEmpty) {
            department = details.department.trim();
          }
        } catch (_) {}
      }

      final ownDepartment = department?.trim() ?? "";
      final allowedDepartments = await AdminService.assignmentDepartments(
        role: loginRole,
        ownDepartment: ownDepartment,
      );
      List<UserModel> users = [];
      Map<int, String> names = {};
      try {
        final allUsers = await SuperAdminService.getAllUsers();
        for (final user in allUsers) {
          final name = user.displayName;
          if (user.userId > 0 && name.isNotEmpty) {
            names[user.userId] = name;
          }
        }
        if (allowedDepartments.isEmpty) {
          users = allUsers;
        }
      } catch (_) {}

      if (allowedDepartments.isNotEmpty) {
        try {
          users = await AdminService.getEmployeesByDepartments(
            allowedDepartments,
          );
        } catch (_) {}

        if (users.isEmpty && names.isNotEmpty) {
          try {
            final allUsers = await SuperAdminService.getAllUsers();
            users = allUsers
                .where(
                  (user) => DivisionConfig.isAllowedDepartment(
                    user.department,
                    allowedDepartments,
                  ),
                )
                .toList();
          } catch (_) {}
        }
      }

      users = users.map((user) {
        final known = names[user.userId];
        if (user.displayName.isNotEmpty || known == null) return user;
        return UserModel(
          userId: user.userId,
          name: known,
          email: user.email,
          department: user.department,
          role: user.role,
          status: user.status,
          createdBy: user.createdBy,
          wasEdited: user.wasEdited,
        );
      }).toList();
      for (final user in users) {
        _rememberUser(user);
      }
      users = await _withLoginName(
        users,
        loginUserId: loginUserId,
        token: token,
        department: ownDepartment,
        role: loginRole?.toString() ?? '',
      );

      final active = users
          .where((user) => user.status.toLowerCase() != 'inactive')
          .toList();
      final assignable = await keepAssignableUsers(active);
      final yearlyUsers = assignable;
      final yearlyIds = yearlyUsers.map((user) => user.userId).toSet();
      if (!mounted) return;
      setState(() {
        _namesById.addAll(names);
        for (final user in users) {
          _rememberUser(user);
        }
        for (final user in widget.assignedUsers) {
          _rememberUser(user);
        }
        for (final user in assignable) {
          _rememberUser(user);
        }
        _assignableUsers = assignable;
        _yearlyAssignableUsers = yearlyUsers;
        _yearlyAssignedIds.removeWhere((id) => !yearlyIds.contains(id));
        _loadingUsers = false;
      });
    } catch (e) {
      debugPrint(e.toString());
      if (!mounted) return;
      setState(() => _loadingUsers = false);
    }
  }

  String _visibleName(UserModel user) {
    final display = user.displayName.trim();
    if (display.isNotEmpty && display != '${user.userId}') return display;
    final raw = user.name.trim();
    if (raw.isEmpty || raw == '${user.userId}') return '';
    return raw;
  }

  void _rememberUser(UserModel user) {
    if (user.userId <= 0) return;
    final name = _visibleName(user);
    if (name.isEmpty) return;
    _namesById[user.userId] = name;
    final current = _knownById[user.userId];
    if (current == null || _visibleName(current).isEmpty) {
      _knownById[user.userId] = user;
    }
  }

  String _userLabel(int id) {
    for (final user in _assignableUsers) {
      final name = _visibleName(user);
      if (user.userId == id && name.isNotEmpty) return name;
    }
    final known = _knownById[id];
    if (known != null) {
      final name = _visibleName(known);
      if (name.isNotEmpty) return name;
    }
    final saved = _namesById[id]?.trim() ?? '';
    if (saved.isNotEmpty && saved != '$id') return saved;
    return 'User $id';
  }

  List<UserModel> _pickerUsers(List<UserModel> users, Set<int> selected) {
    final byId = <int, UserModel>{
      for (final user in users)
        if (user.userId > 0) user.userId: user,
    };
    for (final id in selected) {
      if (byId.containsKey(id)) {
        final current = byId[id]!;
        if (_visibleName(current).isEmpty && _knownById[id] != null) {
          byId[id] = _knownById[id]!;
        }
        continue;
      }
      final known = _knownById[id];
      if (known != null) {
        byId[id] = known;
        continue;
      }
      final name = _namesById[id]?.trim() ?? '';
      if (name.isEmpty || name == '$id') continue;
      byId[id] = UserModel(
        userId: id,
        name: name,
        email: '',
        department: '',
        role: '',
        status: 'active',
        createdBy: '',
        wasEdited: false,
      );
    }
    return byId.values.toList();
  }

  Future<List<UserModel>> _withLoginName(
    List<UserModel> users, {
    required int? loginUserId,
    required String? token,
    required String department,
    required String role,
  }) async {
    if (loginUserId == null || loginUserId <= 0) return users;
    var profileName = '';
    var email = '';
    var departmentName = department;
    var roleName = role;
    var status = 'active';
    try {
      final details = await SuperAdminService.getAdminDetails(loginUserId);
      final candidate = details.name.trim();
      if (candidate.isNotEmpty && candidate != '$loginUserId') {
        profileName = candidate;
      }
      email = details.email.trim();
      if (details.department.trim().isNotEmpty) {
        departmentName = details.department.trim();
      }
      if (details.role.trim().isNotEmpty) roleName = details.role.trim();
      if (details.status.trim().isNotEmpty) status = details.status.trim();
    } catch (_) {}
    if (profileName.isEmpty && token != null) {
      final fromToken = JwtHelper.displayName(token).trim();
      if (fromToken.isNotEmpty &&
          fromToken != 'there' &&
          fromToken != '$loginUserId') {
        profileName = fromToken;
      }
    }
    if (profileName.isEmpty) return users;

    final index = users.indexWhere((user) => user.userId == loginUserId);
    final current = index >= 0 ? users[index] : null;
    if (current != null && current.displayName.isNotEmpty) return users;
    final named = UserModel(
      userId: loginUserId,
      name: profileName,
      email: current != null && current.email.trim().isNotEmpty
          ? current.email
          : email,
      department: current != null && current.department.trim().isNotEmpty
          ? current.department
          : departmentName,
      role: current != null && current.role.trim().isNotEmpty
          ? current.role
          : roleName,
      status: current != null && current.status.trim().isNotEmpty
          ? current.status
          : status,
      createdBy: current?.createdBy ?? '',
      wasEdited: current?.wasEdited ?? false,
    );
    if (index < 0) return [...users, named];
    final copy = [...users];
    copy[index] = named;
    return copy;
  }

  Color _softFill() {
    return Theme.of(context).brightness == Brightness.dark
        ? Colors.white.withValues(alpha: 0.06)
        : const Color(0xFFF4F6F5);
  }

  _MonthlySubGoal _newSubGoal({String? title}) {
    return _MonthlySubGoal(
      title: title,
      startDate: goalStartDate,
      dueDate: goalDueDate,
      assignedUserIds: {
        ...widget.assignedToIds,
        ..._monthlyAssignedIds,
      },
    );
  }

  void _setGoalType(String type) {
    setState(() {
      _goalType = type;
      if (type == 'Yearly') {
        _applyGeneratedMonths(force: _subGoals.isEmpty);
      }
    });
  }

  Set<int> get _defaultStaffIds => {
        ...widget.assignedToIds,
        ..._monthlyAssignedIds,
      };

  List<_MonthlySubGoal> _buildMonthGoals() {
    final start = goalStartDate!;
    final due = goalDueDate!;
    final goals = <_MonthlySubGoal>[];
    var year = start.year;
    var month = start.month;
    final staff = _defaultStaffIds;

    while (goals.length < 24) {
      final monthStart = DateTime(year, month, 1);
      final monthEnd = DateTime(year, month + 1, 0);
      final sliceStart = monthStart.isBefore(start) ? start : monthStart;
      final sliceEnd = monthEnd.isAfter(due) ? due : monthEnd;
      if (sliceEnd.isBefore(sliceStart)) break;

      goals.add(
        _MonthlySubGoal(
          title: '${_monthName(month)} $year',
          startDate: sliceStart,
          dueDate: sliceEnd,
          assignedUserIds: staff,
        ),
      );

      if (year == due.year && month == due.month) break;
      month += 1;
      if (month > 12) {
        month = 1;
        year += 1;
      }
    }
    return goals;
  }

  void _applyGeneratedMonths({bool force = false}) {
    if (goalStartDate == null || goalDueDate == null) return;
    if (!force && !_monthsWereGenerated && _subGoals.isNotEmpty) return;

    final previousPriority = {
      for (final goal in _subGoals)
        if (goal.titleController.text.trim().isNotEmpty)
          goal.titleController.text.trim(): goal.priority,
    };

    for (final goal in _subGoals) {
      goal.dispose();
    }
    final generated = _buildMonthGoals();
    for (final goal in generated) {
      final kept = previousPriority[goal.titleController.text.trim()];
      if (kept != null && kept.isNotEmpty) {
        goal.priority = kept;
      }
    }
    _subGoals
      ..clear()
      ..addAll(generated);
    _monthsWereGenerated = true;
  }

  void _syncShareMembers(Iterable<int> removedIds) {
    final stillShared = _quantityShares.expand((share) => share.memberIds).toSet();
    _taskAssignedIds.addAll(stillShared);
    for (final id in removedIds) {
      if (!stillShared.contains(id)) _taskAssignedIds.remove(id);
    }
  }

  Future<void> _pickUsers(
    Set<int> target, {
    String? title,
    bool mirrorOnTask = false,
    List<UserModel>? users,
  }) async {
    final picker = StaffPicker(
      users: _pickerUsers(users ?? _assignableUsers, target),
      selectedIds: target,
      namesById: _namesById,
      title: title ?? 'Assign staff',
    );

    final result = AppLayout.isMobile(context)
        ? await showModalBottomSheet<Set<int>>(
            context: context,
            isScrollControlled: true,
            showDragHandle: true,
            backgroundColor: WebTheme.surfaceOf(context),
            builder: (ctx) => Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.viewInsetsOf(ctx).bottom,
              ),
              child: SizedBox(
                height: MediaQuery.sizeOf(ctx).height * 0.78,
                child: picker,
              ),
            ),
          )
        : await showDialog<Set<int>>(
            context: context,
            builder: (ctx) => Dialog(
              backgroundColor: WebTheme.surfaceOf(context),
              insetPadding: const EdgeInsets.symmetric(
                horizontal: 24,
                vertical: 24,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              child: SizedBox(width: 520, height: 620, child: picker),
            ),
          );

    if (result == null || !mounted) return;
    setState(() {
      final removed = target.difference(result);
      target
        ..clear()
        ..addAll(result);
      if (mirrorOnTask) _syncShareMembers(removed);
    });
  }

  void _applySelectedGoal(String code) {
    selectedGoalCode = code;
    final selectedGoal = goalsList.firstWhere(
      (goal) => goal['goalCode'].toString() == code,
    );
    final start = selectedGoal['startDate'];
    final due = selectedGoal['dueDate'];
    if (start != null) {
      goalStartDate = DateTime.tryParse(start.toString());
    }
    if (due != null) {
      goalDueDate = DateTime.tryParse(due.toString());
    }
  }

  Widget _goalSelectField() {
    final border = WebTheme.brandOf(context);
    var label = 'Choose a goal';
    var chosen = false;
    if (selectedGoalCode != null) {
      for (final goal in goalsList) {
        if (goal is! Map) continue;
        if (goal['goalCode'].toString() != selectedGoalCode) continue;
        final title = (goal['title'] ?? '').toString().trim();
        label = title.isEmpty ? selectedGoalCode! : title;
        chosen = true;
        break;
      }
    } else if (!isGoalLoading && goalsList.isEmpty) {
      label = 'No goals found for this department';
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: isGoalLoading || goalsList.isEmpty ? null : _openGoalSearch,
        child: Container(
          width: double.infinity,
          padding: EdgeInsets.symmetric(
            horizontal: 10,
            vertical: AppLayout.isMobile(context) ? 14 : 12,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: border),
          ),
          child: Row(
            children: [
              // const Icon(Icons.search, size: 18, color: border),
              // const SizedBox(width: 10),
              isGoalLoading
                  ? const Align(
                      alignment: Alignment.centerLeft,
                      child: SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    )
                  : Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: chosen ? WebTheme.inkOf(context) : WebTheme.mutedOf(context),
                      ),
                    ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openGoalSearch() async {
    final picker = _GoalSearchPicker(
      goals: goalsList,
      selectedCode: selectedGoalCode,
    );
    final mobile = AppLayout.isMobile(context);
    final String? picked;
    if (mobile) {
      picked = await showModalBottomSheet<String>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        backgroundColor: WebTheme.surfaceOf(context),
        builder: (ctx) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.viewInsetsOf(ctx).bottom,
          ),
          child: SizedBox(
            height: MediaQuery.sizeOf(ctx).height * 0.78,
            child: picker,
          ),
        ),
      );
    } else {
      picked = await showDialog<String>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: WebTheme.surfaceOf(context),
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          child: SizedBox(width: 520, height: 620, child: picker),
        ),
      );
    }
    if (picked == null || !mounted) return;
    final code = picked;
    setState(() => _applySelectedGoal(code));
  }

  Future<void> _selectDate(
    BuildContext context,
    TextEditingController controller,
    bool isCreated,
  ) async {
    final today = DateTime.now();

    DateTime firstDate = DateTime(2000);
    DateTime lastDate = DateTime(2100);

    DateTime initialDate = today;
    if (isTask && goalStartDate != null && goalDueDate != null) {
      firstDate = DateTime(
        goalStartDate!.year,
        goalStartDate!.month,
        goalStartDate!.day,
      );

      lastDate = DateTime(
        goalDueDate!.year,
        goalDueDate!.month,
        goalDueDate!.day,
      );

      if (isCreated) {
        // Task Start Date
        initialDate = firstDate;
      } else {
        // Task Due Date
        if (createdDate != null && createdDate!.isAfter(firstDate)) {
          firstDate = DateTime(
            createdDate!.year,
            createdDate!.month,
            createdDate!.day,
          );
        }

        initialDate = firstDate;
      }
    }
    else if (isTask) {
      // No goal selected â†’ use today's date
      initialDate = today;

      if (!isCreated && createdDate != null) {
        // Due date cannot be before task start date
        firstDate = DateTime(
          createdDate!.year,
          createdDate!.month,
          createdDate!.day,
        );

        if (initialDate.isBefore(firstDate)) {
          initialDate = firstDate;
        }
      }
    }
    if (initialDate.isBefore(firstDate)) {
      initialDate = firstDate;
    }

    if (initialDate.isAfter(lastDate)) {
      initialDate = lastDate;
    }

    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );

    if (picked != null) {
      controller.text =
          TimeUtils.formatDate(picked);

      setState(() {
        if (isCreated) {
          createdDate = picked;

          // If due date is before new start date, clear it
          if (dueDate != null && dueDate!.isBefore(createdDate!)) {
            dueDate = null;
            dueDateController.clear();
          }
          if (_repeatUntil != null && _repeatUntil!.isBefore(createdDate!)) {
            _repeatUntil = null;
            _repeatUntilController.clear();
          }
          if (_repeatDaily) {
            dueDate = createdDate;
            dueDateController.text = TimeUtils.formatDate(createdDate!);
          }
        } else {
          dueDate = picked;
        }
      });
    }
  }

  void showTopMessage(String message, {bool isError = true}) {
    setState(() {
      _topMessage = message;
      _isErrorMessage = isError;
      _showTopMessage = true;
    });

    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() {
        _showTopMessage = false;
      });
    });
  }

  Future<void> _createTask() async {
    if (nameController.text.isEmpty ||
        descriController.text.isEmpty ||
        selectedPriority == null ||
        createdDate == null ||
        (!_repeatDaily && dueDate == null) ||
        (selectedPerformanceType == "Qty" && quantityController.text.isEmpty)) {
      showTopMessage("Please fill the All Fields", isError: true);
      return;
    }

    if (selectedPerformanceType == "Qty" &&
        int.tryParse(quantityController.text) == null) {
      showTopMessage("Enter a valid quantity", isError: true);
      return;
    }

    double? targetPercent;
    if (selectedPerformanceType == "Percent") {
      targetPercent = double.tryParse(percentTargetController.text.trim());
      if (targetPercent == null || targetPercent < 0) {
        showTopMessage("Enter a target % of 0 or more", isError: true);
        return;
      }
    }

    if (!_repeatDaily && dueDate!.isBefore(createdDate!)) {
      showTopMessage(
        "Task due date cannot be before start date",
        isError: true,
      );
      return;
    }

    final quantitySplits = <Map<String, dynamic>>[];
    if (selectedPerformanceType == "Qty" && _quantityShares.isNotEmpty) {
      final taskQuantity = int.tryParse(quantityController.text);
      var splitTotal = 0;
      for (var i = 0; i < _quantityShares.length; i++) {
        final share = _quantityShares[i];
        final shareQuantity = int.tryParse(share.quantityController.text.trim());
        if (shareQuantity == null || shareQuantity <= 0) {
          showTopMessage(
            "Enter a quantity greater than 0 for share ${i + 1}",
            isError: true,
          );
          return;
        }
        if (share.memberIds.isEmpty) {
          showTopMessage("Assign members for share ${i + 1}", isError: true);
          return;
        }
        splitTotal += shareQuantity;
        quantitySplits.add({
          "quantity": shareQuantity,
          "memberIds": share.memberIds.toList(),
        });
      }
      if (taskQuantity != null && splitTotal != taskQuantity) {
        showTopMessage(
          "Share quantities (${formatGoalQty(splitTotal)}) must equal the task quantity (${formatGoalQty(taskQuantity)})",
          isError: true,
        );
        return;
      }
      _taskAssignedIds.addAll(
        quantitySplits.expand((share) => (share["memberIds"] as List).cast<int>()),
      );
    }

    if (_taskAssignedIds.isEmpty) {
      showTopMessage("Assign at least one staff member", isError: true);
      return;
    }

    if (startTime != null && endTime != null) {
      final startMinutes = startTime!.hour * 60 + startTime!.minute;
      final endMinutes = endTime!.hour * 60 + endTime!.minute;
      if (endMinutes <= startMinutes) {
        showTopMessage("End time must be after start time", isError: true);
        return;
      }
    }

    final dates = _taskDatesToCreate();
    if (dates == null) return;

    if (dates.length > 1) {
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Create daily tasks'),
          content: Text(
            'This will create ${dates.length} tasks, one for each day from '
            '${TimeUtils.formatDate(dates.first.start)} to '
            '${TimeUtils.formatDate(dates.last.start)}.\n\n'
            'Each task starts and is due on that same day, and keeps the same '
            'name, staff, time and quantity.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: const Text('Create'),
            ),
          ],
        ),
      );
      if (confirmed != true || !mounted) return;
    }

    setState(() => _isLoading = true);

    final int? quantity = selectedPerformanceType == "Qty"
        ? int.tryParse(quantityController.text)
        : null;

    var created = 0;
    for (final day in dates) {
      final success = await SuperAdminService.createTask(
        task: nameController.text,
        description: descriController.text,
        priority: selectedPriority!,
        assignedAt: day.start,
        dueDate: day.due,
        goalCode: selectedGoalCode,
        performanceType: selectedPerformanceType,
        quantity: quantity,
        startTime: startTime != null ? formatTimeOfDay(startTime!) : null,
        endTime: endTime != null ? formatTimeOfDay(endTime!) : null,
        assignedToIds: _taskAssignedIds.toList(),
        quantitySplits: quantitySplits,
        allowSubtasks: _allowSubtasks,
        targetPercent: targetPercent,
        percentDirection:
            selectedPerformanceType == "Percent" ? _percentDirection : null,
      );
      if (!success) break;
      created++;
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (created == dates.length) {
      showTopMessage(
        created == 1
            ? "Task Created Succesfully"
            : "$created daily tasks created successfully",
        isError: false,
      );
      await Future.delayed(const Duration(seconds: 3));
      if (mounted) {
        context.read<DataRefreshNotifier>().refreshTasks();
        context.read<DataRefreshNotifier>().refreshGoals();
        Navigator.pop(context, true);
      }
    } else if (created > 0) {
      showTopMessage(
        "Created $created of ${dates.length} tasks. The rest failed.",
        isError: true,
      );
      context.read<DataRefreshNotifier>().refreshTasks();
    } else {
      showTopMessage("Failed to create Task", isError: true);
    }
  }

  DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

  /// One start/due pair. With daily repeat, one task per day from the start
  /// date through the "repeat until" date. Each of those tasks starts and is
  /// due on that same day.
  List<({DateTime start, DateTime due})>? _taskDatesToCreate() {
    final start = _day(createdDate!);
    if (!_repeatDaily) return [(start: createdDate!, due: dueDate!)];

    if (_repeatUntil == null) {
      showTopMessage("Choose the date to repeat until", isError: true);
      return null;
    }
    final until = _day(_repeatUntil!);
    if (until.isBefore(start)) {
      showTopMessage("Repeat until cannot be before the start date", isError: true);
      return null;
    }

    final days = until.difference(start).inDays + 1;
    if (days > 62) {
      showTopMessage("Repeat can create at most 62 daily tasks", isError: true);
      return null;
    }
    if (goalStartDate != null && start.isBefore(_day(goalStartDate!))) {
      showTopMessage("Start date cannot be before the goal start date", isError: true);
      return null;
    }
    if (goalDueDate != null && until.isAfter(_day(goalDueDate!))) {
      showTopMessage(
        "Repeat until cannot be after the goal due date",
        isError: true,
      );
      return null;
    }

    final dates = <({DateTime start, DateTime due})>[];
    for (var i = 0; i < days; i++) {
      final day = start.add(Duration(days: i));
      dates.add((start: day, due: day));
    }
    return dates;
  }

  Future<void> _pickRepeatUntil() async {
    final start = createdDate ?? DateTime.now();
    var first = _day(start);
    var last = DateTime(2100);
    if (goalDueDate != null) {
      last = _day(goalDueDate!);
      if (last.isBefore(first)) last = first;
    }
    final picked = await showDatePicker(
      context: context,
      initialDate: _repeatUntil ?? first,
      firstDate: first,
      lastDate: last,
    );
    if (picked == null) return;
    setState(() {
      _repeatUntil = picked;
      _repeatUntilController.text = TimeUtils.formatDate(picked);
    });
  }

  Widget _repeatDailyFields({required bool web}) {
    final toggle = SwitchListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: const Text(
        'Create this task again every day',
        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      subtitle: const Text(
        'From the start date until the repeat date, each task starts and is due on that same day.',
        style: TextStyle(fontSize: 12),
      ),
      value: _repeatDaily,
      onChanged: (value) => setState(() {
        _repeatDaily = value;
        if (value && createdDate != null) {
          dueDate = createdDate;
          dueDateController.text = TimeUtils.formatDate(createdDate!);
        }
        if (!value) {
          _repeatUntil = null;
          _repeatUntilController.clear();
        }
      }),
    );
    if (!_repeatDaily) return toggle;
    final until = web
        ? _webBox(
            'Repeat until',
            _webTapField(
              _repeatUntilController,
              'Select last date',
              Icons.event_repeat,
              _pickRepeatUntil,
            ),
          )
        : _labeled(
            'Repeat until',
            CustomFormWidgets.dateField(
              controller: _repeatUntilController,
              onTap: _pickRepeatUntil,
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [toggle, const SizedBox(height: 8), until],
    );
  }

  Future<void> selectDate(
    BuildContext context,
    TextEditingController controller,
    bool isCreated,
  ) async {
    DateTime initialDate = DateTime.now();
    DateTime firstDate = DateTime(2000);

    if (controller == goalDueController && goalStartDate != null) {
      firstDate = goalStartDate!;
      initialDate = goalStartDate!;
    }

    DateTime? picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: DateTime(2100),
    );

    if (picked != null) {
      controller.text =
          TimeUtils.formatDate(picked);

      setState(() {
        if (controller == goalStartController) {
          goalStartDate = picked;

          if (goalDueDate != null && goalDueDate!.isBefore(goalStartDate!)) {
            goalDueDate = null;
            goalDueController.clear();
          }
        } else if (controller == goalDueController) {
          goalDueDate = picked;
        }
        if (_goalType == 'Yearly') {
          _applyGeneratedMonths(force: _monthsWereGenerated || _subGoals.isEmpty);
        }
      });
    }
  }

  String formatTimeOfDay(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  Future<void> _createGoal() async {
    if (_taskOnly) {
      showTopMessage("Consultants can assign tasks only", isError: true);
      return;
    }
    if (goalTitleController.text.trim().isEmpty ||
        selectedPriority == null ||
        goalStartDate == null ||
        goalDueDate == null) {
      showTopMessage("Please fill the All Fields", isError: true);
      return;
    }

    if (goalDueDate!.isBefore(goalStartDate!)) {
      showTopMessage("Due date cannot be before start date", isError: true);
      return;
    }

    final goalIsQty = _goalPerformanceType == 'Qty';
    final goalIsPercent = _goalPerformanceType == 'Percent';

    final yearlyQuantityText = goalQuantityController.text.trim();
    int? targetQuantity;
    if (goalIsQty && yearlyQuantityText.isNotEmpty) {
      targetQuantity = int.tryParse(yearlyQuantityText);
      if (targetQuantity == null || targetQuantity <= 0) {
        showTopMessage("Enter a target quantity greater than 0", isError: true);
        return;
      }
    }

    double? goalTargetPercent;
    if (goalIsPercent) {
      goalTargetPercent = double.tryParse(goalPercentController.text.trim());
      if (goalTargetPercent == null || goalTargetPercent < 0) {
        showTopMessage("Enter a target % of 0 or more", isError: true);
        return;
      }
    }

    List<Map<String, dynamic>>? monthlyGoals;
    List<int>? assignedUserIds;
    List<int>? yearlyAssignedUserIds;

    if (_goalType == 'Yearly') {
      if (_yearlyAssignedIds.isEmpty) {
        showTopMessage(
          "Assign at least one hierarchical user to the yearly goal",
          isError: true,
        );
        return;
      }
      yearlyAssignedUserIds = _yearlyAssignedIds.toList();
      assignedUserIds = yearlyAssignedUserIds;

      if (_subGoals.isEmpty) {
        showTopMessage("Add at least one monthly sub-goal", isError: true);
        return;
      }

      var splitTotal = 0;
      final parentStart = DateTime(
        goalStartDate!.year,
        goalStartDate!.month,
        goalStartDate!.day,
      );
      final parentDue = DateTime(
        goalDueDate!.year,
        goalDueDate!.month,
        goalDueDate!.day,
      );

      for (var i = 0; i < _subGoals.length; i++) {
        final goal = _subGoals[i];
        if (goal.titleController.text.trim().isEmpty ||
            goal.startDate == null ||
            goal.dueDate == null ||
            goal.priority.trim().isEmpty) {
          showTopMessage("Fill all fields for sub-goal ${i + 1}", isError: true);
          return;
        }
        if (goal.dueDate!.isBefore(goal.startDate!)) {
          showTopMessage(
            "Sub-goal ${i + 1} due date cannot be before start date",
            isError: true,
          );
          return;
        }
        final start = DateTime(
          goal.startDate!.year,
          goal.startDate!.month,
          goal.startDate!.day,
        );
        final due = DateTime(
          goal.dueDate!.year,
          goal.dueDate!.month,
          goal.dueDate!.day,
        );
        if (start.isBefore(parentStart) || due.isAfter(parentDue)) {
          showTopMessage(
            "Sub-goal ${i + 1} dates must stay within the yearly dates",
            isError: true,
          );
          return;
        }
        if (goal.assignedUserIds.isEmpty) {
          showTopMessage(
            "Assign staff to sub-goal ${i + 1}",
            isError: true,
          );
          return;
        }
        final monthQuantityText =
            goalIsQty ? goal.quantityController.text.trim() : '';
        if (monthQuantityText.isNotEmpty) {
          final monthQuantity = int.tryParse(monthQuantityText);
          if (monthQuantity == null || monthQuantity <= 0) {
            showTopMessage(
              "Enter a quantity greater than 0 for sub-goal ${i + 1}",
              isError: true,
            );
            return;
          }
          splitTotal += monthQuantity;
        }
      }

      if (targetQuantity != null && splitTotal > targetQuantity) {
        showTopMessage(
          "Monthly quantities (${formatGoalQty(splitTotal)}) are more than the yearly target (${formatGoalQty(targetQuantity)})",
          isError: true,
        );
        return;
      }

      monthlyGoals = _subGoals.map((goal) {
        final item = <String, dynamic>{
          "title": goal.titleController.text.trim(),
          "priority": goal.priority,
          "startDate": goal.startDate!.toIso8601String(),
          "dueDate": goal.dueDate!.toIso8601String(),
          "assignedUserIds": goal.assignedUserIds.toList(),
        };
        final monthQuantity = goalIsQty
            ? int.tryParse(goal.quantityController.text.trim())
            : null;
        if (monthQuantity != null && monthQuantity > 0) {
          item["targetQuantity"] = monthQuantity;
        }
        return item;
      }).toList();
    } else {
      if (_monthlyAssignedIds.isEmpty) {
        showTopMessage("Assign at least one staff member", isError: true);
        return;
      }
      assignedUserIds = _monthlyAssignedIds.toList();
    }

    setState(() => _isLoading = true);

    String? error;
    try {
      error = await SuperAdminService.createGoal(
        goalType: _goalType,
        title: goalTitleController.text.trim(),
        priority: selectedPriority!,
        startDate: goalStartDate!,
        dueDate: goalDueDate!,
        targetQuantity: targetQuantity,
        performanceType: goalIsPercent ? 'Percent' : 'Default',
        targetPercent: goalTargetPercent,
        percentDirection: goalIsPercent ? _goalPercentDirection : null,
        assignedUserIds: assignedUserIds,
        yearlyAssignedUserIds: _goalType == 'Yearly' ? yearlyAssignedUserIds : null,
        monthlyGoals: _goalType == 'Yearly' ? monthlyGoals : null,
        sendParentGoalId: false,
        parentGoalId: null,
      );
    } catch (e) {
      debugPrint(e.toString());
      error = "Failed to create Goal";
    }

    if (!mounted) return;
    setState(() => _isLoading = false);

    if (error == null) {
      showTopMessage("Goal Created Successfully", isError: false);
      await Future.delayed(const Duration(seconds: 2));
      if (mounted) {
        context.read<DataRefreshNotifier>().refreshGoals();
        context.read<DataRefreshNotifier>().refreshTasks();
        Navigator.pop(context, true);
      }
    } else {
      showTopMessage(error, isError: true);
    }
  }

  Future<List<String>> _assigneeDepartments() async {
    final provided = widget.assignedDepartments
            ?.where((d) => d.trim().isNotEmpty)
            .toSet()
            .toList() ??
        [];
    if (provided.isNotEmpty) return provided;

    final departments = <String>{};
    for (final id in widget.assignedToIds) {
      try {
        final details = await SuperAdminService.getAdminDetails(id);
        if (details.department.trim().isNotEmpty) {
          departments.add(details.department);
        }
      } catch (_) {}
    }
    return departments.toList();
  }

  List<dynamic> _uniqueGoals(List<dynamic> goals) {
    final seen = <String>{};
    final unique = <dynamic>[];
    for (final goal in goals) {
      if (goal is! Map) continue;
      final code = (goal['goalCode'] ?? goal['code'] ?? '').toString();
      if (code.isEmpty || !seen.add(code)) continue;
      unique.add(goal);
    }
    return unique;
  }

  Future<List<dynamic>> _loadAssigneeGoals() async {
    final loaded = <dynamic>[];
    final departments = await _assigneeDepartments();

    if (departments.isNotEmpty) {
      final deptGoals = await Future.wait(
        departments.map((department) async {
          try {
            return await AdminService.getGoalsByDepartment(department);
          } catch (_) {
            return <dynamic>[];
          }
        }),
      );
      for (final list in deptGoals) {
        loaded.addAll(list);
      }
    }

    for (final userId in widget.assignedToIds) {
      try {
        loaded.addAll(await AdminService.getusergoalbyid(userId));
      } catch (_) {}
    }

    return loaded;
  }

  Future<void> loadGoals() async {
    if (mounted) setState(() => isGoalLoading = true);

    try {
      var loaded = await _loadAssigneeGoals();

      if (loaded.isEmpty) {
        try {
          loaded = await SuperAdminService.getGoalsname();
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() {
        goalsList = _uniqueGoals(loaded);

        if (selectedGoalCode != null && goalsList.isNotEmpty) {
          final matches = goalsList.where(
            (g) => g['goalCode'].toString() == selectedGoalCode,
          );
          if (matches.isNotEmpty) {
            final selectedGoal = matches.first;
            final start = selectedGoal['startDate'];
            final due = selectedGoal['dueDate'];
            if (start != null) goalStartDate = DateTime.tryParse(start.toString());
            if (due != null) goalDueDate = DateTime.tryParse(due.toString());
          }
        }
      });
    } catch (e) {
      if (mounted) showTopMessage("Failed to load goals");
    }

    if (mounted) setState(() => isGoalLoading = false);
  }

  @override
  Widget build(BuildContext context) {
    if (WebPushedChrome.isWeb(context)) return _webCreatePage();
    final web = WebPushedChrome.isWeb(context);
    return Scaffold(
      backgroundColor: WebPushedChrome.background(context),
      appBar: web
          ? null
          : AppBar(
        title: Text(isTask ? "Create Task" : "Create Goal"),
        leading: IconButton(
          onPressed: () {
            Navigator.pop(context);
          },
          icon: const Icon(Icons.arrow_back_ios),
        ),
      ),
      body: WebFormPage.adapt(
        context,
        title: isTask ? 'Create task' : 'Create goal',
        subtitle: 'Set the details, dates, and who it is assigned to',
        child: Stack(
        children: [
          // Main content
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 25),
                  if (!_taskOnly)
                  Center(
                    child: ToggleButtons(
                      borderRadius: BorderRadius.circular(10),
                      isSelected: [!isTask, isTask],
                      color: Theme.of(context).colorScheme.secondary,
                      selectedColor: Colors.white,
                      fillColor: Theme.of(context).colorScheme.secondary,
                      onPressed: (index) {
                        setState(() {
                          isTask = index == 1; // Task is index 1
                        });
                      },
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(horizontal: 25),
                          child: Text(
                            "Goal",
                            style: TextStyle(
                              color: !isTask
                                  ? Colors.white
                                  : Theme.of(context).colorScheme.secondary,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 25),
                          child: Text(
                            "Task",
                            style: TextStyle(
                              color: !isTask
                                  ? Theme.of(context).colorScheme.secondary
                                  : Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),
                  isTask ? _taskForm() : _goalForm(),
                  const SizedBox(height: 30),
                  Center(
                    child: AppButton(
                      text: "Create",
                      isLoading: _isLoading,
                      onPressed: () {
                        if (isTask || _taskOnly) {
                          _createTask();
                        } else {
                          _createGoal();
                        }
                      },
                      color: Theme.of(context).colorScheme.secondary,
                      txtcolor: Theme.of(context).colorScheme.onPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
          // Top message
          if (_topMessage != null)
            AnimatedPositioned(
              top: _showTopMessage ? 40 : -120,
              left: 16,
              right: 16,
              duration: const Duration(milliseconds: 300),
              child: Msgsnackbar(
                context,
                message: _topMessage!,
                isError: _isErrorMessage,
              ),
            ),
        ],
      ),
      ),
    );
  }

  Widget _webCreatePage() {
    final yearly = _goalType == 'Yearly';
    return Scaffold(
      backgroundColor: WebTheme.canvasOf(context),
      body: Stack(
        children: [
          Padding(
            padding: AppLayout.pagePadding(context),
            child: Column(
              children: [
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Back',
                      visualDensity: VisualDensity.compact,
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(Icons.arrow_back, size: 18, color: WebTheme.brand),
                    ),
                    Text(
                      isTask ? 'Create task' : 'Create goal',
                      style: TextStyle(
                        color: WebTheme.brand,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 16),
                    if (!_taskOnly) _webModeSwitch(),
                    const Spacer(),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: WebTheme.brand,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                      ),
                      onPressed: _isLoading
                          ? null
                          : () {
                              if (isTask || _taskOnly) {
                                _createTask();
                              } else {
                                _createGoal();
                              }
                            },
                      child: Text(_isLoading ? 'Saving' : 'Create'),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Expanded(
                  child: Align(
                    alignment: Alignment.topCenter,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 920),
                      child: SingleChildScrollView(
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
                          decoration: BoxDecoration(
                            color: WebTheme.surfaceOf(context),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: WebTheme.lineOf(context)),
                          ),
                          child: isTask ? _webTaskForm() : _webGoalForm(yearly),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_topMessage != null)
            AnimatedPositioned(
              top: _showTopMessage ? 8 : -120,
              left: 16,
              right: 16,
              duration: const Duration(milliseconds: 300),
              child: Msgsnackbar(
                context,
                message: _topMessage!,
                isError: _isErrorMessage,
              ),
            ),
        ],
      ),
    );
  }

  Widget _webModeSwitch() {
    return Container(
      height: 38,
      decoration: BoxDecoration(
        color: WebTheme.brandSoftOf(context),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _webMode('Goal', !isTask, () => setState(() => isTask = false)),
          _webMode('Task', isTask, () => setState(() => isTask = true)),
        ],
      ),
    );
  }

  Widget _webMode(String title, bool selected, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? WebTheme.brand : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : WebTheme.inkOf(context),
          ),
        ),
      ),
    );
  }

  Widget _webPair(Widget left, Widget right) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: left),
          const SizedBox(width: 16),
          Expanded(child: right),
        ],
      ),
    );
  }

  Widget _webBox(String label, Widget child) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: WebTheme.mutedOf(context),
          ),
        ),
        const SizedBox(height: 6),
        child,
      ],
    );
  }

  InputDecoration _webDecoration(String hint, {IconData? icon}) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: WebTheme.brand.withValues(alpha: 0.4)),
    );
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(fontSize: 14, color: WebTheme.mutedOf(context)),
      isDense: true,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      suffixIcon: icon == null
          ? null
          : Icon(icon, size: 18, color: WebTheme.brand),
      suffixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      enabledBorder: border,
      focusedBorder: border.copyWith(
        borderSide: BorderSide(color: WebTheme.brand),
      ),
    );
  }

  Widget _webText(
    TextEditingController controller,
    String hint, {
    int lines = 1,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      maxLines: lines,
      keyboardType: keyboard,
      inputFormatters: formatters,
      onChanged: onChanged,
      style: TextStyle(fontSize: 14, color: WebTheme.inkOf(context)),
      decoration: _webDecoration(hint),
    );
  }

  Widget _webTapField(
    TextEditingController controller,
    String hint,
    IconData icon,
    VoidCallback onTap,
  ) {
    return TextField(
      controller: controller,
      readOnly: true,
      onTap: onTap,
      style: TextStyle(fontSize: 14, color: WebTheme.brand, fontWeight: FontWeight.w600),
      decoration: _webDecoration(hint, icon: icon),
    );
  }

  Widget _webDrop(
    String? value,
    List<String> items,
    ValueChanged<String?> onChanged, {
    bool chips = false,
    Map<String, String>? labels,
    String hint = 'Select',
  }) {
    if (chips) {
      return CustomFormWidgets.choiceChips(
        context: context,
        value: value,
        items: items,
        onChanged: onChanged,
        colors: items.contains('High')
            ? CustomFormWidgets.priorityColors
            : null,
        labels: labels,
      );
    }
    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: WebTheme.brand.withValues(alpha: 0.4)),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: items.contains(value) ? value : null,
          hint: Text(
            hint,
            style: TextStyle(fontSize: 14, color: WebTheme.mutedOf(context)),
          ),
          isExpanded: true,
          dropdownColor: WebTheme.surfaceOf(context),
          iconEnabledColor: WebTheme.brandOf(context),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: WebTheme.inkOf(context),
          ),
          items: items
              .map(
                (item) => DropdownMenuItem(
                  value: item,
                  child: Text(
                    labels?[item] ?? item,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: WebTheme.inkOf(context),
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

  Widget _webStaff(VoidCallback onAdd, Set<int> ids, {String? emptyLabel}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Staff',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: WebTheme.mutedOf(context),
              ),
            ),
            const Spacer(),
            TextButton.icon(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: onAdd,
              icon: Icon(Icons.person_add_alt_1, size: 18, color: WebTheme.brand),
              label: Text(
                'Add',
                style: TextStyle(fontSize: 14, color: WebTheme.brand, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        _assignedStaffBox(ids: ids, emptyLabel: emptyLabel ?? 'No staff assigned'),
      ],
    );
  }

  Widget _webTaskForm() {
    return Column(
      children: [
        _webPair(
          _webBox('Task name', _webText(nameController, 'Enter task name')),
          _webBox('Goal', _goalSelectField()),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _webBox(
            'Description',
            _webText(descriController, 'Enter task description', lines: 3),
          ),
        ),
        _webPair(
          _webBox(
            'Start date',
            _webTapField(
              createdDateController,
              'Select start date',
              Icons.calendar_today,
              () => _selectDate(context, createdDateController, true),
            ),
          ),
          _repeatDaily
              ? _webBox(
                  'Due date',
                  _webTapField(
                    dueDateController,
                    'Same as each day',
                    Icons.calendar_today,
                    () {},
                  ),
                )
              : _webBox(
                  'Due date',
                  _webTapField(
                    dueDateController,
                    'Select due date',
                    Icons.calendar_today,
                    () => _selectDate(context, dueDateController, false),
                  ),
                ),
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: _repeatDailyFields(web: true),
        ),
        _webPair(
          _webBox(
            'Start time',
            _webTapField(
              startTimeController,
              'Select start time (optional)',
              Icons.access_time,
              () => _pickTime(isStart: true),
            ),
          ),
          _webBox(
            'Due time',
            _webTapField(
              endTimeController,
              'Select due time (optional)',
              Icons.access_time,
              () => _pickTime(isStart: false),
            ),
          ),
        ),
        _webPair(
          _webBox(
            'Select performance type',
            _webDrop(selectedPerformanceType, const ['Default', 'Qty', 'Percent'], (v) {
              setState(() {
                selectedPerformanceType = v ?? 'Default';
                if (selectedPerformanceType != 'Qty') {
                  quantityController.clear();
                  _quantityShares.clear();
                }
                if (selectedPerformanceType != 'Percent') {
                  percentTargetController.clear();
                }
              });
            }, labels: CustomFormWidgets.performanceLabels, hint: 'Select performance type'),
          ),
          _webBox(
            'Select priority',
            _webDrop(selectedPriority, const ['Normal', 'Medium', 'High'], (v) {
              setState(() => selectedPriority = v);
            }, chips: true),
          ),
        ),
        if (selectedPerformanceType == 'Qty') ...[
          _webBox('Target quantity', _webText(quantityController, 'Enter quantity', keyboard: TextInputType.number, formatters: [FilteringTextInputFormatter.digitsOnly], onChanged: (_) => setState(() {}))),
          const SizedBox(height: 6),
          _quantitySplitSection(),
        ],
        if (selectedPerformanceType == 'Percent')
          _webPair(
            _webBox(
              'Should the percentage incline or decline?',
              _webDrop(_percentDirection, const ['Incline', 'Decline'], (v) {
                setState(() => _percentDirection = v ?? 'Incline');
              }, chips: true),
            ),
            _webBox(
              'Target percentage',
              _webText(
                percentTargetController,
                'Enter target percentage, e.g. 12',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                formatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
        const SizedBox(height: 4),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            'Allow subtasks',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: WebTheme.inkOf(context),
            ),
          ),
          subtitle: Text(
            'Assignees add dated subtasks; main task completes only after all are done.',
            style: TextStyle(
              fontSize: 11,
              color: WebTheme.inkOf(context).withValues(alpha: 0.65),
            ),
          ),
          value: _allowSubtasks,
          onChanged: (v) => setState(() => _allowSubtasks = v),
        ),
        const SizedBox(height: 4),
        _webStaff(
          () => _pickUsers(_taskAssignedIds, title: 'Assign members'),
          _taskAssignedIds,
        ),
      ],
    );
  }

  Widget _webGoalForm(bool yearly) {
    return Column(
      children: [
        _webPair(
          _webBox(
            'Goal type',
            _webDrop(_goalType, const ['Monthly', 'Yearly'], (v) {
              if (v != null) _setGoalType(v);
            }, chips: true),
          ),
          _webBox('Goal title', _webText(goalTitleController, 'Enter goal title')),
        ),
        _webPair(
          _webBox(
            'Start date',
            _webTapField(
              goalStartController,
              'Select start date',
              Icons.calendar_today,
              () => selectDate(context, goalStartController, true),
            ),
          ),
          _webBox(
            'Due date',
            _webTapField(
              goalDueController,
              'Select due date',
              Icons.calendar_today,
              () => selectDate(context, goalDueController, false),
            ),
          ),
        ),
        _webPair(
          _webBox(
            'Select priority',
            _webDrop(selectedPriority, const ['Normal', 'Medium', 'High'], (v) {
              setState(() => selectedPriority = v);
            }, chips: true),
          ),
          _webBox(
            'Select performance type',
            _webDrop(_goalPerformanceType, const ['Default', 'Qty', 'Percent'], (v) {
              setState(() {
                _goalPerformanceType = v ?? 'Default';
                if (_goalPerformanceType != 'Qty') goalQuantityController.clear();
                if (_goalPerformanceType != 'Percent') goalPercentController.clear();
              });
            }, labels: CustomFormWidgets.performanceLabels, hint: 'Select performance type'),
          ),
        ),
        if (_goalPerformanceType == 'Qty')
          _webBox(
            yearly ? 'Yearly target quantity' : 'Target quantity',
            _webText(
              goalQuantityController,
              'Enter target quantity (optional)',
              keyboard: TextInputType.number,
              formatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() {}),
            ),
          ),
        if (_goalPerformanceType == 'Percent')
          _webPair(
            _webBox(
              'Should the percentage incline or decline?',
              _webDrop(_goalPercentDirection, const ['Incline', 'Decline'], (v) {
                setState(() => _goalPercentDirection = v ?? 'Incline');
              }, chips: true),
            ),
            _webBox(
              'Target percentage',
              _webText(
                goalPercentController,
                'Enter target percentage, e.g. 12',
                keyboard: const TextInputType.numberWithOptions(decimal: true),
                formatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}')),
                ],
                onChanged: (_) => setState(() {}),
              ),
            ),
          ),
        const SizedBox(height: 14),
        _webStaff(
          () => yearly
              ? _pickUsers(
                  _yearlyAssignedIds,
                  title: 'Assign yearly users',
                  users: _yearlyAssignableUsers,
                )
              : _pickUsers(_monthlyAssignedIds, title: 'Assign staff'),
          yearly ? _yearlyAssignedIds : _monthlyAssignedIds,
          emptyLabel: yearly ? 'No users assigned' : 'No staff assigned',
        ),
        if (yearly) ...[
          const SizedBox(height: 8),
          _yearlyBreakdown(),
        ],
      ],
    );
  }

  Widget _quantitySplitSection() {
    final taskQuantity = int.tryParse(quantityController.text.trim()) ?? 0;
    var splitTotal = 0;
    for (final share in _quantityShares) {
      splitTotal += int.tryParse(share.quantityController.text.trim()) ?? 0;
    }
    final left = taskQuantity - splitTotal;
    final status = _quantityShares.isEmpty
        ? "Optional"
        : left == 0
            ? "${formatGoalQty(splitTotal)} of ${formatGoalQty(taskQuantity)}"
            : left > 0
                ? "${formatGoalQty(left)} left"
                : "${formatGoalQty(left.abs())} over";
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              "Shares",
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade600,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              status,
              style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
            ),
            const Spacer(),
            TextButton(
              onPressed: () {
                setState(() => _quantityShares.add(_QuantityShare()));
              },
              child: const Text("Add share"),
            ),
          ],
        ),
        for (var i = 0; i < _quantityShares.length; i++) _quantityShareRow(i),
      ],
    );
  }

  Widget _quantityShareRow(int index) {
    final share = _quantityShares[index];
    final brand = Theme.of(context).colorScheme.secondary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 62,
                child: Text(
                  "Share ${index + 1}",
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              SizedBox(
                width: 72,
                child: TextField(
                  controller: share.quantityController,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    hintText: "Qty",
                    hintStyle: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade500,
                    ),
                    isDense: true,
                    filled: true,
                    fillColor: _softFill(),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide(color: brand),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () => _pickUsers(
                      share.memberIds,
                      title: "Assign staff",
                      mirrorOnTask: true,
                    ),
                    icon: Icon(Icons.person_add_alt_1, size: 18, color: brand),
                    label: Text(
                      "Assign staff",
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: brand, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: "Remove share",
                onPressed: () {
                  setState(() {
                    final removed = _quantityShares.removeAt(index);
                    final dropped = removed.memberIds.toList();
                    removed.dispose();
                    _syncShareMembers(dropped);
                  });
                },
                icon: Icon(Icons.close, size: 16, color: Colors.grey.shade600),
              ),
            ],
          ),
          if (share.memberIds.isEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 62, top: 2),
              child: Text(
                "No members",
                style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(left: 62, top: 6),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: share.memberIds.map((id) {
                  return InputChip(
                    label: Text(
                      _userLabel(id),
                      style: const TextStyle(
                        color: Colors.black,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                    visualDensity: VisualDensity.compact,
                    onDeleted: () => setState(() {
                      share.memberIds.remove(id);
                      _syncShareMembers([id]);
                    }),
                    deleteIcon: const Icon(
                      Icons.close,
                      size: 14,
                      color: Colors.black54,
                    ),
                    backgroundColor: brand.withValues(alpha: 0.08),
                    side: BorderSide(color: brand.withValues(alpha: 0.3)),
                  );
                }).toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _taskForm() {
    if (selectedGoalCode != null &&
        goalsList.isNotEmpty &&
        !goalsList.any((g) => g['goalCode'].toString() == selectedGoalCode)) {
      selectedGoalCode = null;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 20),
        CustomFormWidgets.label(context, "Task Name"),
        const SizedBox(height: 8),
        CustomFormWidgets.textField(
          context,
          nameController,
          hint: "Enter task name",
        ),

        const SizedBox(height: 20),
        _row2(
          _labeled(
            "Select performance type",
            CustomFormWidgets.dropdown(
              context: context,
              value: selectedPerformanceType,
              items: ["Default", "Qty", "Percent"],
              labels: CustomFormWidgets.performanceLabels,
              onChanged: (v) => setState(() {
                selectedPerformanceType = v ?? "Default";
                if (selectedPerformanceType != "Qty") {
                  quantityController.clear();
                  _quantityShares.clear();
                }
                if (selectedPerformanceType != "Percent") {
                  percentTargetController.clear();
                }
              }),
              hint: "Select performance type",
            ),
          ),
          _labeled(
            "Select priority",
            CustomFormWidgets.dropdown(
              context: context,
              value: selectedPriority,
              items: ["Normal", "Medium", "High"],
          chips: true,
              onChanged: (v) => setState(() => selectedPriority = v),
              hint: "Select priority",
            ),
          ),
        ),
        if (selectedPerformanceType == "Qty") ...[
          const SizedBox(height: 20),
          CustomFormWidgets.label(context, "Target quantity"),
          const SizedBox(height: 8),
          CustomFormWidgets.textField(
            context,
            quantityController,
            hint: "Enter quantity",
            maxLines: 1,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: 12),
          _quantitySplitSection(),
        ],
        if (selectedPerformanceType == "Percent") ...[
          const SizedBox(height: 20),
          _row2(
            _labeled(
              "Should the percentage incline or decline?",
              CustomFormWidgets.dropdown(
                context: context,
                value: _percentDirection,
                items: ["Incline", "Decline"],
                chips: true,
                onChanged: (v) =>
                    setState(() => _percentDirection = v ?? "Incline"),
                hint: "Select direction",
              ),
            ),
            _labeled(
              "Target percentage",
              CustomFormWidgets.textField(
                context,
                percentTargetController,
                hint: "Enter target percentage, e.g. 12",
                maxLines: 1,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
              ),
            ),
          ),
        ],

        const SizedBox(height: 12),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(
            'Allow subtasks',
            style: Theme.of(context).textTheme.titleSmall,
          ),
          subtitle: const Text(
            'Assignees add dated subtasks; complete main task manually after all subtasks are done.',
          ),
          value: _allowSubtasks,
          onChanged: (v) => setState(() => _allowSubtasks = v),
        ),

        const SizedBox(height: 20),
        Row(
          children: [
            Expanded(
              child: CustomFormWidgets.label(context, "Assigned members"),
            ),
            IconButton(
              tooltip: "Add members",
              onPressed: () => _pickUsers(
                _taskAssignedIds,
                title: "Assign members",
              ),
              icon: Icon(
                Icons.person_add_alt_1,
                color: Theme.of(context).colorScheme.secondary,
              ),
            ),
          ],
        ),
        _assignedStaffBox(ids: _taskAssignedIds),
        const SizedBox(height: 20),
        CustomFormWidgets.label(context, "Description"),
        const SizedBox(height: 8),
        CustomFormWidgets.textField(
          context,
          descriController,
          hint: "Enter description",
          maxLines: 4,
        ),
        const SizedBox(height: 20),
        CustomFormWidgets.label(context, "Select Goal"),
        const SizedBox(height: 8),

        _goalSelectField(),

        const SizedBox(height: 20),
        _row2(
          _labeled(
            "Start Date",
            CustomFormWidgets.dateField(
              controller: createdDateController,
              onTap: () => _selectDate(context, createdDateController, true),
            ),
          ),
          _labeled(
            "Due Date",
            CustomFormWidgets.dateField(
              controller: dueDateController,
              onTap: _repeatDaily
                  ? null
                  : () => _selectDate(context, dueDateController, false),
              enabled: !_repeatDaily,
            ),
          ),
        ),

        const SizedBox(height: 12),
        _repeatDailyFields(web: false),

        const SizedBox(height: 20),
        _row2(
          _labeled(
            "Start Time",
            CustomFormWidgets.timeField(
              controller: startTimeController,
              onTap: () => _pickTime(isStart: true),
            ),
            optional: true,
          ),
          _labeled(
            "Due Time",
            CustomFormWidgets.timeField(
              controller: endTimeController,
              onTap: () => _pickTime(isStart: false),
            ),
            optional: true,
          ),
        ),
      ],
    );
  }

  Widget _row2(Widget left, Widget right) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: left),
        const SizedBox(width: 12),
        Expanded(child: right),
      ],
    );
  }

  Widget _labeled(String label, Widget child, {bool optional = false}) {
    final labelStyle = optional
        ? Theme.of(context).textTheme.headlineLarge?.copyWith(
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          )
        : Theme.of(context).textTheme.headlineLarge;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: label,
            style: labelStyle,
            children: optional
                ? [
                    TextSpan(
                      text: "  Optional",
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey.shade500,
                      ),
                    ),
                  ]
                : null,
          ),
        ),
        const SizedBox(height: 8),
        child,
      ],
    );
  }

  Future<void> _pickTime({required bool isStart}) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
      builder: (context, child) {
        final theme = Theme.of(context);
        if (theme.brightness == Brightness.dark) return child!;
        return Theme(
          data: theme.copyWith(
            colorScheme: ColorScheme.light(
              primary: theme.colorScheme.secondary,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: Colors.black,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        startTime = picked;
        startTimeController.text = TimeUtils.formatTime12(
          "${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}",
        );
      } else {
        endTime = picked;
        endTimeController.text = TimeUtils.formatTime12(
          "${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}",
        );
      }
    });
  }

  Widget _goalForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _goalTypeField(),
        const SizedBox(height: 20),
        CustomFormWidgets.label(context, "Goal Title"),
        const SizedBox(height: 8),
        CustomFormWidgets.textField(
          context,
          goalTitleController,
          hint: "Enter goal title",
        ),
        const SizedBox(height: 20),
        _row2(
          _labeled(
            "Start Date",
            CustomFormWidgets.dateField(
              controller: goalStartController,
              onTap: () => selectDate(context, goalStartController, true),
            ),
          ),
          _labeled(
            "Due Date",
            CustomFormWidgets.dateField(
              controller: goalDueController,
              onTap: () => selectDate(context, goalDueController, false),
            ),
          ),
        ),
        const SizedBox(height: 20),
        CustomFormWidgets.label(
          context,
          _goalType == 'Yearly' ? "Select yearly priority" : "Select priority",
        ),
        const SizedBox(height: 8),
        CustomFormWidgets.dropdown(
          context: context,
          value: selectedPriority,
          items: ["Normal", "Medium", "High"],
          chips: true,
          onChanged: (v) => setState(() => selectedPriority = v),
          hint: "Select priority",
        ),
        const SizedBox(height: 20),
        _labeled(
          "Select performance type",
          CustomFormWidgets.dropdown(
            context: context,
            value: _goalPerformanceType,
            items: ["Default", "Qty", "Percent"],
              labels: CustomFormWidgets.performanceLabels,
            onChanged: (v) => setState(() {
              _goalPerformanceType = v ?? "Default";
              if (_goalPerformanceType != "Qty") goalQuantityController.clear();
              if (_goalPerformanceType != "Percent") goalPercentController.clear();
            }),
            hint: "Select performance type",
          ),
        ),
        if (_goalPerformanceType == "Qty") ...[
          const SizedBox(height: 20),
          _labeled(
            _goalType == 'Yearly' ? "Yearly target quantity" : "Target quantity",
            _quantityInput(goalQuantityController),
            optional: true,
          ),
        ],
        if (_goalPerformanceType == "Percent") ...[
          const SizedBox(height: 20),
          _row2(
            _labeled(
              "Should the percentage incline or decline?",
              CustomFormWidgets.dropdown(
                context: context,
                value: _goalPercentDirection,
                items: ["Incline", "Decline"],
                chips: true,
                onChanged: (v) =>
                    setState(() => _goalPercentDirection = v ?? "Incline"),
                hint: "Select direction",
              ),
            ),
            _labeled(
              "Target percentage",
              CustomFormWidgets.textField(
                context,
                goalPercentController,
                hint: "Enter target percentage, e.g. 12",
                maxLines: 1,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
              ),
            ),
          ),
        ],
        const SizedBox(height: 22),
        if (_goalType == 'Monthly') ...[
          Row(
            children: [
              Expanded(
                child: CustomFormWidgets.label(context, "Assigned staff"),
              ),
              IconButton(
                tooltip: 'Add staff',
                onPressed: () => _pickUsers(
                  _monthlyAssignedIds,
                  title: 'Assign staff',
                ),
                icon: Icon(
                  Icons.add,
                  color: Theme.of(context).colorScheme.secondary,
                ),
              ),
            ],
          ),
          _assignedStaffBox(ids: _monthlyAssignedIds),
        ] else ...[
          Row(
            children: [
              Expanded(
                child: CustomFormWidgets.label(context, "Yearly assigned users"),
              ),
              IconButton(
                tooltip: 'Add users',
                onPressed: () => _pickUsers(
                  _yearlyAssignedIds,
                  title: 'Assign yearly users',
                  users: _yearlyAssignableUsers,
                ),
                icon: Icon(
                  Icons.add,
                  color: Theme.of(context).colorScheme.secondary,
                ),
              ),
            ],
          ),
          _assignedStaffBox(
            ids: _yearlyAssignedIds,
            emptyLabel: 'No hierarchical users assigned',
          ),
          const SizedBox(height: 22),
          _yearlyBreakdown(),
        ],
      ],
    );
  }

  Widget _goalTypeField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        CustomFormWidgets.label(context, "Goal Type"),
        const SizedBox(height: 8),
        CustomFormWidgets.dropdown(
          context: context,
          value: _goalType,
          items: const ["Monthly", "Yearly"],
          onChanged: (v) {
            if (v != null) _setGoalType(v);
          },
          hint: "Select Goal Type",
        ),
     
      ],
    );
  }

  Widget _yearlyBreakdown() {
    final brand = Theme.of(context).colorScheme.secondary;
    final canGenerate = goalStartDate != null && goalDueDate != null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Monthly breakdown',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
              ),
            ),
            if (_subGoals.isNotEmpty)
              Text(
                '${_subGoals.length} months',
                style: TextStyle(
                  color: brand,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
          ],
        ),
        const SizedBox(height: 8),
        if (_goalPerformanceType == 'Qty') ...[
          _quantitySummary(),
          const SizedBox(height: 8),
        ],
        if (!canGenerate)
          _hintBox('Pick start and due dates. Months will be created for you.')
        else if (_subGoals.isEmpty)
          _hintBox('Tap Generate months to create one goal per month.')
        else
          ...List.generate(_subGoals.length, (index) {
            return _monthRow(index, _subGoals[index]);
          }),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (canGenerate && _subGoals.isEmpty)
              ActionChip(
                avatar: Icon(Icons.auto_awesome, size: 16, color: brand),
                label: const Text('Generate months'),
                onPressed: () {
                  setState(() => _applyGeneratedMonths(force: true));
                },
              ),
            ActionChip(
              avatar: Icon(Icons.add, size: 18, color: Colors.white),
              label: const Text('Add month'),
              onPressed: canGenerate
                  ? () {
                      setState(() {
                        _monthsWereGenerated = false;
                        _subGoals.add(_newSubGoal());
                      });
                    }
                  : null,
            ),
          ],
        ),
      ],
    );
  }

  Widget _quantityInput(TextEditingController controller) {
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      onChanged: (_) => setState(() {}),
      style: Theme.of(context).textTheme.headlineMedium,
      decoration: InputDecoration(
        hintText: "Enter quantity",
        hintStyle: TextStyle(
          color: Colors.grey.shade500,
          fontWeight: FontWeight.w500,
        ),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          vertical: 12,
          horizontal: 12,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: AppLayout.isMobile(context)
                ? const Color.fromARGB(255, 25, 77, 38)
                : WebTheme.brand,
          ),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(
            color: AppLayout.isMobile(context)
                ? const Color.fromARGB(255, 25, 77, 38)
                : WebTheme.brand,
          ),
        ),
      ),
    );
  }

  Widget _quantitySummary() {
    final target = int.tryParse(goalQuantityController.text.trim());
    final hasTarget = target != null && target > 0;
    final split = _subGoals.fold<int>(0, (total, goal) {
      return total + (int.tryParse(goal.quantityController.text.trim()) ?? 0);
    });
    final left = hasTarget ? target - split : null;
    final remaining = left ?? 0;
    final over = left != null && left < 0;
    final fraction = hasTarget ? (split / target).clamp(0.0, 1.0) : 0.0;
    final brand = Theme.of(context).colorScheme.secondary;
    final barColor = over ? Theme.of(context).colorScheme.error : brand;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _softFill(),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _summaryFigure(
                  "Target",
                  hasTarget ? formatGoalQty(target) : "0",
                ),
              ),
              Expanded(
                child: _summaryFigure("Assigned", formatGoalQty(split)),
              ),
              Expanded(
                child: _summaryFigure(
                  over ? "Over" : "Left",
                  left == null
                      ? "0"
                      : formatGoalQty(over ? remaining.abs() : remaining),
                  emphasize: over,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              minHeight: 6,
              value: hasTarget ? fraction : 0,
              backgroundColor: Colors.grey.shade300,
              color: barColor,
            ),
          ),
          if (hasTarget) ...[
            const SizedBox(height: 6),
            Text(
              over
                  ? "Monthly quantities are ${formatGoalQty(remaining.abs())} over the yearly target."
                  : remaining == 0
                      ? "The full yearly quantity is split across the months."
                      : "${formatGoalQty(remaining)} is still not assigned to a month.",
              style: TextStyle(
                fontSize: 12,
                height: 1.3,
                color: over
                    ? Theme.of(context).colorScheme.error
                    : Colors.grey.shade700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryFigure(String label, String value, {bool emphasize = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: emphasize ? Theme.of(context).colorScheme.error : null,
          ),
        ),
      ],
    );
  }

  Widget _hintBox(String text) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _softFill(),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 13, color: Colors.grey.shade700, height: 1.35),
      ),
    );
  }

  Widget _monthRow(int index, _MonthlySubGoal goal) {
    final brand = Theme.of(context).colorScheme.secondary;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 6, 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 12,
                backgroundColor: brand.withValues(alpha: 0.12),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: brand,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: TextField(
                  controller: goal.titleController,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: const InputDecoration(
                    hintText: 'Month title',
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 6),
                  ),
                ),
              ),
              if (_subGoals.length > 1)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: 'Remove',
                  onPressed: () {
                    setState(() {
                      _monthsWereGenerated = false;
                      final removed = _subGoals.removeAt(index);
                      removed.dispose();
                    });
                  },
                  icon: Icon(Icons.close, size: 18, color: Colors.grey.shade600),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: _miniDate(
                  goal.startDate,
                  onTap: () => _selectSubGoalDate(goal, isStart: true),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text('-', style: TextStyle(color: Colors.grey.shade600)),
              ),
              Expanded(
                child: _miniDate(
                  goal.dueDate,
                  onTap: () => _selectSubGoalDate(goal, isStart: false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (_goalPerformanceType == 'Qty') ...[
          Align(
            alignment: Alignment.centerLeft,
            child: Text.rich(
              TextSpan(
                text: "Quantity",
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.grey.shade600,
                ),
                children: [
                  TextSpan(
                    text: "  Optional",
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      color: Colors.grey.shade500,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: goal.quantityController,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            onChanged: (_) => setState(() {}),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
            decoration: InputDecoration(
              hintText: "Enter quantity",
              hintStyle: TextStyle(
                color: Colors.grey.shade500,
                fontWeight: FontWeight.w500,
              ),
              isDense: true,
              filled: true,
              fillColor: _softFill(),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 10,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                  color: Theme.of(context).colorScheme.secondary,
                ),
              ),
            ),
          ),
          ],
          const SizedBox(height: 10),
          _monthPriority(goal),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Assigned staff',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade600,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Add staff',
                visualDensity: VisualDensity.compact,
                onPressed: () => _pickUsers(
                  goal.assignedUserIds,
                  title: goal.titleController.text.trim().isEmpty
                      ? 'Assign month ${index + 1}'
                      : 'Assign ${goal.titleController.text.trim()}',
                ),
                icon: Icon(Icons.add, color: brand),
              ),
            ],
          ),
          _assignedStaffBox(ids: goal.assignedUserIds),
        ],
      ),
    );
  }

  Widget _monthPriority(_MonthlySubGoal goal) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Select month priority',
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade700,
          ),
        ),
        const SizedBox(height: 6),
        CustomFormWidgets.choiceChips(
          context: context,
          value: goal.priority,
          items: const ["Normal", "Medium", "High"],
          colors: CustomFormWidgets.priorityColors,
          onChanged: (value) {
            if (value == null) return;
            setState(() => goal.priority = value);
          },
        ),
      ],
    );
  }

  Widget _miniDate(DateTime? date, {required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: _softFill(),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Icon(Icons.event, size: 16, color: Colors.grey.shade700),
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                date == null ? 'Date' : _friendlyDate(date),
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: date == null ? Colors.grey.shade500 : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _assignedStaffBox({
    required Set<int> ids,
    String emptyLabel = 'No staff assigned',
  }) {
    final ink = WebTheme.inkOf(context);

    if (_loadingUsers) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 10),
        child: LinearProgressIndicator(minHeight: 2),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: WebTheme.lineOf(context)),
      ),
      child: ids.isEmpty
          ? Text(
              emptyLabel,
              style: TextStyle(
                fontSize: 13,
                color: WebTheme.mutedOf(context),
              ),
            )
          : Wrap(
              spacing: 8,
              runSpacing: 8,
              children: ids.map((id) {
                return InputChip(
                  label: Text(
                    _userLabel(id),
                    style: TextStyle(
                      color: ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onDeleted: () => setState(() {
                    ids.remove(id);
                    if (identical(ids, _taskAssignedIds)) {
                      for (final share in _quantityShares) {
                        share.memberIds.remove(id);
                      }
                    }
                  }),
                  deleteIcon: Icon(Icons.close, size: 16, color: WebTheme.mutedOf(context)),
                  backgroundColor: WebTheme.brandSoftOf(context),
                  side: BorderSide(color: WebTheme.lineOf(context)),
                );
              }).toList(),
            ),
    );
  }

  Future<void> _selectSubGoalDate(
    _MonthlySubGoal goal, {
    required bool isStart,
  }) async {
    if (goalStartDate == null || goalDueDate == null) {
      showTopMessage("Set yearly start and due dates first", isError: true);
      return;
    }
    DateTime firstDate = goalStartDate ?? DateTime(2000);
    DateTime lastDate = goalDueDate ?? DateTime(2100);
    if (!isStart && goal.startDate != null && goal.startDate!.isAfter(firstDate)) {
      firstDate = goal.startDate!;
    }

    DateTime initialDate = isStart
        ? (goal.startDate ?? firstDate)
        : (goal.dueDate ?? goal.startDate ?? firstDate);

    if (initialDate.isBefore(firstDate)) initialDate = firstDate;
    if (initialDate.isAfter(lastDate)) initialDate = lastDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked == null) return;

    setState(() {
      if (isStart) {
        goal.startDate = picked;
        goal.startController.text = _formatGoalDate(picked);
        if (goal.dueDate != null && goal.dueDate!.isBefore(picked)) {
          goal.dueDate = null;
          goal.dueController.clear();
        }
      } else {
        goal.dueDate = picked;
        goal.dueController.text = _formatGoalDate(picked);
      }
    });
  }
}

String _formatGoalDate(DateTime date) {
  return "${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}";
}

String _friendlyDate(DateTime date) {
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${date.day} ${months[date.month - 1]} ${date.year}';
}

String _monthName(int month) {
  const months = [
    'January', 'February', 'March', 'April', 'May', 'June',
    'July', 'August', 'September', 'October', 'November', 'December',
  ];
  return months[month - 1];
}

class _QuantityShare {
  final TextEditingController quantityController = TextEditingController();
  final Set<int> memberIds = {};

  void dispose() {
    quantityController.dispose();
  }
}

class _MonthlySubGoal {
  _MonthlySubGoal({
    String? title,
    this.startDate,
    this.dueDate,
    Iterable<int>? assignedUserIds,
  }) : assignedUserIds = {...?assignedUserIds} {
    if (title != null && title.isNotEmpty) {
      titleController.text = title;
    }
    final start = startDate;
    final due = dueDate;
    if (start != null) {
      startController.text = _formatGoalDate(start);
    }
    if (due != null) {
      dueController.text = _formatGoalDate(due);
    }
  }

  final TextEditingController titleController = TextEditingController();
  final TextEditingController quantityController = TextEditingController();
  final TextEditingController startController = TextEditingController();
  final TextEditingController dueController = TextEditingController();
  DateTime? startDate;
  DateTime? dueDate;
  String priority = 'Normal';
  final Set<int> assignedUserIds;

  void dispose() {
    titleController.dispose();
    quantityController.dispose();
    startController.dispose();
    dueController.dispose();
  }
}

class _GoalSearchPicker extends StatefulWidget {
  final List<dynamic> goals;
  final String? selectedCode;

  const _GoalSearchPicker({
    required this.goals,
    required this.selectedCode,
  });

  @override
  State<_GoalSearchPicker> createState() => _GoalSearchPickerState();
}

class _GoalSearchPickerState extends State<_GoalSearchPicker> {
  final TextEditingController _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final border = WebTheme.brandOf(context);
    final ink = WebTheme.inkOf(context);
    final query = _search.text.trim().toLowerCase();
    final filtered = widget.goals.where((goal) {
      if (goal is! Map) return false;
      if (query.isEmpty) return true;
      final title = (goal['title'] ?? '').toString().toLowerCase();
      final code = (goal['goalCode'] ?? '').toString().toLowerCase();
      return title.contains(query) || code.contains(query);
    }).toList();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Select goal',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _search,
            autofocus: true,
            onChanged: (_) => setState(() {}),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: ink,
            ),
            decoration: InputDecoration(
              hintText: 'Search goal',
              hintStyle: TextStyle(color: WebTheme.mutedOf(context)),
              prefixIcon: Icon(Icons.search, color: border),
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                vertical: 12,
                horizontal: 12,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: WebTheme.lineOf(context)),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide(color: border, width: 1.4),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      'No matching goal',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  )
                : ListView.separated(
                    itemCount: filtered.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final goal = filtered[index] as Map;
                      final code = goal['goalCode'].toString();
                      final title = (goal['title'] ?? '').toString();
                      final selected = code == widget.selectedCode;
                      return Material(
                        color: selected
                            ? WebTheme.brandSoftOf(context)
                            : WebTheme.surfaceOf(context),
                        borderRadius: BorderRadius.circular(12),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.pop(context, code),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 12,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: selected ? border : WebTheme.lineOf(context),
                                width: selected ? 1.6 : 1,
                              ),
                            ),
                            child: Text(
                              title.isEmpty ? code : title,
                              style: TextStyle(
                                color: ink,
                                fontWeight: FontWeight.w600,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
