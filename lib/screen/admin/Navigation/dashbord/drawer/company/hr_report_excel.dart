import 'package:staff_work_track/screen/super%20admin/Navigation/Reports/report_export.dart';

class HrReportExcel {
  static Future<String> save({
    required String fileTitle,
    required String title,
    required String period,
    required String scope,
    required String unit,
    required List<Map<String, dynamic>> rows,
    required String Function(Map<String, dynamic> item) departmentOf,
    required String Function(Map<String, dynamic> item) nameOf,
    required List<String> detailHeaders,
    required List<String> Function(Map<String, dynamic> item) detailOf,
    String Function(List<Map<String, dynamic>> rows)? extraOf,
    List<String> countTypes = const [],
    String Function(Map<String, dynamic> item)? typeOf,
  }) {
    final people = _people(rows, departmentOf, nameOf);
    final departments = <String, List<_Person>>{};
    for (final person in people) {
      departments.putIfAbsent(person.department, () => []).add(person);
    }
    final departmentNames = departments.keys.toList()..sort();
    final subtitle = "$period · $scope · Approved";
    final withExtra = extraOf != null;
    final typeLabels = [
      for (final type in countTypes) type.trim().toUpperCase(),
    ].where((type) => type.isNotEmpty).toList();
    List<String> typeCells(List<Map<String, dynamic>> source) {
      return [
        for (final type in typeLabels) "${_typeCount(source, type, typeOf)}",
      ];
    }

    final summaryHeaders = [
      "Department",
      "Staff",
      unit,
      ...typeLabels,
      if (withExtra) "Hours",
    ];
    final staffHeaders = summaryHeaders;

    final departmentRows = <List<String>>[];
    var staffTotal = 0;
    var unitTotal = 0;
    double hoursTotal = 0;
    var hoursKnown = false;
    for (final name in departmentNames) {
      final group = departments[name]!;
      final count = group.fold<int>(0, (sum, person) => sum + person.rows.length);
      staffTotal += group.length;
      unitTotal += count;
      final hours = _hours(group, extraOf);
      if (hours != null) {
        hoursKnown = true;
        hoursTotal += _number(hours);
      }
      departmentRows.add([
        _label(name),
        "${group.length}",
        "$count",
        ...typeCells([for (final person in group) ...person.rows]),
        if (withExtra) hours ?? "—",
      ]);
    }
    departmentRows.add([
      "Month total",
      "$staffTotal",
      "$unitTotal",
      ...typeCells(rows),
      if (withExtra) hoursKnown ? _trimNumber(hoursTotal) : "—",
    ]);

    final staffRows = <List<String>>[];
    final staffTotals = <int>{};
    for (final name in departmentNames) {
      final group = List<_Person>.from(departments[name]!)
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      final departmentRowsForGroup = [
        for (final person in group) ...person.rows,
      ];
      staffTotals.add(staffRows.length);
      staffRows.add([
        _label(name),
        "${group.length} staff",
        "${departmentRowsForGroup.length}",
        ...typeCells(departmentRowsForGroup),
        if (withExtra) _hours(group, extraOf) ?? "—",
      ]);
      for (final person in group) {
        staffRows.add([
          _label(person.department),
          person.name,
          "${person.rows.length}",
          ...typeCells(person.rows),
          if (withExtra) extraOf(person.rows),
        ]);
      }
    }
    staffTotals.add(staffRows.length);
    staffRows.add([
      "Month total",
      "$staffTotal staff",
      "$unitTotal",
      ...typeCells(rows),
      if (withExtra) hoursKnown ? _trimNumber(hoursTotal) : "—",
    ]);

    final detailRows = <List<String>>[];
    for (final person in people) {
      for (final item in person.rows) {
        detailRows.add([
          _label(person.department),
          person.name,
          "${person.rows.length}",
          ...detailOf(item),
        ]);
      }
    }

    return ReportExport.saveWorkbook(
      fileTitle: fileTitle,
      sheets: [
        ReportSheet(
          name: "Departments",
          title: title,
          subtitle: "$subtitle. Each department total, then the month total.",
          headers: summaryHeaders,
          rows: departmentRows,
          totalRows: {departmentRows.length - 1},
        ),
        ReportSheet(
          name: "Staff",
          title: title,
          subtitle: typeLabels.isEmpty
              ? "$subtitle. Department total, then each person, then the month total."
              : "$subtitle. Department total, then each person with ${typeLabels.join(" and ")} counts, then the month total.",
          headers: staffHeaders,
          rows: staffRows,
          totalRows: staffTotals,
        ),
        ReportSheet(
          name: "Details",
          title: title,
          subtitle:
              "$subtitle. The $unit column is that person's total for this sheet.",
          headers: ["Department", "Staff", unit, ...detailHeaders],
          rows: detailRows,
        ),
      ],
    );
  }

  static List<_Person> _people(
    List<Map<String, dynamic>> rows,
    String Function(Map<String, dynamic> item) departmentOf,
    String Function(Map<String, dynamic> item) nameOf,
  ) {
    final people = <String, _Person>{};
    final order = <String>[];
    for (final item in rows) {
      final department = departmentOf(item);
      final name = nameOf(item);
      final key = "$department|$name";
      final person = people.putIfAbsent(key, () {
        order.add(key);
        return _Person(department, name);
      });
      person.rows.add(item);
    }
    return [for (final key in order) people[key]!];
  }

  static String _label(String department) {
    return department.replaceAll(" Department", "");
  }

  static String? _hours(
    List<_Person> people,
    String Function(List<Map<String, dynamic>> rows)? extraOf,
  ) {
    if (extraOf == null) return null;
    final rows = [for (final person in people) ...person.rows];
    return extraOf(rows);
  }

  static int _typeCount(
    List<Map<String, dynamic>> rows,
    String type,
    String Function(Map<String, dynamic> item)? typeOf,
  ) {
    if (typeOf == null) return 0;
    final wanted = type.trim().toUpperCase();
    var count = 0;
    for (final item in rows) {
      if (typeOf(item).trim().toUpperCase() == wanted) count++;
    }
    return count;
  }

  static double _number(String value) => double.tryParse(value) ?? 0;

  static String _trimNumber(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(2);
  }
}

class _Person {
  final String department;
  final String name;
  final List<Map<String, dynamic>> rows = [];

  _Person(this.department, this.name);
}
