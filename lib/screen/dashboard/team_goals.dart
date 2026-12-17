import 'package:flutter/material.dart';
import 'package:staff_work_track/Models/getusers.dart';
import 'package:staff_work_track/core/constant/division_config.dart';
import 'package:staff_work_track/core/responsive/app_layout.dart';
import 'package:staff_work_track/core/theme/web_theme.dart';
import 'package:staff_work_track/core/widgets/load_error.dart';
import 'package:staff_work_track/core/widgets/loading.dart';
import 'package:staff_work_track/core/widgets/web_ui.dart';
import 'package:staff_work_track/screen/dashboard/dashboard_lists.dart';
import 'package:staff_work_track/screen/super%20admin/Navigation/Task/taskdetail.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/utils/jwt_helper.dart';
import 'package:staff_work_track/utils/role_hierarchy.dart';
import 'package:staff_work_track/widgets/StatCard.dart';
import 'package:staff_work_track/widgets/adaptive_goal_cards.dart';

/// People in a lower position in the same department.
/// Tap one to see that person's tasks, or switch to their goals.
class TeamGoalsPage extends StatefulWidget {
  const TeamGoalsPage({super.key});

  @override
  State<TeamGoalsPage> createState() => _TeamGoalsPageState();
}

class _TeamGoalsPageState extends State<TeamGoalsPage> {
  List<UserModel> _people = [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final token = await AuthService.getToken();
    final userId = int.tryParse(
      (token == null ? null : JwtHelper.getuid(token))?.toString() ?? '',
    );
    if (userId == null) {
      if (mounted) setState(() => _loading = false);
      return;
    }
    final department = token == null ? null : JwtHelper.getDepartment(token);
    final people = await lowerPositionUsers(
      userId: userId,
      department: department,
    );
    if (!mounted) return;
    setState(() {
      _people = people;
      _loading = false;
    });
  }

  String _name(UserModel user) {
    return user.displayName.isEmpty ? user.name : user.displayName;
  }

  List<UserModel> get _visible {
    final query = _query.trim().toLowerCase();
    if (query.isEmpty) return _people;
    return _people.where((user) {
      final name = _name(user).toLowerCase();
      final role = AppRoles.displayName(user.role, fallback: '').toLowerCase();
      final dept = user.department.toLowerCase();
      return name.contains(query) ||
          role.contains(query) ||
          dept.contains(query);
    }).toList();
  }

  void _open(UserModel user) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => _MemberWorkPage(user: user)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final web = WebPushedChrome.isWeb(context);
    final ink = WebTheme.inkOf(context);
    final muted = WebTheme.mutedOf(context);
    final line = WebTheme.lineOf(context);
    final brand = WebTheme.brandOf(context);
    final visible = _visible;

