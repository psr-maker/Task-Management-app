import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:staff_work_track/core/theme/theme_provider.dart';
import 'package:staff_work_track/screen/authen/login_selection.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/Models/getusers.dart';
import 'package:staff_work_track/core/responsive/app_layout.dart';
import 'package:staff_work_track/core/theme/web_theme.dart';
import 'package:staff_work_track/core/widgets/buttons.dart';
import 'package:staff_work_track/core/widgets/loading.dart';
import 'package:staff_work_track/core/widgets/msgsnackbar.dart';
import 'package:staff_work_track/core/widgets/web_ui.dart';
import 'package:staff_work_track/services/admin_service.dart';
import 'package:staff_work_track/services/reports_service.dart';
import 'package:staff_work_track/services/superadmin_service.dart';

class FiveSpoints extends StatefulWidget {
  const FiveSpoints({super.key});

  @override
  State<FiveSpoints> createState() => _FiveSpointsState();
}

class _FiveSpointsState extends State<FiveSpoints>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  List<String> allDepartments = [];
  List<UserModel> allUsers = [];
  bool _bootLoading = true;
  bool _usersLoading = false;
  bool _usersLoaded = false;

  String? selectedDept;
  int selectedYear = DateTime.now().year;
  int selectedMonth = DateTime.now().month;

  List<Map<String, dynamic>> groups = [];
  bool _groupsLoading = false;
  int? selectedGroupId;

  /// Expanded month keys in History (e.g. "2026-3").
  final Set<String> _expandedHistoryMonths = {};

  final _pointsController = TextEditingController();
  final _groupNameController = TextEditingController();
  final _zoneController = TextEditingController();
  final _floorController = TextEditingController();
  final _deptSearchController = TextEditingController();
  final Set<int> _pickedMemberIds = {};
  int? _auditorId;
  int? _leaderId;
  String _memberQuery = '';

  List<Map<String, dynamic>> history = [];
  bool _historyLoading = false;

  bool _saving = false;
  String? _topMessage;
  bool _isErrorMessage = true;
  bool _showTopMessage = false;

  static const _nav = ['Score', 'Groups', 'History'];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 3, vsync: this);
    _tabs.addListener(() {
      if (_tabs.indexIsChanging) return;
      setState(() {});
      if (_tabs.index == 1) _ensureUsersLoaded();
      if (_tabs.index == 2) {
        if (selectedDept != null) _loadGroups();
        _loadHistory();
      }
      if (_tabs.index == 1 && selectedDept != null) _loadGroups();
    });
    _pointsController.addListener(() => setState(() {}));
    _boot();
  }

  @override
  void dispose() {
    _tabs.dispose();
    _pointsController.dispose();
    _groupNameController.dispose();
    _zoneController.dispose();
    _floorController.dispose();
    _deptSearchController.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    try {
      // Departments only — users load lazily when Groups is opened.
      final depts = await ReportsService.getAllDepartments();
      if (!mounted) return;
      setState(() {
        allDepartments = depts;
        _bootLoading = false;
      });
      // Prefetch users in background so Groups opens quickly.
      _ensureUsersLoaded();
    } catch (e) {
      if (!mounted) return;
      setState(() => _bootLoading = false);
      _toast(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  Future<void> _ensureUsersLoaded() async {
    if (_usersLoaded || _usersLoading) return;
    setState(() => _usersLoading = true);
    try {
      final users = await SuperAdminService.getAllUsers();
      if (!mounted) return;
      setState(() {
        allUsers = users
            .where((u) => u.status.toLowerCase() != 'inactive')
            .toList();
        _usersLoaded = true;
        _usersLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _usersLoading = false);
      _toast(e.toString().replaceFirst('Exception: ', ''), isError: true);
    }
  }

  List<UserModel> get _deptUsers {
    final dept = selectedDept;
    if (dept == null) return [];
    return allUsers
        .where(
          (u) =>
              u.department.trim().toLowerCase() == dept.trim().toLowerCase(),
        )
        .toList();
  }

  String? get _selectedGroupName {
    final group = _selectedGroup;
    if (group == null) return null;
    final name = '${group['teamName'] ?? group['name'] ?? 'Group'}';
    final zone = '${group['zoneNo'] ?? ''}'.trim();
    final floor = '${group['floor'] ?? ''}'.trim();
    final place = [
      if (zone.isNotEmpty) 'Zone $zone',
      if (floor.isNotEmpty) 'Floor $floor',
    ].join(' · ');
    if (place.isEmpty) return name;
    return '$name · $place';
  }

  Map<String, dynamic>? get _selectedGroup {
    for (final g in groups) {
      if (int.tryParse('${g['id']}') == selectedGroupId) return g;
    }
    return null;
  }

  int? _leaderIdOf(Map<String, dynamic> group) {
    return _readPositiveId(
      group['leaderId'] ?? group['LeaderId'] ?? group['leaderUserId'],
    );
  }

  List<int> _memberIdsOf(Map<String, dynamic> group) {
    final raw = group['members'] ?? group['memberIds'] ?? group['MemberIds'];
    if (raw is! List) return [];
    final leaderId = _leaderIdOf(group);
    final ids = <int>[];
    for (final item in raw) {
      final id = item is Map
          ? _readPositiveId(
              item['userId'] ?? item['UserId'] ?? item['id'] ?? item['Id'],
            )
          : _readPositiveId(item);
      if (id == null || id == leaderId || ids.contains(id)) continue;
      ids.add(id);
    }
    return ids;
  }

  int? _readPositiveId(dynamic value) {
    if (value is int && value > 0) return value;
    final parsed = int.tryParse('${value ?? ''}');
    if (parsed != null && parsed > 0) return parsed;
    return null;
  }

  Color get ink => WebTheme.inkOf(context);
  Color get muted => WebTheme.mutedOf(context);
  Color get line => WebTheme.lineOf(context);
  Color get surface => WebTheme.surfaceOf(context);
  Color get canvas => WebTheme.canvasOf(context);
  Color get brand => WebTheme.brandOf(context);
  Color get brandSoft => WebTheme.brandSoftOf(context);

  String get _monthLabel {
    final short = _monthName(selectedMonth).substring(0, 3);
    return '$short $selectedYear';
  }

  String get _scoreLabel {
    final t = _pointsController.text.trim();
    if (t.isEmpty) return '—';
    return t;
  }

  Future<void> _onDeptChanged(String? dept) async {
    setState(() {
      selectedDept = dept;
      if (dept != null && _deptSearchController.text != dept) {
        _deptSearchController.text = dept;
      }
      if (dept == null) _deptSearchController.clear();
      selectedGroupId = null;
      groups = [];
      _pickedMemberIds.clear();
      _leaderId = null;
      _memberQuery = '';
      _groupNameController.clear();
    });
    if (dept != null) await _loadGroups();
  }

  bool _isEmptyLoadError(Object e) {
    final msg = e.toString().toLowerCase();
    return msg.contains('failed to load') ||
        msg.contains('not found') ||
        msg.contains('404') ||
        msg.contains('no groups') ||
        msg.contains('no history') ||
        msg.contains('empty');
  }

  Future<void> _loadGroups() async {
    final dept = selectedDept;
    if (dept == null) return;
    setState(() => _groupsLoading = true);
    try {
      final result = await AdminService.getFiveSGroups(dept);
      if (!mounted) return;
      setState(() {
        groups = result;
        if (selectedGroupId != null &&
            !groups.any((g) => g['id'] == selectedGroupId)) {
          selectedGroupId = null;
        }
        _groupsLoading = false;
      });
      // Empty list is normal — do not show error snackbar.
    } catch (e) {
      if (!mounted) return;
      setState(() {
        groups = [];
        _groupsLoading = false;
      });
      if (!_isEmptyLoadError(e)) {
        _toast(e.toString().replaceFirst('Exception: ', ''), isError: true);
      }
    }
  }

  Future<void> _loadHistory() async {
    setState(() => _historyLoading = true);
    try {
      // Year + department only — all months for that year.
      final result = await AdminService.getFiveSHistory(
        department: selectedDept,
        year: selectedYear,
        month: null,
      );
      if (!mounted) return;
      setState(() {
        history = result;
        _historyLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        history = [];
        _historyLoading = false;
      });
      if (!_isEmptyLoadError(e)) {
        final msg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
        _toast(msg.isEmpty ? 'Failed to load history' : msg, isError: true);
      }
    }
  }

  /// History rows grouped by month (newest month first).
  List<MapEntry<String, List<Map<String, dynamic>>>> get _historyByMonth {
    final map = <String, List<Map<String, dynamic>>>{};
    for (final row in history) {
      final y = row['year'] ?? selectedYear;
      final m = int.tryParse('${row['month']}') ?? 0;
      if (m < 1) continue;
      final key = '$y-$m';
      map.putIfAbsent(key, () => []).add(row);
    }
    final entries = map.entries.toList()
      ..sort((a, b) {
        final am = int.tryParse(a.key.split('-').last) ?? 0;
        final bm = int.tryParse(b.key.split('-').last) ?? 0;
        final ay = int.tryParse(a.key.split('-').first) ?? 0;
        final by = int.tryParse(b.key.split('-').first) ?? 0;
        final yc = by.compareTo(ay);
        if (yc != 0) return yc;
        return bm.compareTo(am);
      });
    return entries;
  }

  Future<void> _savePoints() async {
    if (selectedDept == null) {
      _toast('Select a department', isError: true);
      return;
    }
    if (selectedGroupId == null) {
      _toast('Select a group', isError: true);
      return;
    }
    final points = int.tryParse(_pointsController.text.trim());
    if (points == null || points < 0 || points > 100) {
      _toast('Enter points between 0 and 100', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      final group = _selectedGroup;
      final memberIds = group == null ? <int>[] : _memberIdsOf(group);
      final leaderId = group == null ? null : _leaderIdOf(group);
      final result = await AdminService.saveFiveSPoints(
        dept: selectedDept!,
        month: selectedMonth,
        groupId: selectedGroupId!,
        points: points,
        year: selectedYear,
        leaderId: leaderId,
        memberIds: memberIds,
      );
      if (!mounted) return;
      final avg = result['departmentAverage'];
      final groupsScored = result['groupsScored'];
      final avgText = avg == null
          ? '5S points saved'
          : 'Saved. Dept avg: ${avg} (${groupsScored ?? '?'} groups)';
      _toast(avgText, isError: false);
      _pointsController.clear();
      if (_tabs.index == 2) _loadHistory();
    } catch (e) {
      if (!mounted) return;
      final msg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      _toast(msg.isEmpty ? 'Failed to save 5S points' : msg, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _createGroup() async {
    if (selectedDept == null) {
      _toast('Select a department first', isError: true);
      return;
    }
    await _ensureUsersLoaded();
    final name = _groupNameController.text.trim();
    final zone = _zoneController.text.trim();
    final floor = _floorController.text.trim();
    if (zone.isEmpty || floor.isEmpty) {
      _toast('Enter zone no and floor', isError: true);
      return;
    }
    if (name.isEmpty) {
      _toast('Enter a team name', isError: true);
      return;
    }
    if (_auditorId == null) {
      _toast('Select an auditor', isError: true);
      return;
    }
    if (_leaderId == null) {
      _toast('Select a leader', isError: true);
      return;
    }
    if (_pickedMemberIds.isEmpty) {
      _toast('Select at least one staff member', isError: true);
      return;
    }

    setState(() => _saving = true);
    try {
      await AdminService.createFiveSGroup(
        department: selectedDept!,
        name: name,
        zoneNo: zone,
        floor: floor,
        auditorId: _auditorId!,
        leaderId: _leaderId!,
        memberIds: _pickedMemberIds.where((id) => id != _leaderId).toList(),
      );
      if (!mounted) return;
      _groupNameController.clear();
      _zoneController.clear();
      _floorController.clear();
      _pickedMemberIds.clear();
      _leaderId = null;
      _toast('Group created', isError: false);
      await _loadGroups();
    } catch (e) {
      // Show exact API error, e.g. "[403] Only Auditor can manage 5S points."
      final msg = e.toString().replaceFirst(RegExp(r'^Exception:\s*'), '');
      _toast(msg.isEmpty ? 'Failed to create group' : msg, isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _removeGroup(int id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: surface,
        title: Text('Remove group?', style: TextStyle(color: ink)),
        content: Text(
          'This group will be deactivated. Past 5S history stays available.',
          style: TextStyle(color: muted),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirm != true) return;

    setState(() => _saving = true);
    try {
      await AdminService.deactivateFiveSGroup(id);
      if (!mounted) return;
      if (selectedGroupId == id) selectedGroupId = null;
      _toast('Group removed', isError: false);
      await _loadGroups();
    } catch (e) {
      _toast(e.toString().replaceFirst('Exception: ', ''), isError: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String message, {required bool isError}) {
    setState(() {
      _topMessage = message;
      _isErrorMessage = isError;
      _showTopMessage = true;
    });
    // Keep error messages visible longer so the exact API text can be read.
    Future.delayed(Duration(seconds: isError ? 6 : 3), () {
      if (!mounted) return;
      setState(() => _showTopMessage = false);
    });
  }

  Future<void> _logout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Logout'),
        content: const Text('Do you want to log out?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await AuthService.logout();
      if (!mounted) return;
      context.read<ThemeProvider>().applyRole(null);
      Navigator.of(context, rootNavigator: true).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const LoginSelection()),
        (route) => false,
      );
    } catch (_) {
      if (!mounted) return;
      _toast('Logout failed. Please try again.', isError: true);
    }
  }

  Widget _logoutButton() {
    return OutlinedButton.icon(
      onPressed: _logout,
      icon: const Icon(Icons.logout_rounded, size: 18),
      label: const Text('Logout'),
    );
  }
  @override
  Widget build(BuildContext context) {
    final web = WebPushedChrome.isWeb(context);

    return Scaffold(
      backgroundColor: web ? WebPushedChrome.background(context) : canvas,
      appBar: web
          ? null
          : AppBar(
              elevation: 0,
              scrolledUnderElevation: 0,
              backgroundColor: surface,
              foregroundColor: ink,
              surfaceTintColor: Colors.transparent,
              title: Text(
                '5S Auditor',
                style: TextStyle(
                  color: ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 17,
                ),
              ),
              automaticallyImplyLeading: false,
              actions: [
                IconButton(
                  tooltip: 'Logout',
                  onPressed: _logout,
                  icon: Icon(Icons.logout_rounded, size: 20, color: ink),
                ),
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(1),
                child: Container(height: 1, color: line),
              ),
            ),
      body: Stack(
        children: [
          _bootLoading
              ? const Center(child: RotatingFlower())
              : web
                  ? _webShell()
                  : _mobileShell(),
          if (_topMessage != null)
            AnimatedPositioned(
              top: _showTopMessage
                  ? MediaQuery.paddingOf(context).top + 8
                  : -120,
              left: 16,
              right: 16,
              duration: const Duration(milliseconds: 260),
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

  // ── Shells ───────────────────────────────────────────────────────────────

  Widget _webShell() {
    return Padding(
      padding: AppLayout.pagePadding(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _pageHeader(showTabsInline: true),
          const SizedBox(height: 20),
          Expanded(
            child: TabBarView(
              controller: _tabs,
              children: [
                _scorePage(wide: true),
                _groupsPage(wide: true),
                _historyPage(wide: true),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mobileShell() {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(
            children: [
              _pageHeader(showTabsInline: false),
              const SizedBox(height: 12),
              _segmentTabs(),
            ],
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              _scorePage(wide: false),
              _groupsPage(wide: false),
              _historyPage(wide: false),
            ],
          ),
        ),
      ],
    );
  }

  Widget _pageHeader({required bool showTabsInline}) {
    final titleBlock = Row(
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: brand,
            borderRadius: BorderRadius.circular(12),
          ),
          child: const Text(
            '5S',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 15,
              letterSpacing: 0.2,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '5S Auditor',
                style: TextStyle(
                  fontSize: showTabsInline ? 22 : 18,
                  fontWeight: FontWeight.w800,
                  color: ink,
                  letterSpacing: -0.3,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Score department groups by month',
                style: TextStyle(fontSize: 13, color: muted),
              ),
            ],
          ),
        ),
      ],
    );

    if (!showTabsInline) return titleBlock;

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: titleBlock),
        const SizedBox(width: 16),
        _segmentTabs(),
        const SizedBox(width: 16),
        _logoutButton(),
      ],
    );
  }

  Widget _segmentTabs() {
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: List.generate(_nav.length, (i) {
          final selected = _tabs.index == i;
          return Padding(
            padding: EdgeInsets.only(right: i == _nav.length - 1 ? 0 : 2),
            child: Material(
              color: selected ? brand : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => _tabs.animateTo(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 8,
                  ),
                  child: Text(
                    _nav[i],
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : muted,
                    ),
                  ),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ── Score page (matches mock) ────────────────────────────────────────────

  Widget _scorePage({required bool wide}) {
    final form = _scoreFormCard();
    final summary = _summaryCard();

    if (wide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 7, child: form),
          const SizedBox(width: 16),
          SizedBox(width: 280, child: summary),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
      children: [
        form,
        const SizedBox(height: 12),
        summary,
      ],
    );
  }

  Widget _scoreFormCard() {
    return Container(
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: line),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(22, 20, 22, 24),
        children: [
          Text(
            'Record a score',
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w800,
              color: ink,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Choose the month, department and group, then enter points from 0 to 100.',
            style: TextStyle(fontSize: 13, color: muted, height: 1.4),
          ),
          const SizedBox(height: 22),
          _stepLabel('1', 'MONTH'),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _yearDropdown()),
              const SizedBox(width: 12),
              Expanded(child: _monthDropdown()),
            ],
          ),
          const SizedBox(height: 22),
          Row(
            children: [
              Expanded(child: _stepLabel('2', 'DEPARTMENT & GROUP')),
              if (selectedDept != null)
                TextButton(
                  onPressed: () => _tabs.animateTo(1),
                  style: TextButton.styleFrom(
                    foregroundColor: brand,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                  child: const Text('Manage groups'),
                ),
            ],
          ),
          const SizedBox(height: 10),
          _deptDropdown(),
          const SizedBox(height: 12),
          if (selectedDept == null)
            _hint('Select a department to load groups.')
          else if (_groupsLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: RotatingFlower()),
            )
          else if (groups.isEmpty)
            _hint(
              'No groups yet for this department.',
              action: 'Create group',
              onAction: () => _tabs.animateTo(1),
            )
          else
            ...groups.map(_groupChoice),
          const SizedBox(height: 22),
          _stepLabel('3', 'POINTS'),
          const SizedBox(height: 10),
          TextField(
            controller: _pointsController,
            enabled: selectedGroupId != null,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: ink,
            ),
            decoration: _decoration(
              hint: selectedGroupId == null
                  ? 'Select a group first'
                  : 'Enter score 0–100',
            ).copyWith(
              suffixText: '/ 100',
              suffixStyle: TextStyle(
                fontWeight: FontWeight.w600,
                color: muted,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryCard() {
    final canSave = selectedDept != null &&
        selectedGroupId != null &&
        _pointsController.text.trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Summary',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          const SizedBox(height: 16),
          _summaryRow('Month', _monthLabel),
          _summaryRow('Department', selectedDept ?? '—'),
          _summaryRow('Group', _selectedGroupName ?? '—'),
          _summaryRow('Score', _scoreLabel),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: AppButton(
              text: 'Save score',
              isLoading: _saving,
              color: brand,
              txtcolor: Colors.white,
              onPressed: (!canSave || _saving) ? null : _savePoints,
            ),
          ),
          const SizedBox(height: 10),
          Center(
            child: Text(
              canSave
                  ? 'Ready to save'
                  : 'Complete steps 1–3 to save',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ),
        ],
      ),
    );
  }

  Widget _summaryRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 88,
            child: Text(
              label,
              style: TextStyle(fontSize: 13, color: muted),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepLabel(String num, String title) {
    return Row(
      children: [
        Container(
          width: 22,
          height: 22,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: brandSoft,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            num,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: brand,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Text(
          title,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            color: muted,
            letterSpacing: 0.6,
          ),
        ),
      ],
    );
  }

  // ── Groups page ──────────────────────────────────────────────────────────

  Widget _groupsPage({required bool wide}) {
    final query = _memberQuery.trim().toLowerCase();
    final available = _deptUsers
        .where(
          (user) =>
              user.userId != _leaderId &&
              (query.isEmpty ||
                  user.displayName.toLowerCase().contains(query)),
        )
        .toList();
    final pad = wide
        ? EdgeInsets.zero
        : const EdgeInsets.fromLTRB(16, 0, 16, 28);

    final create = _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Create group',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _usersLoading
                ? 'Loading staff…'
                : '${available.length} staff available',
            style: TextStyle(fontSize: 12.5, color: muted),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _zoneController,
            decoration: _decoration(hint: 'Zone no'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _floorController,
            decoration: _decoration(hint: 'Floor'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _groupNameController,
            decoration: _decoration(hint: 'Team name'),
          ),
          const SizedBox(height: 10),
          Text(
            'Area / Dept: ${selectedDept ?? 'Select a department'}',
            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: ink),
          ),
          const SizedBox(height: 10),
          _personDropdown(
            label: 'Auditor',
            value: _auditorId,
            users: allUsers,
            onChanged: (id) => setState(() => _auditorId = id),
          ),
          const SizedBox(height: 10),
          _personDropdown(
            label: 'Leader',
            value: _leaderId,
            users: _deptUsers,
            onChanged: (id) => setState(() {
              _leaderId = id;
              if (id != null) _pickedMemberIds.remove(id);
            }),
          ),
          const SizedBox(height: 8),
          Text('Members', style: TextStyle(fontSize: 12.5, color: muted)),
          const SizedBox(height: 8),
          TextField(
            style: const TextStyle(
              color: Colors.black,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
            decoration: _decoration(hint: 'Search members…').copyWith(
              prefixIcon: Icon(Icons.search, size: 18, color: muted),
            ),
            onChanged: (value) => setState(() => _memberQuery = value),
          ),
          const SizedBox(height: 8),
          if (_usersLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Center(child: RotatingFlower()),
            )
          else if (!_usersLoaded)
            _hint('Staff list will load when you open Groups.')
          else if (available.isEmpty)
            _hint(
              query.isEmpty
                  ? 'No staff in this department.'
                  : 'No staff match that search.',
            )
          else
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: available.map((user) {
                final checked = _pickedMemberIds.contains(user.userId);
                return FilterChip(
                  selected: checked,
                  label: Text(user.displayName),
                  showCheckmark: false,
                  selectedColor: brandSoft,
                  labelStyle: TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                    color: checked ? brand : ink,
                  ),
                  side: BorderSide(color: checked ? brand : line),
                  backgroundColor: canvas,
                  onSelected: (v) {
                    setState(() {
                      if (v) {
                        _pickedMemberIds.add(user.userId);
                      } else {
                        _pickedMemberIds.remove(user.userId);
                      }
                    });
                  },
                );
              }).toList(),
            ),
          if (_pickedMemberIds.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              '${_pickedMemberIds.length} selected',
              style: TextStyle(fontSize: 12, color: muted),
            ),
          ],
          const SizedBox(height: 14),
          SizedBox(
            width: wide ? 200 : double.infinity,
            height: 44,
            child: AppButton(
              text: 'Create group',
              isLoading: _saving,
              color: brand,
              txtcolor: Colors.white,
              onPressed: _saving || _usersLoading ? null : _createGroup,
            ),
          ),
        ],
      ),
    );

    final list = _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Active groups',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: ink,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            groups.isEmpty
                ? 'No groups in this department'
                : '${groups.length} ${groups.length == 1 ? 'group' : 'groups'}',
            style: TextStyle(fontSize: 12.5, color: muted),
          ),
          const SizedBox(height: 14),
          if (_groupsLoading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: RotatingFlower()),
            )
          else if (groups.isEmpty)
            _hint('Create the first group for this department.')
          else
            ...groups.map((g) {
              final id = int.tryParse('${g['id']}') ?? 0;
              final names = _memberNames(g);
              final zone = '${g['zoneNo'] ?? ''}'.trim();
              final floor = '${g['floor'] ?? ''}'.trim();
              final leader = '${g['leaderName'] ?? ''}'.trim();
              final auditor = '${g['auditorName'] ?? ''}'.trim();
              final memberCount = g['memberCount'] ?? names.length;
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: line),
                  color: canvas,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${g['teamName'] ?? g['name'] ?? 'Group'}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: brand,
                                  fontSize: 13,
                                ),
                              ),
                              if (zone.isNotEmpty || floor.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    if (zone.isNotEmpty) 'Zone $zone',
                                    if (floor.isNotEmpty) 'Floor $floor',
                                  ].join('  ·  '),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF111111),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Remove group',
                          visualDensity: VisualDensity.compact,
                          onPressed: id <= 0 || _saving
                              ? null
                              : () => _removeGroup(id),
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _groupMetaLine(
                      'Leader',
                      leader.isEmpty ? '—' : leader,
                      const Color(0xFF0F766E),
                    ),
                    _groupMetaLine(
                      'Auditor',
                      auditor.isEmpty ? '—' : auditor,
                      const Color(0xFF1D4ED8),
                    ),
                    _groupMetaLine(
                      'Members',
                      names.isEmpty ? '$memberCount selected' : names.join(', '),
                      const Color(0xFF9A3412),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );

    return ListView(
      padding: pad.add(const EdgeInsets.only(bottom: 28)),
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Department',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: ink,
                ),
              ),
              const SizedBox(height: 12),
              _deptDropdown(),
            ],
          ),
        ),
        if (selectedDept != null) ...[
          const SizedBox(height: 12),
          if (wide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: create),
                const SizedBox(width: 16),
                Expanded(child: list),
              ],
            )
          else ...[
            create,
            const SizedBox(height: 12),
            list,
          ],
        ],
      ],
    );
  }

  // ── History page ─────────────────────────────────────────────────────────

  Widget _historyPage({required bool wide}) {
    final padH = wide ? 0.0 : 16.0;
    final grouped = _historyByMonth;

    return Column(
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(padH, 0, padH, 0),
          child: _card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'History',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Dept · Year · Points. Tap a row to see group name, members, and points.',
                  style: TextStyle(fontSize: 12.5, color: muted),
                ),
                const SizedBox(height: 12),
                if (wide)
                  Row(
                    children: [
                      Expanded(
                        child: _yearDropdown(onChangedExtra: _loadHistory),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: _deptDropdown(
                          onChangedExtra: () {
                            _loadGroups();
                            _loadHistory();
                          },
                        ),
                      ),
                    ],
                  )
                else ...[
                  _yearDropdown(onChangedExtra: _loadHistory),
                  const SizedBox(height: 10),
                  _deptDropdown(
                    onChangedExtra: () {
                      _loadGroups();
                      _loadHistory();
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: _historyLoading
              ? const Center(child: RotatingFlower())
              : selectedDept == null
                  ? Padding(
                      padding: EdgeInsets.all(padH == 0 ? 0 : 16).add(
                        const EdgeInsets.only(top: 12),
                      ),
                      child: _hint('Select a department to load history.'),
                    )
                  : grouped.isEmpty
                      ? Padding(
                          padding: EdgeInsets.all(padH == 0 ? 0 : 16).add(
                            const EdgeInsets.only(top: 12),
                          ),
                          child: _hint(
                            'No 5S scores for $selectedYear · $selectedDept.',
                          ),
                        )
                      : Column(
                          children: [
                            Padding(
                              padding: EdgeInsets.fromLTRB(padH, 12, padH, 0),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: canvas,
                                  borderRadius: const BorderRadius.vertical(
                                    top: Radius.circular(14),
                                  ),
                                  border: Border.all(color: line),
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 3,
                                      child: Text(
                                        'Dept',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: muted,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        'Year',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: muted,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        'Month',
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: muted,
                                        ),
                                      ),
                                    ),
                                    Expanded(
                                      flex: 2,
                                      child: Text(
                                        'Points',
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w700,
                                          color: muted,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 28),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              child: ListView.builder(
                                padding: EdgeInsets.fromLTRB(padH, 0, padH, 28),
                                itemCount: grouped.length,
                                itemBuilder: (context, index) {
                                  final entry = grouped[index];
                                  final parts = entry.key.split('-');
                                  final monthNum =
                                      int.tryParse(parts.last) ?? 0;
                                  final yearNum =
                                      int.tryParse(parts.first) ??
                                          selectedYear;
                                  final rows = entry.value;
                                  final deptAvg = num.tryParse(
                                        '${rows.first['departmentAverage']}',
                                      ) ??
                                      _avgOfGroupPoints(rows);
                                  return _historyMonthExpandableRow(
                                    keyName: entry.key,
                                    year: yearNum,
                                    month: monthNum,
                                    dept: selectedDept ?? '',
                                    deptAvg: deptAvg,
                                    groupRows: rows,
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
        ),
      ],
    );
  }

  num _avgOfGroupPoints(List<Map<String, dynamic>> rows) {
    if (rows.isEmpty) return 0;
    final byGroup = <int, List<num>>{};
    for (final r in rows) {
      final gid = int.tryParse('${r['groupId']}') ?? r.hashCode;
      final pts = num.tryParse('${r['points']}') ?? 0;
      byGroup.putIfAbsent(gid, () => []).add(pts);
    }
    final groupAvgs = byGroup.values
        .map((list) => list.reduce((a, b) => a + b) / list.length)
        .toList();
    if (groupAvgs.isEmpty) return 0;
    return groupAvgs.reduce((a, b) => a + b) / groupAvgs.length;
  }

  String _membersForGroupId(int? groupId) {
    if (groupId == null || groupId <= 0) return 'No members listed';
    for (final g in groups) {
      if (int.tryParse('${g['id']}') == groupId) {
        final names = _memberNames(g);
        if (names.isEmpty) {
          return '${g['memberCount'] ?? 0} members';
        }
        return names.join(', ');
      }
    }
    return 'No members listed';
  }

  Widget _historyMonthExpandableRow({
    required String keyName,
    required int year,
    required int month,
    required String dept,
    required num deptAvg,
    required List<Map<String, dynamic>> groupRows,
  }) {
    final expanded = _expandedHistoryMonths.contains(keyName);

    return Container(
      decoration: BoxDecoration(
        color: surface,
        border: Border(
          left: BorderSide(color: line),
          right: BorderSide(color: line),
          bottom: BorderSide(color: line),
        ),
      ),
      child: Column(
        children: [
          Material(
            color: expanded ? brandSoft.withValues(alpha: 0.35) : Colors.transparent,
            child: InkWell(
              onTap: () {
                setState(() {
                  if (expanded) {
                    _expandedHistoryMonths.remove(keyName);
                  } else {
                    _expandedHistoryMonths.add(keyName);
                  }
                });
              },
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
                child: Row(
                  children: [
                    Expanded(
                      flex: 3,
                      child: Text(
                        dept,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        '$year',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        _monthName(month),
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: ink,
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 2,
                      child: Text(
                        deptAvg.toStringAsFixed(deptAvg % 1 == 0 ? 0 : 1),
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: brand,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 28,
                      child: Icon(
                        expanded
                            ? Icons.keyboard_arrow_up_rounded
                            : Icons.keyboard_arrow_down_rounded,
                        color: muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, color: line),
            Container(
              width: double.infinity,
              color: canvas,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Groups',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  ...groupRows.map((row) {
                    final points = num.tryParse('${row['points']}');
                    final gid = int.tryParse('${row['groupId']}');
                    final members = _membersForGroupId(gid);
                    return Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: surface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: line),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${row['groupName'] ?? 'Group'}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 13.5,
                                    color: ink,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  members,
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 1.35,
                                    color: muted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 12),
                          Text(
                            points == null ? '—' : '$points',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 16,
                              color: points == null ? muted : brand,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _th(String text, {required int flex, TextAlign align = TextAlign.left}) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        textAlign: align,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: muted,
          letterSpacing: 0.2,
        ),
      ),
    );
  }

  Widget _td(String text, {required int flex, bool bold = false}) {
    return Expanded(
      flex: flex,
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13.5,
          fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
          color: ink,
        ),
      ),
    );
  }

  // ── Shared ───────────────────────────────────────────────────────────────

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: line),
      ),
      child: child,
    );
  }

  Widget _groupChoice(Map<String, dynamic> g) {
    final id = int.tryParse('${g['id']}');
    final selected = id != null && id == selectedGroupId;
    final names = _memberNames(g);
    final zone = '${g['zoneNo'] ?? ''}'.trim();
    final floor = '${g['floor'] ?? ''}'.trim();
    final place = [
      if (zone.isNotEmpty) 'Zone $zone',
      if (floor.isNotEmpty) 'Floor $floor',
    ].join('  ·  ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: id == null ? null : () => setState(() => selectedGroupId = id),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? brand : line,
              width: selected ? 1.4 : 1,
            ),
            color: selected ? brandSoft : canvas,
          ),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                size: 18,
                color: selected ? brand : muted,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${g['teamName'] ?? g['name'] ?? 'Group'}',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: brand,
                        fontSize: 13,
                      ),
                    ),
                    if (place.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        place,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF111111),
                        ),
                      ),
                    ],
                    const SizedBox(height: 2),
                    Text(
                      names.isEmpty
                          ? '${g['memberCount'] ?? 0} members'
                          : names.join(', '),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF111111),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hint(String text, {String? action, VoidCallback? onAction}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 14),
      decoration: BoxDecoration(
        color: canvas,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: line),
      ),
      child: Column(
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(color: muted, height: 1.35, fontSize: 13),
          ),
          if (action != null && onAction != null) ...[
            const SizedBox(height: 6),
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: brand),
              child: Text(action),
            ),
          ],
        ],
      ),
    );
  }

  Widget _groupMetaLine(String label, String value, Color labelColor) {
    const black = Color(0xFF111111);
    return Padding(
      padding: const EdgeInsets.only(top: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: labelColor,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 12.5,
                height: 1.35,
                fontWeight: FontWeight.w600,
                color: black,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<String> _memberNames(Map<String, dynamic> g) {
    final members = g['members'];
    final names = <String>[];
    if (members is List) {
      for (final m in members) {
        if (m is Map && m['name'] != null) names.add('${m['name']}');
      }
    }
    return names;
  }

  TextStyle get _dropdownTextStyle => const TextStyle(
        color: Colors.black,
        fontSize: 13,
        fontWeight: FontWeight.bold,
      );

  Widget _yearDropdown({VoidCallback? onChangedExtra}) {
    final years = List.generate(5, (i) => DateTime.now().year - i);
    return DropdownButtonFormField<int>(
      value: selectedYear,
      isExpanded: true,
      style: _dropdownTextStyle,
      dropdownColor: Colors.white,
      iconEnabledColor: Colors.black87,
      decoration: _decoration(label: 'Year'),
      items: years
          .map(
            (y) => DropdownMenuItem(
              value: y,
              child: Text('$y', style: _dropdownTextStyle),
            ),
          )
          .toList(),
      onChanged: (v) {
        if (v == null) return;
        setState(() => selectedYear = v);
        onChangedExtra?.call();
      },
    );
  }

  Widget _monthDropdown({VoidCallback? onChangedExtra}) {
    return DropdownButtonFormField<int>(
      value: selectedMonth,
      isExpanded: true,
      style: _dropdownTextStyle,
      dropdownColor: Colors.white,
      iconEnabledColor: Colors.black87,
      decoration: _decoration(label: 'Month'),
      items: List.generate(12, (i) => i + 1)
          .map(
            (m) => DropdownMenuItem(
              value: m,
              child: Text(_monthName(m), style: _dropdownTextStyle),
            ),
          )
          .toList(),
      onChanged: (v) {
        if (v == null) return;
        setState(() => selectedMonth = v);
        onChangedExtra?.call();
      },
    );
  }

  Widget _deptDropdown({VoidCallback? onChangedExtra}) {
    return Autocomplete<String>(
      key: ValueKey('dept-${selectedDept ?? 'none'}'),
      initialValue: TextEditingValue(text: selectedDept ?? ''),
      optionsBuilder: (textEditingValue) {
        final q = textEditingValue.text.trim().toLowerCase();
        if (q.isEmpty) return allDepartments;
        return allDepartments.where((d) => d.toLowerCase().contains(q));
      },
      displayStringForOption: (o) => o,
      onSelected: (val) async {
        _deptSearchController.text = val;
        await _onDeptChanged(val);
        onChangedExtra?.call();
      },
      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
        return TextField(
          controller: controller,
          focusNode: focusNode,
          style: _dropdownTextStyle,
          decoration: _decoration(
            label: 'Department',
            hint: 'Search department…',
          ).copyWith(
            prefixIcon: Icon(Icons.search, size: 18, color: muted),
            suffixIcon: controller.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear',
                    icon: Icon(Icons.close, size: 16, color: muted),
                    onPressed: () async {
                      controller.clear();
                      await _onDeptChanged(null);
                      onChangedExtra?.call();
                    },
                  )
                : Icon(Icons.arrow_drop_down, color: muted),
          ),
          onChanged: (val) {
            if (selectedDept != null &&
                val.trim().toLowerCase() != selectedDept!.toLowerCase()) {
              setState(() {
                selectedDept = null;
                selectedGroupId = null;
                groups = [];
              });
            }
          },
          onSubmitted: (val) async {
            final q = val.trim().toLowerCase();
            if (q.isEmpty) return;
            String? match;
            for (final d in allDepartments) {
              if (d.toLowerCase() == q) {
                match = d;
                break;
              }
            }
            match ??= allDepartments.cast<String?>().firstWhere(
                  (d) => d!.toLowerCase().contains(q),
                  orElse: () => null,
                );
            if (match != null) {
              controller.text = match;
              await _onDeptChanged(match);
              onChangedExtra?.call();
            }
          },
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240, maxWidth: 420),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final option = options.elementAt(index);
                  return ListTile(
                    dense: true,
                    title: Text(option, style: _dropdownTextStyle),
                    onTap: () => onSelected(option),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  String _personLabel(UserModel user) {
    final name = user.displayName.isEmpty ? user.name : user.displayName;
    if (user.department.trim().isEmpty) return name;
    return '$name · ${user.department}';
  }

  Widget _personDropdown({
    required String label,
    required int? value,
    required List<UserModel> users,
    required ValueChanged<int?> onChanged,
  }) {
    const itemStyle = TextStyle(
      color: Colors.black,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );
    UserModel? selected;
    for (final user in users) {
      if (user.userId == value) selected = user;
    }
    return Autocomplete<UserModel>(
      key: ValueKey('$label-${value ?? 0}-${users.length}'),
      initialValue: TextEditingValue(
        text: selected == null ? '' : _personLabel(selected),
      ),
      displayStringForOption: _personLabel,
      optionsBuilder: (textEditingValue) {
        final q = textEditingValue.text.trim().toLowerCase();
        if (q.isEmpty) return users;
        return users.where((user) {
          final name = user.displayName.toLowerCase();
          final dept = user.department.toLowerCase();
          return name.contains(q) || dept.contains(q);
        });
      },
      onSelected: (user) => onChanged(user.userId),
      fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
        return TextField(
          controller: controller,
          focusNode: focusNode,
          style: itemStyle,
          decoration: _decoration(
            label: label,
            hint: 'Search $label…',
          ).copyWith(
            prefixIcon: Icon(Icons.search, size: 18, color: muted),
            suffixIcon: controller.text.isNotEmpty
                ? IconButton(
                    tooltip: 'Clear',
                    icon: Icon(Icons.close, size: 16, color: muted),
                    onPressed: () {
                      controller.clear();
                      onChanged(null);
                    },
                  )
                : const Icon(Icons.arrow_drop_down, color: Colors.black),
          ),
          onChanged: (text) {
            if (value != null &&
                text.trim() != (selected == null ? '' : _personLabel(selected))) {
              onChanged(null);
            }
          },
        );
      },
      optionsViewBuilder: (context, onSelected, options) {
        return Align(
          alignment: Alignment.topLeft,
          child: Material(
            elevation: 4,
            color: Colors.white,
            borderRadius: BorderRadius.circular(10),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240, maxWidth: 420),
              child: ListView.builder(
                padding: EdgeInsets.zero,
                shrinkWrap: true,
                itemCount: options.length,
                itemBuilder: (context, index) {
                  final user = options.elementAt(index);
                  return ListTile(
                    dense: true,
                    title: Text(_personLabel(user), style: itemStyle),
                    onTap: () => onSelected(user),
                  );
                },
              ),
            ),
          ),
        );
      },
    );
  }

  InputDecoration _decoration({String? hint, String? label}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: TextStyle(color: muted, fontSize: 13),
      hintStyle: TextStyle(color: muted.withValues(alpha: 0.8)),
      filled: true,
      fillColor: surface,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: line),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: line),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: brand, width: 1.2),
      ),
      disabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: line),
      ),
    );
  }

  String _monthName(int m) {
    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    if (m < 1 || m > 12) return '$m';
    return months[m - 1];
  }
}
