import 'package:flutter/material.dart';
import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:staff_work_track/core/responsive/app_layout.dart';
import 'package:staff_work_track/core/theme/web_theme.dart';
import 'package:staff_work_track/core/widgets/form_popup.dart';
import 'package:staff_work_track/core/widgets/load_error.dart';
import 'package:staff_work_track/core/widgets/loading.dart';
import 'package:staff_work_track/core/widgets/msgsnackbar.dart';
import 'package:staff_work_track/screen/admin/Navigation/my%20work/Task%20status%20tab/allgoals.dart';
import 'package:staff_work_track/screen/admin/Navigation/my%20work/Task%20status%20tab/completedtask.dart';
import 'package:staff_work_track/screen/admin/Navigation/my%20work/Task%20status%20tab/pendingtask.dart';
import 'package:staff_work_track/screen/admin/Navigation/my%20work/Task%20status%20tab/progresstask.dart';
import 'package:staff_work_track/screen/super%20admin/Navigation/Task/goalntask_create.dart';
import 'package:staff_work_track/screen/super%20admin/Navigation/Task/taskdetail.dart';
import 'package:staff_work_track/services/admin_service.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/utils/app_helper.dart';
import 'package:staff_work_track/utils/goal_quantity.dart';
import 'package:staff_work_track/utils/overdue.dart';
import 'package:staff_work_track/common/filter_model.dart';
import 'package:staff_work_track/widgets/adaptive_goal_cards.dart';
import 'package:staff_work_track/widgets/StatCard.dart';

class Mywork extends StatefulWidget {
  const Mywork({super.key});

  @override
  State<Mywork> createState() => _MyworkState();
}

