import 'package:flutter/material.dart';
import 'package:staff_work_track/core/responsive/app_layout.dart';
import 'package:staff_work_track/core/theme/web_theme.dart';
import 'package:staff_work_track/core/widgets/loading.dart';
import 'package:staff_work_track/core/widgets/msgsnackbar.dart';
import 'package:staff_work_track/core/widgets/web_ui.dart';
import 'package:staff_work_track/screen/admin/Navigation/dashbord/drawer/company/hr_report_excel.dart';
import 'package:staff_work_track/screen/admin/Navigation/dashbord/drawer/company/leavlist_hr.dart';
import 'package:staff_work_track/services/dashboard_service.dart';
import 'package:staff_work_track/utils/time_utils.dart';

class HrPermissions extends StatefulWidget {
  const HrPermissions({super.key});

  @override
  State<HrPermissions> createState() => _HrPermissionsState();
}

class _HrPermissionsState extends State<HrPermissions> {
  List<Map<String, dynamic>> allItems = [];
  List<Map<String, dynamic>> filteredItems = [];
  List<String> departments = ["All Departments"];
  String selectedDepartment = "All Departments";
  String _query = "";
  DateTime selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);
  bool isLoading = false;
  bool _downloading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) setState(() => isLoading = true);
    try {
      final data = await DashboardService.getHrPermissions();
      if (!mounted) return;
      setState(() {
        allItems = data;
        _buildDepartments();
        if (!departments.contains(selectedDepartment)) {
          selectedDepartment = "All Departments";
        }
        _applyFilters();
      });
    } catch (e) {
      if (!mounted) return;
      showAppMessage(context, e.toString().replaceFirst("Exception: ", ""));
    } finally {
      if (mounted) setState(() => isLoading = false);
    }
  }

  bool _inMonth(Map<String, dynamic> item) {
    final date = DateTime.tryParse(_text(item, "date"));
    if (date == null) return false;
    return date.year == selectedMonth.year && date.month == selectedMonth.month;
  }

  void _buildDepartments() {
    final names = allItems
        .where(_inMonth)
        .map(_departmentOf)
        .where((name) => name != "Unknown" && name.isNotEmpty)
        .toSet()
        .toList()
      ..sort();
    departments = ["All Departments", ...names];
  }

  void _applyFilters() {
    final monthRows = allItems.where(_inMonth).toList();
    if (selectedDepartment == "All Departments") {
      filteredItems = monthRows;
    } else {
      filteredItems = monthRows
          .where((item) => _departmentOf(item) == selectedDepartment)
          .toList();
    }
  }

  DateTime get _earliestMonth => DateTime(DateTime.now().year - 2, 1);
  DateTime get _latestMonth {
    final now = DateTime.now();
    return DateTime(now.year, now.month);
  }

  bool _canShiftMonth(int delta) {
    final next = DateTime(selectedMonth.year, selectedMonth.month + delta);
    final candidate = DateTime(next.year, next.month);
    return !candidate.isBefore(_earliestMonth) &&
        !candidate.isAfter(_latestMonth);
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

  int _monthCount(String department) {
    final monthRows = allItems.where(_inMonth);
    if (department == "All Departments") return monthRows.length;
    return monthRows.where((item) => _departmentOf(item) == department).length;
  }

  List<Map<String, dynamic>> get _visible {
    final query = _query.trim().toLowerCase();
    final rows = query.isEmpty
        ? filteredItems
        : filteredItems.where((item) {
            final haystack = [
              _staffName(item),
              _departmentOf(item),
              _text(item, "reason"),
              _text(item, "fromTime"),
              _text(item, "toTime"),
            ].join(" ").toLowerCase();
            return haystack.contains(query);
          }).toList();
    final sorted = List<Map<String, dynamic>>.from(rows);
    sorted.sort((a, b) {
      final byDept = _departmentOf(a).toLowerCase().compareTo(
        _departmentOf(b).toLowerCase(),
      );
      if (selectedDepartment == "All Departments" && byDept != 0) return byDept;
      final byName = _staffName(a).toLowerCase().compareTo(
        _staffName(b).toLowerCase(),
      );
      if (byName != 0) return byName;
      final dateA = DateTime.tryParse(_text(a, "date")) ?? DateTime(1900);
      final dateB = DateTime.tryParse(_text(b, "date")) ?? DateTime(1900);
      return dateA.compareTo(dateB);
    });
    return sorted;
  }

  List<_PermLine> _lines(List<Map<String, dynamic>> rows) {
    final showDept = selectedDepartment == "All Departments";
    final deptCount = <String, int>{};
    final deptStaff = <String, Set<String>>{};
    final staffCount = <String, int>{};
    for (final item in rows) {
      final department = _departmentOf(item);
      final name = _staffName(item);
      deptCount[department] = (deptCount[department] ?? 0) + 1;
      deptStaff.putIfAbsent(department, () => <String>{}).add(name);
      final key = "$department|$name";
      staffCount[key] = (staffCount[key] ?? 0) + 1;
    }
    final lines = <_PermLine>[];
    String? openDept;
    String? openStaff;
    for (final item in rows) {
      final department = _departmentOf(item);
      final name = _staffName(item);
      if (department != openDept) {
        openDept = department;
        openStaff = null;
        final staff = deptStaff[department]?.length ?? 0;
        final count = deptCount[department] ?? 0;
        lines.add(
          _PermLine.dept(
            showDept ? _deptLabel(department) : _deptLabel(selectedDepartment),
            "$staff staff · $count ${count == 1 ? 'permission' : 'permissions'}",
          ),
        );
      }
      if (name != openStaff) {
        openStaff = name;
        final count = staffCount["$department|$name"] ?? 0;
        lines.add(
          _PermLine.staff(
            name,
            "$count ${count == 1 ? 'permission' : 'permissions'}",
          ),
        );
      }
      lines.add(_PermLine.item(item));
    }
    return lines;
  }

  String _when(Map<String, dynamic> item) {
    const months = [
      "Jan", "Feb", "Mar", "Apr", "May", "Jun",
      "Jul", "Aug", "Sep", "Oct", "Nov", "Dec",
    ];
    final date = DateTime.tryParse(_text(item, "date"));
    if (date == null) {
      final raw = _text(item, "date");
      return raw.isEmpty ? "—" : raw;
    }
    return "${date.day.toString().padLeft(2, '0')} ${months[date.month - 1]}";
  }

  String _clock(dynamic value) {
    final text = TimeUtils.formatTime12(value, empty: "");
    return text.isEmpty ? "—" : text;
  }

  String _hoursText(Map<String, dynamic> item) {
    final raw = _text(item, "totalHours");
    if (raw.isEmpty) return "—";
    final number = double.tryParse(raw);
    if (number == null) return raw;
    if (number == number.roundToDouble()) return number.toInt().toString();
    return number.toStringAsFixed(2);
  }

  String _hoursSum(List<Map<String, dynamic>> rows) {
    var total = 0.0;
    var any = false;
    for (final item in rows) {
      final raw = _text(item, "totalHours");
      final number = double.tryParse(raw);
      double? hours = number;
      if (hours == null && raw.contains(":")) {
        final parts = raw.split(":");
        final h = int.tryParse(parts.first);
        final m = parts.length > 1 ? int.tryParse(parts[1]) : null;
        if (h != null && m != null) hours = h + m / 60;
      }
      if (hours == null) continue;
      any = true;
      total += hours;
    }
    if (!any) return "—";
    if (total == total.roundToDouble()) return total.toInt().toString();
    return total.toStringAsFixed(2);
  }

  Future<void> _downloadExcel() async {
    final rows = _visible;
    if (rows.isEmpty || _downloading) return;
    setState(() => _downloading = true);
    try {
      final scope = selectedDepartment == "All Departments"
          ? "All departments"
          : _deptLabel(selectedDepartment);
      final path = await HrReportExcel.save(
        fileTitle: "Permission report ${_monthShort(selectedMonth)}",
        title: "Permission report",
        period: _monthName(selectedMonth),
        scope: scope,
        unit: "Permissions",
        rows: rows,
        departmentOf: _departmentOf,
        nameOf: _staffName,
        extraOf: _hoursSum,
        detailHeaders: const ["Date", "From", "To", "Hours", "Reason"],
        detailOf: (item) => [
          _when(item),
          _clock(item["fromTime"]),
          _clock(item["toTime"]),
          _hoursText(item),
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

  @override
  Widget build(BuildContext context) {
    final web = WebPushedChrome.isWeb(context);
    final panel = _panel();
    if (!web) {
      return Scaffold(
        appBar: AppBar(
          title: const Text("Permission Reports"),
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
                        "Permission Reports",
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: WebTheme.inkOf(context),
                        ),
                      ),
                      Text(
                        "Approved permission for every department",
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

  Widget _panel() {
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
          final rows = _visible;
          final lines = _lines(rows);
          return Column(
            children: [
              _filters(wide: wide, count: rows.length),
              Divider(height: 1, color: WebTheme.lineOf(context)),
              if (wide && rows.isNotEmpty) _head(),
              Expanded(
                child: isLoading
                    ? const Center(child: RotatingFlower())
                    : rows.isEmpty
                    ? _empty()
                    : RefreshIndicator(
                        onRefresh: _load,
                        child: ListView.separated(
                          physics: const AlwaysScrollableScrollPhysics(),
                          itemCount: lines.length,
                          separatorBuilder: (context, index) {
                            if (lines[index].kind != _PermKind.item) {
                              return const SizedBox.shrink();
                            }
                            return Divider(
                              height: 1,
                              color: WebTheme.lineOf(context),
                            );
                          },
                          itemBuilder: (context, index) {
                            final line = lines[index];
                            if (line.kind == _PermKind.dept) {
                              return _banner(line.title, line.meta, filled: true);
                            }
                            if (line.kind == _PermKind.staff) {
                              return _banner(line.title, line.meta, filled: false);
                            }
                            return _row(line.item!, wide: wide);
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

  Widget _filters({required bool wide, required int count}) {
    final ink = WebTheme.inkOf(context);
    final line = WebTheme.lineOf(context);
    final dept = Container(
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
          items: [
            for (final department in departments)
              DropdownMenuItem(
                value: department,
                child: Text(
                  "${_deptLabel(department)} · ${_monthCount(department)}",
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
    final month = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _step(Icons.chevron_left_rounded, -1),
        InkWell(
          onTap: _selectMonth,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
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
        _step(Icons.chevron_right_rounded, 1),
      ],
    );
    final search = TextField(
      style: TextStyle(fontSize: 12, color: ink),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: WebTheme.canvasOf(context),
        hintText: "Search name or reason",
        hintStyle: TextStyle(fontSize: 12, color: WebTheme.mutedOf(context)),
        prefixIcon: Icon(Icons.search, size: 16, color: WebTheme.mutedOf(context)),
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
      ),
      onChanged: (value) => setState(() => _query = value),
    );
    final countLabel = Text(
      "$count",
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: WebTheme.mutedOf(context),
      ),
    );
    final download = IconButton(
      tooltip: "Download Excel",
      visualDensity: VisualDensity.compact,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(width: 32, height: 32),
      onPressed: _downloading || count == 0 ? null : _downloadExcel,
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

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
      child: wide
          ? Row(
              children: [
                SizedBox(width: 180, child: dept),
                const SizedBox(width: 8),
                month,
                const SizedBox(width: 8),
                Expanded(child: search),
                const SizedBox(width: 8),
                countLabel,
                download,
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
                    download,
                  ],
                ),
                const SizedBox(height: 6),
                search,
              ],
            ),
    );
  }

  Widget _step(IconData icon, int delta) {
    final enabled = _canShiftMonth(delta);
    return IconButton(
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: const BoxConstraints.tightFor(width: 26, height: 26),
      onPressed: enabled ? () => _shiftMonth(delta) : null,
      icon: Icon(
        icon,
        size: 18,
        color: enabled ? WebTheme.inkOf(context) : WebTheme.mutedOf(context),
      ),
    );
  }

  Widget _head() {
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
          Expanded(flex: 2, child: Text("From", style: style)),
          Expanded(flex: 2, child: Text("To", style: style)),
          Expanded(flex: 1, child: Text("Hours", style: style)),
          Expanded(flex: 3, child: Text("Reason", style: style)),
        ],
      ),
    );
  }

  Widget _banner(String title, String meta, {required bool filled}) {
    return Container(
      width: double.infinity,
      color: filled ? WebTheme.brandSoftOf(context) : null,
      padding: EdgeInsets.fromLTRB(12, filled ? 6 : 6, 12, filled ? 6 : 2),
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
          Text(
            meta,
            style: TextStyle(
              fontSize: filled ? 11 : 12,
              fontWeight: FontWeight.w700,
              color: WebTheme.brand,
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(Map<String, dynamic> item, {required bool wide}) {
    final muted = WebTheme.mutedOf(context);
    final cell = TextStyle(fontSize: 12, color: muted);
    final reason = _text(item, "reason");
    if (!wide) {
      return Padding(
        padding: const EdgeInsets.fromLTRB(24, 2, 12, 4),
        child: Text(
          "${_when(item)} · ${_clock(item["fromTime"])}–${_clock(item["toTime"])} · ${_hoursText(item)} h"
          "${reason.isEmpty ? "" : " · $reason"}",
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: muted),
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 4, 12, 4),
      child: Row(
        children: [
          Expanded(flex: 2, child: Text(_when(item), style: cell)),
          Expanded(flex: 2, child: Text(_clock(item["fromTime"]), style: cell)),
          Expanded(flex: 2, child: Text(_clock(item["toTime"]), style: cell)),
          Expanded(flex: 1, child: Text(_hoursText(item), style: cell)),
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

  Widget _empty() {
    return Center(
      child: Text(
        "No approved permissions",
        style: TextStyle(
          color: WebTheme.inkOf(context),
          fontSize: 13,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

enum _PermKind { dept, staff, item }

class _PermLine {
  final _PermKind kind;
  final String title;
  final String meta;
  final Map<String, dynamic>? item;

  const _PermLine.dept(this.title, this.meta)
    : kind = _PermKind.dept,
      item = null;

  const _PermLine.staff(this.title, this.meta)
    : kind = _PermKind.staff,
      item = null;

  const _PermLine.item(Map<String, dynamic> row)
    : kind = _PermKind.item,
      title = "",
      meta = "",
      item = row;
}
