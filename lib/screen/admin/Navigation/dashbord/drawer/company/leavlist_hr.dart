import 'package:flutter/material.dart';
import 'package:staff_work_track/core/responsive/app_layout.dart';
import 'package:staff_work_track/core/theme/web_theme.dart';
import 'package:staff_work_track/core/widgets/loading.dart';
import 'package:staff_work_track/core/widgets/msgsnackbar.dart';
import 'package:staff_work_track/core/widgets/web_ui.dart';
import 'package:staff_work_track/screen/admin/Navigation/dashbord/drawer/company/hr_report_excel.dart';
import 'package:staff_work_track/services/dashboard_service.dart';

class HrLeaves extends StatefulWidget {
  const HrLeaves({super.key});

  @override
  State<HrLeaves> createState() => _HrLeavesState();
}

class _HrLeavesState extends State<HrLeaves> {
  List<Map<String, dynamic>> allLeaves = [];
  List<Map<String, dynamic>> filteredLeaves = [];

  List<String> departments = ["All Departments"];

  String selectedDepartment = "All Departments";
  String _query = "";

  DateTime selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  bool isLoading = false;
  bool _downloading = false;

  @override
  void initState() {
    super.initState();

    _loadLeaves();
  }

  Future<void> _loadLeaves() async {
    if (mounted) {
      setState(() {
        isLoading = true;
      });
    }

    try {
      final data = await DashboardService.getHrLeaves();

      if (!mounted) return;

      setState(() {
        allLeaves = data;

        _buildDepartments();

        if (!departments.contains(selectedDepartment)) {
          selectedDepartment = "All Departments";
        }

        _applyFilters();
      });
    } catch (e) {
      if (!mounted) return;

      showAppMessage(context, e.toString());
    } finally {
      if (mounted) {
        setState(() {
          isLoading = false;
        });
      }
    }
  }

  bool _leaveOverlapsSelectedMonth(Map<String, dynamic> item) {
    final from = DateTime.tryParse(item["fromDate"]?.toString() ?? "");

    final to =
        DateTime.tryParse(item["toDate"]?.toString() ?? "") ?? from;

    if (from == null) return false;

    final monthStart = DateTime(selectedMonth.year, selectedMonth.month, 1);

    final monthEnd = DateTime(selectedMonth.year, selectedMonth.month + 1, 0);

    final leaveEnd = to ?? from;

    return !leaveEnd.isBefore(monthStart) && !from.isAfter(monthEnd);
  }

  void _buildDepartments() {
    final Set<String> departmentSet = {};

    final monthFiltered = allLeaves.where(_leaveOverlapsSelectedMonth);

    for (final item in monthFiltered) {
      final department = item["department"]?.toString().trim();

      if (department != null && department.isNotEmpty) {
        departmentSet.add(department);
      }
    }

    final sortedDepartments = departmentSet.toList()..sort();

    departments = ["All Departments", ...sortedDepartments];
  }

  void _applyFilters() {
    final monthFiltered = allLeaves.where(_leaveOverlapsSelectedMonth).toList();

    if (selectedDepartment == "All Departments") {
      filteredLeaves = monthFiltered;
    } else {
      filteredLeaves = monthFiltered.where((item) {
        return item["department"]?.toString().trim() == selectedDepartment;
      }).toList();
    }
  }

  DateTime get _earliestMonth {
    final now = DateTime.now();
    return DateTime(now.year - 2, 1);
  }