class _MyworkState extends State<Mywork> {
  int _goalsRefreshKey = 0;
  int _tab = 0;
  String? _priority;
  bool _overdueOnly = false;
  final Map<String, String> _taskStatus = {};
  int? adminId;
  bool isLoading = true;
  bool isSearching = false;
  bool _filterOpen = false;
  String _goalType = "All";
  final TextEditingController searchController = TextEditingController();
  String? _topMessage;
  bool _isErrorMessage = true;
  bool _showTopMessage = false;
  @override
  void initState() {
    super.initState();
    loadAdminId();
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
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

  Widget _goalTypeChip(String label) {
    final selected = _goalType == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Material(
        color: selected ? WebTheme.brand : WebTheme.surfaceOf(context),
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () => setState(() {
            _goalType = label;
            _filterOpen = false;
          }),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              border: Border.all(
                color: selected ? WebTheme.brand : WebTheme.lineOf(context),
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                color: selected ? Colors.white : WebTheme.brandOf(context),
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ),
        ),
      ),
    );
  }

  String _taskCode(Map task) {
    return (task['taskCode'] ?? task['TaskCode'] ?? '').toString();
  }

  String _statusOf(Map task) {
    final saved = _taskStatus[_taskCode(task)];
    if (saved != null && saved.isNotEmpty) return saved;
    if (adminId == null) return '';
    return AppHelpers.normalize(viewerTaskStatus(task, adminId!));
  }

  Future<void> _onTaskStatus(Map<String, dynamic> task) async {
    final code = _taskCode(task);
    if (code.isEmpty || adminId == null) return;
    setState(() {
      _taskStatus[code] = AppHelpers.normalize(viewerTaskStatus(task, adminId!));
    });
  }

  void showTopMessage(String message, {bool isError = true}) {
    if (!mounted) return;
    setState(() {
      _topMessage = message;
      _isErrorMessage = isError;
      _showTopMessage = true;
    });

    Future.delayed(const Duration(seconds: 3), () {
      if (!mounted) return;
      setState(() => _showTopMessage = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading || adminId == null) {
      return const Center(child: RotatingFlower());
    }

    if (AppLayout.isMobile(context)) {
      return _mobilePage();
    }

    return Stack(
      children: [
        Padding(
          padding: AppLayout.pagePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'My Works',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: WebTheme.inkOf(context),
                    ),
                  ),
                  const Spacer(),
                  FilledButton.icon(
                    onPressed: () async {
                      final result = await openFormPage(
                        context,
                        Createtask(assignedToIds: [adminId!]),
                        maxWidth: 880,
                      );
                      if (result == true && mounted) {
                        setState(() => _goalsRefreshKey++);
                      }
                    },
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add Goal/Task'),
                    style: FilledButton.styleFrom(
                      backgroundColor: WebTheme.brand,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _webFilterBar(),
              const SizedBox(height: 14),
              Expanded(
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: WebTheme.surfaceOf(context),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: WebTheme.lineOf(context)),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _tab == 0
                      ? Allgoals(
                          key: ValueKey('goals-$_goalsRefreshKey'),
                          searchQuery: searchController.text,
                          goalType: _goalType,
                          onlyMine: true,
                          overdueOnly: _overdueOnly,
                          filter: _priority == null
                              ? null
                              : TaskFilterModel(priority: _priority),
                          onDelete: (msg, isError) {
                            showTopMessage(msg, isError: isError);
                          },
                        )
                      : _TaskBoard(
                          key: ValueKey('tasks-$_goalsRefreshKey'),
                          adminId: adminId!,
                          searchQuery: searchController.text,
                          priority: _priority,
                          overdueOnly: _overdueOnly,
                          statusOf: _statusOf,
                          onTaskStatus: _onTaskStatus,
                        ),
                ),
              ),
            ],
          ),
        ),
        if (_topMessage != null)
          AnimatedPositioned(
            duration: const Duration(milliseconds: 300),
            top: _showTopMessage ? 8 : -120,
            left: 16,
            right: 16,
            child: Msgsnackbar(
              context,
              message: _topMessage!,
              isError: _isErrorMessage,
            ),
          ),
      ],
    );
  }

  Widget _pill(
    String label,
    bool selected,
    VoidCallback onTap, {
    IconData? icon,
    Color? activeColor,
    double fontSize = 12,
  }) {
    final color = activeColor ?? WebTheme.brand;
    return Material(
      color: selected ? color : WebTheme.surfaceOf(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? color : WebTheme.lineOf(context),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 14,
                  color: selected ? Colors.white : color,
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.white : WebTheme.inkOf(context),
                  fontWeight: FontWeight.w700,
                  fontSize: fontSize,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _webFilterBar() {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: WebTheme.lineOf(context)),
    );
    const red = Color(0xFFDC2626);

    return Wrap(
      spacing: 10,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _pill(
          'Goals',
          _tab == 0,
          () => setState(() => _tab = 0),
          icon: Icons.flag_outlined,
          fontSize: 13,
        ),
        _pill(
          'Tasks',
          _tab == 1,
          () => setState(() => _tab = 1),
          icon: Icons.checklist_rounded,
          fontSize: 13,
        ),
        Container(width: 1, height: 22, color: WebTheme.lineOf(context)),
        if (_tab == 0)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _goalTypeChip('All'),
              _goalTypeChip('Yearly'),
              _goalTypeChip('Monthly'),
            ],
          ),
        Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: WebTheme.surfaceOf(context),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: WebTheme.lineOf(context)),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String?>(
              value: _priority,
              isDense: true,
              hint: Text(
                'Priority',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: WebTheme.inkOf(context),
                ),
              ),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: WebTheme.inkOf(context),
              ),
              items: const [
                DropdownMenuItem<String?>(value: null, child: Text('All priority')),
                DropdownMenuItem<String?>(value: 'High', child: Text('High')),
                DropdownMenuItem<String?>(value: 'Medium', child: Text('Medium')),
                DropdownMenuItem<String?>(value: 'Normal', child: Text('Normal')),
              ],
              onChanged: (value) => setState(() => _priority = value),
            ),
          ),
        ),
        _pill(
          'Overdue only',
          _overdueOnly,
          () => setState(() => _overdueOnly = !_overdueOnly),
          icon: Icons.warning_amber_rounded,
          activeColor: red,
        ),
        if (_priority != null || _overdueOnly)
          TextButton(
            onPressed: () => setState(() {
              _priority = null;
              _overdueOnly = false;
            }),
            child: const Text('Clear'),
          ),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 220, maxWidth: 320),
          child: SizedBox(
            width: 280,
            child: TextField(
              controller: searchController,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                isDense: true,
                hintText: _tab == 0 ? 'Search goals' : 'Search tasks',
                hintStyle: TextStyle(
                  fontSize: 13,
                  color: WebTheme.mutedOf(context),
                ),
                prefixIcon: Icon(
                  Icons.search,
                  size: 18,
                  color: WebTheme.mutedOf(context),
                ),
                filled: true,
                fillColor: WebTheme.surfaceOf(context),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: border,
                enabledBorder: border,
                focusedBorder: border.copyWith(
                  borderSide: BorderSide(color: WebTheme.brandOf(context)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
  Widget _mobilePage() {
    return DefaultTabController(
      length: 4,
      child: Stack(
        children: [
          Column(
            children: [
              Container(
                width: double.infinity,
                color: Theme.of(context).colorScheme.secondary,
                child: SafeArea(
                  bottom: false,
                  child: TabBar(
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    indicatorSize: TabBarIndicatorSize.label,
                    indicator: const UnderlineTabIndicator(
                      borderSide: BorderSide(
                        color: Colors.white,
                        width: 3,
                      ),
                    ),
                    indicatorColor: Colors.white,
                    dividerColor: Colors.white24,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white.withValues(alpha: 0.78),
                    labelStyle: Theme.of(context).textTheme.headlineMedium
                        ?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                    unselectedLabelStyle: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(
                          color: Colors.white.withValues(alpha: 0.78),
                        ),
                    overlayColor: WidgetStateProperty.all(
                      Colors.white.withValues(alpha: 0.12),
                    ),
                    tabs: const [
                      Tab(text: 'ALL'),
                      Tab(text: 'Pending/Pause'),
                      Tab(text: 'In Process'),
                      Tab(text: 'Completed'),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(15),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: isSearching
                                    ? TextField(
                                        controller: searchController,
                                        decoration: const InputDecoration(
                                          hintText: "Search Goal",
                                          border: InputBorder.none,
                                          isDense: true,
                                        ),
                                        onChanged: (_) => setState(() {}),
                                      )
                                    : Text(
                                        "My Goals",
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: Theme.of(
                                          context,
                                        ).textTheme.displaySmall,
                                      ),
                              ),
                              IconButton(
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  isSearching ? Icons.close : Icons.search,
                                ),
                                onPressed: () {
                                  setState(() {
                                    isSearching = !isSearching;
                                    searchController.clear();
                                  });
                                },
                              ),
                              IconButton(
                                tooltip: _filterOpen
                                    ? "Close filter"
                                    : "Filter: $_goalType",
                                visualDensity: VisualDensity.compact,
                                icon: Icon(
                                  _filterOpen ? Icons.close : Icons.filter_list,
                                ),
                                onPressed: () {
                                  setState(() => _filterOpen = !_filterOpen);
                                },
                              ),
                              GestureDetector(
                                onTap: () async {
                                  final result = await openFormPage(
                                    context,
                                    Createtask(assignedToIds: [adminId!]),
                                    maxWidth: 880,
                                  );
                                  if (result == true && mounted) {
                                    setState(() => _goalsRefreshKey++);
                                  }
                                },
                                child: Chip(
                                  backgroundColor: Theme.of(
                                    context,
                                  ).colorScheme.secondary,
                                  label: const Text(
                                    "Add Goal/Task",
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (_filterOpen)
                            Padding(
                              padding: const EdgeInsets.only(top: 4, bottom: 4),
                              child: Wrap(
                                spacing: 6,
                                runSpacing: 6,
                                children: [
                                  _goalTypeChip("All"),
                                  _goalTypeChip("Yearly"),
                                  _goalTypeChip("Monthly"),
                                ],
                              ),
                            ),
                          Expanded(
                            child: Allgoals(
                              key: ValueKey(_goalsRefreshKey),
                              searchQuery: searchController.text,
                              goalType: _goalType,
                              onlyMine: true,
                              onDelete: (msg, isError) {
                                showTopMessage(msg, isError: isError);
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                    PendingTab(
                      adminId: adminId!,
                      statusOf: _statusOf,
                      onStatusSaved: _onTaskStatus,
                    ),
                    InProcessTab(
                      adminId: adminId!,
                      statusOf: _statusOf,
                      onStatusSaved: _onTaskStatus,
                    ),
                    CompletedTab(
                      adminId: adminId!,
                      statusOf: _statusOf,
                      onStatusSaved: _onTaskStatus,
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (_topMessage != null)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 300),
              top: _showTopMessage ? 40 : -120,
              left: 16,
              right: 16,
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
}

class _TaskBoard extends StatefulWidget {
  final int adminId;
  final String searchQuery;
  final String? priority;
  final bool overdueOnly;
  final String Function(Map task) statusOf;
  final Future<void> Function(Map<String, dynamic> task) onTaskStatus;

  const _TaskBoard({
    super.key,
    required this.adminId,
    required this.searchQuery,
    required this.priority,
    required this.overdueOnly,
    required this.statusOf,
    required this.onTaskStatus,
  });

  @override
  State<_TaskBoard> createState() => _TaskBoardState();
}

class _TaskBoardState extends State<_TaskBoard> {
  late Future<List<Map<String, dynamic>>> tasksFuture;
  String _status = 'All';

  static const _statuses = ['All', 'Pending', 'In Progress', 'Completed'];

  @override
  void initState() {
    super.initState();
    tasksFuture = AdminService.getAdminTasks(widget.adminId);
  }

  String _bucket(Map<String, dynamic> task) {
    switch (widget.statusOf(task)) {
      case 'inprogress':
        return 'In Progress';
      case 'completed':
        return 'Completed';
      default:
        return 'Pending';
    }
  }

  bool _matches(Map<String, dynamic> task) {
    final query = widget.searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      final name =
          (task['task'] ?? task['Task'] ?? '').toString().toLowerCase();
      final code = (task['taskCode'] ?? task['TaskCode'] ?? '')
          .toString()
          .toLowerCase();
      if (!name.contains(query) && !code.contains(query)) return false;
    }
    final priority = widget.priority;
    if (priority != null &&
        (task['priority'] ?? task['Priority'] ?? '').toString().toLowerCase() !=
            priority.toLowerCase()) {
      return false;
    }
    if (widget.overdueOnly &&
        !isOverdueItem(
          task,
          statusOverride: widget.statusOf(task),
        )) {
      return false;
    }
    return true;
  }

  Widget _statusChip(String label, int count) {
    final selected = _status == label;
    return Material(
      color: selected ? WebTheme.brand : WebTheme.surfaceOf(context),
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => setState(() => _status = label),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: selected ? WebTheme.brand : WebTheme.lineOf(context),
            ),
          ),
          child: Text(
            '$label  $count',
            style: TextStyle(
              color: selected ? Colors.white : WebTheme.inkOf(context),
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: tasksFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: RotatingFlower(size: 28));
        }
        if (snapshot.hasError) {
          return const AppLoadError();
        }

        final filtered = (snapshot.data ?? []).where(_matches).toList();
        final counts = <String, int>{
          'All': filtered.length,
          'Pending': 0,
          'In Progress': 0,
          'Completed': 0,
        };
        for (final task in filtered) {
          counts[_bucket(task)] = (counts[_bucket(task)] ?? 0) + 1;
        }
        final shown = _status == 'All'
            ? filtered
            : filtered.where((task) => _bucket(task) == _status).toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                for (final status in _statuses)
                  _statusChip(status, counts[status] ?? 0),
              ],
            ),
            const SizedBox(height: 12),
            Expanded(
              child: shown.isEmpty
                  ? Center(
                      child: Text(
                        'No tasks',
                        style: TextStyle(
                          color: WebTheme.mutedOf(context),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    )
                  : AdaptiveGoalCards(
                      itemCount: shown.length,
                      itemBuilder: (context, index) {
                        final task = shown[index];
                        return Taskstatus(
                          task: task,
                          onStatusSaved: (task) async {
                            await widget.onTaskStatus(task);
                            if (mounted) setState(() {});
                          },
                          onTap: () {
                            final code = (task['taskCode'] ??
                                    task['TaskCode'] ??
                                    '')
                                .toString();
                            if (code.isEmpty) return;
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => TaskDetails(taskCode: code),
                              ),
                            );
                          },
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}