    final table = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: SizedBox(
            width: web ? 320 : double.infinity,
            child: TextField(
              style: TextStyle(fontSize: 12, color: ink),
              decoration: InputDecoration(
                isDense: true,
                filled: true,
                fillColor: WebTheme.canvasOf(context),
                hintText: 'Search name, role, or department',
                hintStyle: TextStyle(fontSize: 12, color: muted),
                prefixIcon: Icon(Icons.search, size: 16, color: muted),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: line),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: line),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide(color: brand),
                ),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
        ),
        Divider(height: 1, color: line),
        _tableHead(context),
        Expanded(
          child: _loading
              ? const Center(child: RotatingFlower())
              : _people.isEmpty
                  ? _empty(muted, 'No one in a lower position in your department.')
                  : visible.isEmpty
                      ? _empty(muted, 'No one matches that search.')
                      : ListView.separated(
                          itemCount: visible.length,
                          separatorBuilder: (_, __) =>
                              Divider(height: 1, color: line),
                          itemBuilder: (context, index) {
                            final user = visible[index];
                            final role = AppRoles.displayName(
                              user.role,
                              fallback: '—',
                            );
                            return InkWell(
                              onTap: () => _open(user),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 8,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 4,
                                      child: Text(
                                        _name(user),
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: ink,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        role,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: muted,
                                        ),
                                      ),
                                    ),
                                    if (web)
                                      Expanded(
                                        flex: 3,
                                        child: Text(
                                          user.department,
                                          style: TextStyle(
                                            fontSize: 12,
                                            color: muted,
                                          ),
                                        ),
                                      ),
                                    Text(
                                      'View',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: brand,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
        ),
      ],
    );

    final teamHeader = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Icon(Icons.arrow_back_rounded, color: ink),
        ),
        const Expanded(
          child: Padding(
            padding: EdgeInsets.only(top: 8),
            child: WebPageHeader(
              title: 'Team',
              subtitle: 'Select a person to see their tasks or goals.',
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: web
          ? WebPushedChrome.background(context)
          : WebTheme.canvasOf(context),
      appBar: web
          ? null
          : AppBar(
              leading: IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              title: const Text('Team'),
            ),
      body: web
          ? Padding(
              padding: AppLayout.pagePadding(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  teamHeader,
                  const SizedBox(height: 12),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: WebTheme.surfaceOf(context),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: line),
                        boxShadow: WebTheme.cardShadow(context),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: table,
                    ),
                  ),
                ],
              ),
            )
          : table,
    );
  }

  Widget _tableHead(BuildContext context) {
    final web = WebPushedChrome.isWeb(context);
    final style = TextStyle(
      fontSize: 12,
      fontWeight: FontWeight.w700,
      color: WebTheme.brandOf(context),
    );
    return Container(
      color: WebTheme.brandSoftOf(context),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          Expanded(flex: 4, child: Text('Name', style: style)),
          Expanded(flex: 3, child: Text('Role', style: style)),
          if (web) Expanded(flex: 3, child: Text('Department', style: style)),
          Text(' ', style: style),
        ],
      ),
    );
  }

  Widget _empty(Color muted, String text) {
    return Center(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: TextStyle(color: muted, fontSize: 12),
      ),
    );
  }
}

class _MemberWorkPage extends StatefulWidget {
  final UserModel user;

  const _MemberWorkPage({required this.user});

  @override
  State<_MemberWorkPage> createState() => _MemberWorkPageState();
}

class _MemberWorkPageState extends State<_MemberWorkPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;
  String _query = '';
  DateTime? _date;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final web = WebPushedChrome.isWeb(context);
    final name = widget.user.displayName.isEmpty
        ? widget.user.name
        : widget.user.displayName;
    final role = AppRoles.displayName(widget.user.role, fallback: '');
    final subtitle = [
      if (role.isNotEmpty) role,
      if (widget.user.department.trim().isNotEmpty) widget.user.department,
    ].join(' · ');
    final ink = WebTheme.inkOf(context);
    final muted = WebTheme.mutedOf(context);
    final line = WebTheme.lineOf(context);
    final brand = WebTheme.brandOf(context);

    final lists = TabBarView(
      controller: _tabs,
      children: [
        _MemberWorkList(
          userId: widget.user.userId,
          kind: DashboardListKind.tasks,
          query: _query,
          date: _date,
        ),
        _MemberWorkList(
          userId: widget.user.userId,
          kind: DashboardListKind.goals,
          query: _query,
          date: _date,
        ),
      ],
    );

    final searchField = TextField(
      style: TextStyle(fontSize: 12, color: ink),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: WebTheme.canvasOf(context),
        hintText: 'Search',
        hintStyle: TextStyle(fontSize: 12, color: muted),
        prefixIcon: Icon(Icons.search, size: 16, color: muted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: line),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: line),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: BorderSide(color: brand),
        ),
      ),
      onChanged: (value) => setState(() => _query = value),
    );

    final dateButton = OutlinedButton.icon(
      onPressed: () async {
        final now = DateTime.now();
        final picked = await showDatePicker(
          context: context,
          initialDate: _date ?? now,
          firstDate: DateTime(2020),
          lastDate: DateTime(now.year + 2),
        );
        if (picked == null || !mounted) return;
        setState(() => _date = DateTime(picked.year, picked.month, picked.day));
      },
      icon: Icon(Icons.calendar_today_outlined, size: 14, color: brand),
      label: Text(
        _date == null
            ? 'Select date'
            : '${_date!.day.toString().padLeft(2, '0')}/${_date!.month.toString().padLeft(2, '0')}/${_date!.year}',
        style: TextStyle(fontSize: 12, color: ink),
      ),
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        side: BorderSide(color: line),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      ),
    );

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              SizedBox(
                width: 220,
                child: web
                    ? WebPillTabs(
                        controller: _tabs,
                        tabs: const [
                          Tab(text: 'Tasks'),
                          Tab(text: 'Goals'),
                        ],
                      )
                    : TabBar(
                        controller: _tabs,
                        tabs: const [
                          Tab(text: 'Tasks'),
                          Tab(text: 'Goals'),
                        ],
                      ),
              ),
              const SizedBox(width: 10),
              Expanded(child: searchField),
              const SizedBox(width: 10),
              dateButton,
              if (_date != null)
                IconButton(
                  tooltip: 'Clear date',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => setState(() => _date = null),
                  icon: Icon(Icons.close, size: 16, color: muted),
                ),
            ],
          ),
        ),
        Divider(height: 1, color: line),
        Expanded(child: lists),
      ],
    );

    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        IconButton(
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
          icon: Icon(Icons.arrow_back_rounded, color: ink),
        ),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: WebPageHeader(
              title: name,
              subtitle: subtitle.isEmpty ? null : subtitle,
            ),
          ),
        ),
      ],
    );

    return Scaffold(
      backgroundColor: web
          ? WebPushedChrome.background(context)
          : WebTheme.canvasOf(context),
      appBar: web
          ? null
          : AppBar(
              leading: IconButton(
                tooltip: 'Back',
                onPressed: () => Navigator.of(context).maybePop(),
                icon: const Icon(Icons.arrow_back_rounded),
              ),
              title: Text(name, style: const TextStyle(fontSize: 14)),
            ),
      body: web
          ? Padding(
              padding: AppLayout.pagePadding(context),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  header,
                  const SizedBox(height: 12),
                  Expanded(
                    child: Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: WebTheme.surfaceOf(context),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: line),
                        boxShadow: WebTheme.cardShadow(context),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: content,
                    ),
                  ),
                ],
              ),
            )
          : content,
    );
  }
}