  DateTime get _latestMonth {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  bool _canShiftMonth(int delta) {
    final next = DateTime(selectedMonth.year, selectedMonth.month + delta);
    final candidate = DateTime(next.year, next.month);
    return !candidate.isBefore(_earliestMonth) && !candidate.isAfter(_latestMonth);
  }

  void _shiftMonth(int delta) {
    if (!_canShiftMonth(delta)) return;
    final next = DateTime(selectedMonth.year, selectedMonth.month + delta);
    setState(() {
      selectedMonth = DateTime(next.year, next.month);
      _buildDepartments();
      if (!departments.contains(selectedDepartment)) {
        selectedDepartment = "All Departments";
      }
      _applyFilters();
    });
  }

  void _chooseDepartment(String department) {
    if (department == selectedDepartment) return;
    setState(() {
      selectedDepartment = department;
      _applyFilters();
    });
  }

  String _deptLabel(String department) {
    if (department == "All Departments") return "All";
    return department.replaceAll(" Department", "");
  }

  Future<void> _selectMonth() async {
    final picked = await showDialog<DateTime>(
      context: context,
      builder: (ctx) => MonthYearPickerDialog(
        initialDate: selectedMonth,
        firstDate: _earliestMonth,
        lastDate: _latestMonth,
      ),
    );

    if (picked == null) return;

    setState(() {
      selectedMonth = picked;

      _buildDepartments();

      if (!departments.contains(selectedDepartment)) {
        selectedDepartment = "All Departments";
      }

      _applyFilters();
    });
  }

  String _monthName(DateTime date) {
    const months = [
      "January", "February", "March", "April", "May", "June",
      "July", "August", "September", "October", "November", "December",
    ];

    return "${months[date.month - 1]} ${date.year}";
  }

  String _monthShort(DateTime date) {
    const months = [
      "Jan", "Feb", "Mar", "Apr", "May", "Jun",
      "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ];
    return "${months[date.month - 1]} ${date.year}";
  }

  String _text(Map<String, dynamic> item, String key) {
    return item[key]?.toString().trim() ?? "";
  }

  String _staffName(Map<String, dynamic> item) {
    final name = _text(item, "name");
    return name.isEmpty ? "Unknown" : name;
  }

  String _departmentOf(Map<String, dynamic> item) {
    final department = _text(item, "department");
    return department.isEmpty ? "Unknown" : department;
  }

  String _sessionOf(Map<String, dynamic> item) {
    final session = _text(item, "leaveType");
    return session.isEmpty ? "Full Day" : session;
  }

  List<Map<String, dynamic>> get _visibleLeaves {
    final query = _query.trim().toLowerCase();
    final rows = query.isEmpty
        ? filteredLeaves
        : filteredLeaves.where((item) {
            final haystack = [
              _staffName(item),
              _departmentOf(item),
              _sessionOf(item),
              _text(item, "leaveTyp"),
              _text(item, "reason"),
            ].join(" ").toLowerCase();
            return haystack.contains(query);
          }).toList();

    final sorted = List<Map<String, dynamic>>.from(rows);
    sorted.sort((a, b) {
      final byDept = _departmentOf(a).toLowerCase().compareTo(
        _departmentOf(b).toLowerCase(),
      );
      if (selectedDepartment == "All Departments" && byDept != 0) {
        return byDept;
      }
      final byName = _staffName(a).toLowerCase().compareTo(
        _staffName(b).toLowerCase(),
      );
      if (byName != 0) return byName;
      final dateA =
          DateTime.tryParse(_text(a, "fromDate")) ?? DateTime(1900);
      final dateB =
          DateTime.tryParse(_text(b, "fromDate")) ?? DateTime(1900);
      return dateA.compareTo(dateB);
    });
    return sorted;
  }

  int _monthLeaveCount(String department) {
    final monthRows = allLeaves.where(_leaveOverlapsSelectedMonth);
    if (department == "All Departments") return monthRows.length;
    return monthRows
        .where((item) => _departmentOf(item) == department)
        .length;
  }

  List<_ReportLine> _reportLines(List<Map<String, dynamic>> rows) {
    final showDept = selectedDepartment == "All Departments";
    final deptLeaves = <String, int>{};
    final deptStaff = <String, Set<String>>{};
    final staffLeaves = <String, int>{};

    for (final item in rows) {
      final department = _departmentOf(item);
      final name = _staffName(item);
      deptLeaves[department] = (deptLeaves[department] ?? 0) + 1;
      deptStaff.putIfAbsent(department, () => <String>{}).add(name);
      final key = "$department|$name";
      staffLeaves[key] = (staffLeaves[key] ?? 0) + 1;
    }

    final lines = <_ReportLine>[];
    String? openDept;
    String? openStaff;
    for (final item in rows) {
      final department = _departmentOf(item);
      final name = _staffName(item);
      if (department != openDept) {
        openDept = department;
        openStaff = null;
        final staffCount = deptStaff[department]?.length ?? 0;
        final leaveCount = deptLeaves[department] ?? 0;
        lines.add(
          _ReportLine.dept(
            showDept ? _deptLabel(department) : _deptLabel(selectedDepartment),
            "$staffCount staff · $leaveCount ${leaveCount == 1 ? 'leave' : 'leaves'}",
          ),
        );
      }
      if (name != openStaff) {
        openStaff = name;
        final count = staffLeaves["$department|$name"] ?? 0;
        lines.add(
          _ReportLine.staff(
            name,
            "$count ${count == 1 ? 'leave' : 'leaves'}",
          ),
        );
      }
      lines.add(_ReportLine.leave(item));
    }
    return lines;
  }

  @override
  Widget build(BuildContext context) {
    final web = WebPushedChrome.isWeb(context);
    final panel = _reportPanel();
    if (!web) {
      return Scaffold(
        appBar: AppBar(
          title: const Text("Leave Reports"),
          leading: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: const Icon(Icons.arrow_back_ios),
          ),
        ),
        body: panel,
      );
    }

    return Scaffold(
      backgroundColor: WebTheme.canvasOf(context),
      body: Padding(
        padding: AppLayout.pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: "Back",
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.maybePop(context),
                  icon: Icon(
                    Icons.arrow_back_rounded,
                    size: 20,
                    color: WebTheme.inkOf(context),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        "Leave Reports",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: WebTheme.inkOf(context),
                        ),
                      ),
                      Text(
                        "Approved leave",
                        style: TextStyle(
                          fontSize: 12,
                          color: WebTheme.mutedOf(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(child: panel),
          ],
        ),
      ),
    );
  }

  Widget _reportPanel() {
    final web = WebPushedChrome.isWeb(context);
    return Container(
      width: double.infinity,
      decoration: web
          ? BoxDecoration(
              color: WebTheme.surfaceOf(context),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: WebTheme.lineOf(context)),
            )
          : null,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final wide = constraints.maxWidth >= 760;
          final rows = _visibleLeaves;
          final lines = _reportLines(rows);
          return Column(
            children: [
              _filterBar(wide: wide, count: rows.length),
              Divider(height: 1, color: WebTheme.lineOf(context)),
              if (wide && rows.isNotEmpty) _tableHead(),
              Expanded(
                child: isLoading
                    ? const Center(child: RotatingFlower())
                    : rows.isEmpty
                    ? _emptyState()
                    : RefreshIndicator(
                        onRefresh: _loadLeaves,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: lines.length,
                          separatorBuilder: (context, index) {
                            if (lines[index].kind != _LineKind.leave) {
                              return const SizedBox.shrink();
                            }
                            return Divider(
                              height: 1,
                              color: WebTheme.lineOf(context),
                            );
                          },
                          itemBuilder: (context, index) {
                            final line = lines[index];
                            if (line.kind == _LineKind.dept) {
                              return _deptHead(line.title, line.meta);
                            }
                            if (line.kind == _LineKind.staff) {
                              return _staffHead(line.title, line.meta);
                            }
                            return _leaveRow(line.item!, wide: wide);
                          },
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _filterBar({required bool wide, required int count}) {
    final countLabel = Text(
      "$count",
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: WebTheme.mutedOf(context),
      ),
    );
    final search = _searchField();
    final dept = _deptMenu();
    final month = _monthSwitch();

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: wide
          ? Row(
              children: [
                SizedBox(width: 168, child: dept),
                const SizedBox(width: 8),
                month,
                const SizedBox(width: 8),
                Expanded(child: search),
                const SizedBox(width: 8),
                countLabel,
                _downloadButton(),
              ],
            )
          : Column(
              children: [
                Row(
                  children: [
                    Expanded(child: dept),
                    const SizedBox(width: 8),
                    month,
                    const SizedBox(width: 8),
                    countLabel,
                    _downloadButton(),
                  ],
                ),
                const SizedBox(height: 6),
                search,
              ],
            ),
    );
  }

  Widget _downloadButton() {
    return IconButton(
      tooltip: "Download Excel",
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      onPressed: _downloading || filteredLeaves.isEmpty ? null : _downloadExcel,
      icon: _downloading
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: WebTheme.brand,
              ),
            )
          : Icon(Icons.download_rounded, size: 18, color: WebTheme.brand),
    );
  }

  Future<void> _downloadExcel() async {
    final rows = _visibleLeaves;
    if (rows.isEmpty || _downloading) return;
    setState(() => _downloading = true);
    try {
      final scope = selectedDepartment == "All Departments"
          ? "All departments"
          : _deptLabel(selectedDepartment);
      final path = await HrReportExcel.save(
        fileTitle: "Leave report ${_monthShort(selectedMonth)}",
        title: "Leave report",
        period: _monthName(selectedMonth),
        scope: scope,
        unit: "Leaves",
        rows: rows,
        departmentOf: _departmentOf,
        nameOf: _staffName,
        countTypes: const ["CL", "LOP"],
        typeOf: (item) => _text(item, "leaveTyp"),
        detailHeaders: const ["Date", "Day", "Type", "Reason"],
        detailOf: (item) => [
          _leaveWhen(item),
          _sessionOf(item),
          _text(item, "leaveTyp").isEmpty ? "—" : _text(item, "leaveTyp"),
          _text(item, "reason").isEmpty ? "—" : _text(item, "reason"),
        ],
      );
      if (!mounted || path.isEmpty) return;
      showAppMessage(context, "Excel downloaded", isError: false);
    } catch (_) {
      if (!mounted) return;
      showAppMessage(context, "Could not download Excel");
    } finally {
      if (mounted) setState(() => _downloading = false);
    }
  }

  InputDecoration _fieldDecoration({String? hint, Widget? prefix}) {
    final line = WebTheme.lineOf(context);
    return InputDecoration(
      isDense: true,
      filled: true,
      fillColor: WebTheme.canvasOf(context),
      hintText: hint,
      hintStyle: TextStyle(fontSize: 12, color: WebTheme.mutedOf(context)),
      prefixIcon: prefix,
      prefixIconConstraints: const BoxConstraints(minWidth: 32, minHeight: 32),
      contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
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
        borderSide: BorderSide(color: WebTheme.brand),
      ),
    );
  }

  Widget _deptMenu() {
    final ink = WebTheme.inkOf(context);
    final line = WebTheme.lineOf(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: WebTheme.canvasOf(context),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: line),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedDepartment,
          isDense: true,
          isExpanded: true,
          icon: Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: ink),
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: ink),
          items: [
            for (final department in departments)
              DropdownMenuItem(
                value: department,
                child: Text(
                  "${_deptLabel(department)} · ${_monthLeaveCount(department)}",
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ),
          ],
          onChanged: (value) {
            if (value == null) return;
            _chooseDepartment(value);
          },
        ),
      ),
    );
  }

  Widget _searchField() {
    return TextField(
      style: TextStyle(fontSize: 12, color: WebTheme.inkOf(context)),
      decoration: _fieldDecoration(
        hint: "Search name, type, or reason",
        prefix: Icon(Icons.search, size: 16, color: WebTheme.mutedOf(context)),
      ),
      onChanged: (value) => setState(() => _query = value),
    );
  }

  Widget _monthSwitch() {
    final ink = WebTheme.inkOf(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _monthStep(Icons.chevron_left_rounded, -1),
        InkWell(
          onTap: _selectMonth,
          borderRadius: BorderRadius.circular(6),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Text(
              _monthShort(selectedMonth),
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: ink,
              ),
            ),
          ),
        ),
        _monthStep(Icons.chevron_right_rounded, 1),
      ],
    );
  }

  Widget _monthStep(IconData icon, int delta) {
    final enabled = _canShiftMonth(delta);
    return IconButton(
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 26, height: 26),
      tooltip: delta < 0 ? "Previous month" : "Next month",
      onPressed: enabled ? () => _shiftMonth(delta) : null,
      icon: Icon(
        icon,
        size: 18,
        color: enabled ? WebTheme.inkOf(context) : WebTheme.mutedOf(context),
      ),
    );
  }

  Widget _deptHead(String title, String meta) {
    return Container(
      width: double.infinity,
      color: WebTheme.brandSoftOf(context),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: WebTheme.inkOf(context),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            meta,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: WebTheme.brand,
            ),
          ),
        ],
      ),
    );
  }

  Widget _staffHead(String name, String count) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 6, 12, 2),
      child: Row(
        children: [
          Expanded(
            child: Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: WebTheme.inkOf(context),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            count,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: WebTheme.brand,
            ),
          ),
        ],
      ),
    );
  }

  Widget _tableHead() {
    final style = TextStyle(
      color: WebTheme.mutedOf(context),
      fontSize: 11,
      fontWeight: FontWeight.w700,
    );
    return Container(
      color: WebTheme.canvasOf(context),
      padding: const EdgeInsets.fromLTRB(28, 6, 12, 6),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text("Date", style: style)),
          Expanded(flex: 2, child: Text("Day", style: style)),
          Expanded(flex: 2, child: Text("Type", style: style)),
          Expanded(flex: 3, child: Text("Reason", style: style)),
        ],
      ),
    );
  }

  String _leaveWhen(Map<String, dynamic> item) {
    const months = [
      "Jan", "Feb", "Mar", "Apr", "May", "Jun",
      "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ];
    final from = DateTime.tryParse(_text(item, "fromDate"));
    final to = DateTime.tryParse(_text(item, "toDate"));
    if (from == null) {
      final raw = _text(item, "fromDate");
      return raw.isEmpty ? "—" : raw;
    }
    String day(DateTime date) => date.day.toString().padLeft(2, "0");
    if (to == null ||
        (to.year == from.year &&
            to.month == from.month &&
            to.day == from.day)) {
      return "${day(from)} ${months[from.month - 1]}";
    }
    if (to.year == from.year && to.month == from.month) {
      return "${day(from)}–${day(to)} ${months[from.month - 1]}";
    }
    return "${day(from)} ${months[from.month - 1]} – ${day(to)} ${months[to.month - 1]}";
  }

  Widget _leaveRow(Map<String, dynamic> item, {required bool wide}) {
    final muted = WebTheme.mutedOf(context);
    final session = _sessionOf(item);
    final type = _text(item, "leaveTyp");
    final reason = _text(item, "reason");
    final cell = TextStyle(fontSize: 12, color: muted);

    if (!wide) {
      final detail = [
        session,
        if (type.isNotEmpty) type,
        if (reason.isNotEmpty) reason,
      ].join(" · ");
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 2, 12, 4),
        child: Row(
          children: [
            Text(_leaveWhen(item), style: cell),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ),
          ],
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 4, 12, 4),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text(_leaveWhen(item), style: cell)),
          Expanded(
            flex: 2,
            child: Text(
              session,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: cell,
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              type.isEmpty ? "—" : type,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: cell,
            ),
          ),
          Expanded(
            flex: 3,
            child: Text(
              reason.isEmpty ? "—" : reason,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: cell,
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() {
    final muted = WebTheme.mutedOf(context);
    final scope = selectedDepartment == "All Departments"
        ? _monthName(selectedMonth)
        : "${_deptLabel(selectedDepartment)} · ${_monthShort(selectedMonth)}";
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.event_busy_outlined, size: 28, color: muted),
            const SizedBox(height: 8),
            Text(
              "No approved leaves",
              style: TextStyle(
                color: WebTheme.inkOf(context),
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              scope,
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

enum _LineKind { dept, staff, leave }

class _ReportLine {
  final _LineKind kind;
  final String title;
  final String meta;
  final Map<String, dynamic>? item;

  const _ReportLine.dept(this.title, this.meta)
    : kind = _LineKind.dept,
      item = null;

  const _ReportLine.staff(this.title, this.meta)
    : kind = _LineKind.staff,
      item = null;

  const _ReportLine.leave(Map<String, dynamic> leave)
    : kind = _LineKind.leave,
      title = "",
      meta = "",
      item = leave;
}

class MonthYearPickerDialog extends StatefulWidget {
  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;

  const MonthYearPickerDialog({
    super.key,
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
  });

  @override
  State<MonthYearPickerDialog> createState() =>
      _MonthYearPickerDialogState();
}

class _MonthYearPickerDialogState extends State<MonthYearPickerDialog> {
  late int displayedYear;

  static const monthLabels = [
    "Jan", "Feb", "Mar", "Apr", "May", "Jun",
    "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
  ];

  @override
  void initState() {
    super.initState();

    displayedYear = widget.initialDate.year;
  }

  bool _isMonthEnabled(int year, int month) {
    final candidate = DateTime(year, month);

    final first = DateTime(widget.firstDate.year, widget.firstDate.month);

    final last = DateTime(widget.lastDate.year, widget.lastDate.month);

    return !candidate.isBefore(first) && !candidate.isAfter(last);
  }

  void _changeYear(int delta) {
    final newYear = displayedYear + delta;

    if (newYear < widget.firstDate.year || newYear > widget.lastDate.year) {
      return;
    }

    setState(() {
      displayedYear = newYear;
    });
  }

  @override
  Widget build(BuildContext context) {
    final ink = WebTheme.inkOf(context);
    final muted = WebTheme.mutedOf(context);
    return Dialog(
      backgroundColor: WebTheme.surfaceOf(context),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Select month',
              style: TextStyle(
                color: ink,
                fontSize: 16,
                fontWeight: FontWeight.w800,
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  onPressed: displayedYear > widget.firstDate.year
                      ? () => _changeYear(-1)
                      : null,
                  icon: Icon(Icons.chevron_left_rounded, color: ink),
                ),

                Text(
                  "$displayedYear",
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: ink,
                  ),
                ),

                IconButton(
                  onPressed: displayedYear < widget.lastDate.year
                      ? () => _changeYear(1)
                      : null,
                  icon: Icon(Icons.chevron_right_rounded, color: ink),
                ),
              ],
            ),

            const SizedBox(height: 8),

            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: 12,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 3,
                mainAxisSpacing: 8,
                crossAxisSpacing: 8,
                childAspectRatio: 1.6,
              ),
              itemBuilder: (context, index) {
                final month = index + 1;

                final enabled = _isMonthEnabled(displayedYear, month);

                final isSelected =
                    displayedYear == widget.initialDate.year &&
                    month == widget.initialDate.month;

                return InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: enabled
                      ? () => Navigator.pop(
                          context,
                          DateTime(displayedYear, month),
                        )
                      : null,
                  child: Container(
                    decoration: BoxDecoration(
                      color: isSelected
                          ? WebTheme.brand
                          : enabled
                          ? WebTheme.canvasOf(context)
                          : WebTheme.canvasOf(context),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: isSelected
                            ? WebTheme.brand
                            : WebTheme.lineOf(context),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      monthLabels[index],
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: !enabled
                            ? muted
                            : isSelected
                            ? Colors.white
                            : ink,
                      ),
                    ),
                  ),
                );
              },
            ),

            const SizedBox(height: 8),

            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(
                  "Cancel",
                  style: TextStyle(color: WebTheme.brand, fontWeight: FontWeight.w700),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}