class _MemberWorkList extends StatefulWidget {
  final int userId;
  final DashboardListKind kind;
  final String query;
  final DateTime? date;

  const _MemberWorkList({
    required this.userId,
    required this.kind,
    required this.query,
    required this.date,
  });

  @override
  State<_MemberWorkList> createState() => _MemberWorkListState();
}

class _MemberWorkListState extends State<_MemberWorkList> {
  late final Future<List<Map<String, dynamic>>> _future;

  @override
  void initState() {
    super.initState();
    _future = loadWorkItems(
      kind: widget.kind,
      filter: WorkStatusFilter.all,
      userId: widget.userId,
    );
  }

  @override
  Widget build(BuildContext context) {
    final noun = widget.kind == DashboardListKind.goals ? 'goals' : 'tasks';
    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: RotatingFlower());
        }
        if (snapshot.hasError) return const AppLoadError();
        final items = (snapshot.data ?? []).where(_matches).toList();
        if (items.isEmpty) {
          return Center(
            child: Text(
              'No $noun found',
              style: TextStyle(
                fontSize: 12,
                color: WebTheme.mutedOf(context),
              ),
            ),
          );
        }
        return Padding(
          padding: AppLayout.pagePadding(context),
          child: AdaptiveGoalCards(
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              if (widget.kind == DashboardListKind.goals) {
                return GoalCard(goal: item);
              }
              return Taskstatus(
                task: item,
                onTap: () {
                  final code = (item['taskCode'] ?? '').toString();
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
        );
      },
    );
  }

  bool _matches(Map<String, dynamic> item) {
    final query = widget.query.trim().toLowerCase();
    if (query.isNotEmpty) {
      final text = [
        item['title'],
        item['task'],
        item['goalCode'],
        item['taskCode'],
        item['status'],
      ].join(' ').toLowerCase();
      if (!text.contains(query)) return false;
    }
    final day = widget.date;
    if (day == null) return true;
    final due = _readDate(item['dueDate']);
    if (due == null) return false;
    return due.year == day.year && due.month == day.month && due.day == day.day;
  }

  DateTime? _readDate(dynamic raw) {
    if (raw is DateTime) return raw;
    final text = raw?.toString().trim() ?? '';
    if (text.isEmpty || text.toLowerCase() == 'null') return null;
    return DateTime.tryParse(text);
  }
}
