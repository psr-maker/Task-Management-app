import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:staff_work_track/Models/getusers.dart';
import 'package:staff_work_track/core/constant/apiurl.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/services/reports_service.dart';
import 'package:staff_work_track/services/superadmin_service.dart';

class DashboardService {
  static const String baseUrl = ApiConstants.apiurl;

  Future<Map<String, dynamic>> getDashboardSummary({required int year}) async {
    final token = await AuthService.getToken();
    final response = await http.get(
      Uri.parse("$baseUrl/Dashboard/dashboard-summary?year=$year"),
      headers: {
        "Content-Type": "application/json",
        if (token != null && token.isNotEmpty) "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      throw Exception("Failed to load dashboard data");
    } else {
      throw Exception("Failed to load dashboard data");
    }
  }

  static Future<List<Map<String, dynamic>>> allgetDepartmentsProductivity({
    required int year,
    int? month,
    int? quarter,
  }) async {
    try {
      // Build query params
      final queryParams = <String, String>{'year': year.toString()};
      if (month != null) queryParams['month'] = month.toString();
      if (quarter != null) queryParams['quarter'] = quarter.toString();

      final uri = Uri.parse(
        '$baseUrl/Dashboard/all-departments-productivity',
      ).replace(queryParameters: queryParams);

      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        return List<Map<String, dynamic>>.from(data['data']);
      } else {
        throw Exception('Failed to load productivity');
      }
    } catch (e) {
      throw Exception('Error: $e');
    }
  }

  static Future<Map<String, dynamic>> fetchmanagerDepartment(
    String department, {
    DateTime? fromDate,
    DateTime? toDate,
  }) async {
    final queryParams = <String, String>{};
    if (fromDate != null) queryParams['fromDate'] = fromDate.toIso8601String();
    if (toDate != null) queryParams['toDate'] = toDate.toIso8601String();

    final uri = Uri.parse(
      '$baseUrl/Dashboard/Manager-dashboard/$department',
    ).replace(queryParameters: queryParams);

    final response = await http.get(uri);

    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception("Failed to load department report");
    }
  }

  static Future<List<UserModel>> getPendingUsers() async {
    final response = await http.get(
      Uri.parse("$baseUrl/Dashboard/pending-users"),
      headers: {"Content-Type": "application/json"},
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to load users");
    }

    final Map<String, dynamic> json = jsonDecode(response.body);

    final List list = json['pendingUsers'] ?? [];

    return list.map((e) => UserModel.fromJson(e)).toList();
  }

  static Future<void> approveUser(int userId, bool approve) async {
    final response = await http.post(
      Uri.parse("$baseUrl/Dashboard/approve-user"),
      headers: {"Content-Type": "application/json"},
      body: jsonEncode({"userId": userId, "approve": approve}),
    );

    if (response.statusCode != 200) {
      throw Exception("Approval failed");
    }
  }

  static Future<List<Map<String, dynamic>>> getPunchCorrections({
    required int managerId,
    required int month,
    required int year,
  }) async {
    try {
      final uri = Uri.parse(
        "$baseUrl/Dashboard/punch-corrections"
        "?managerId=$managerId"
        "&month=$month"
        "&year=$year",
      );

      final response = await http.get(
        uri,
        headers: {"Content-Type": "application/json"},
      );

      if (response.statusCode == 200) {
        final List data = jsonDecode(response.body);

        return data.map((item) => Map<String, dynamic>.from(item)).toList();
      }

      if (response.statusCode == 403) {
        throw Exception("You are not authorized to view punch corrections.");
      }

      throw Exception(
        "Failed to load punch corrections (${response.statusCode})",
      );
    } catch (e) {
      throw Exception("Punch correction error: $e");
    }
  }

  static Future<List<Map<String, dynamic>>> getHrLeaves() async {
    try {
      final response = await http.get(
        Uri.parse("$baseUrl/Dashboard/hr-leaves"),
        headers: {"Content-Type": "application/json"},
      );

      if (response.statusCode == 200) {
        final List data = jsonDecode(response.body);

        return data.map((e) => Map<String, dynamic>.from(e)).toList();
      }

      throw Exception("Failed to load approved leaves: ${response.statusCode}");
    } catch (e) {
      throw Exception("Error loading approved leaves: $e");
    }
  }

  /// Approved permissions for every department.
  /// Uses the company permission feed when it exists, otherwise the full
  /// report, then one report per department so Accounts is not limited to
  /// its own department.
  static Future<List<Map<String, dynamic>>> getHrPermissions() async {
    final direct = await _tryOpenList("$baseUrl/Dashboard/hr-permissions");
    if (direct != null) {
      final rows = direct.map(_normalizePermission).where(_isApproved).toList();
      await _fillSenderDepartments(rows);
      return rows;
    }

    final reportUsers = <Map<String, dynamic>>[];

    List<Map<String, dynamic>> fromReport(dynamic list) {
      if (list is! List) return [];
      return list
          .whereType<Map>()
          .map(_normalizePermission)
          .where(_isApproved)
          .toList();
    }

    void keepUsers(dynamic list) {
      if (list is! List) return;
      for (final item in list) {
        if (item is! Map) continue;
        reportUsers.add(Map<String, dynamic>.from(item));
      }
    }

    List<Map<String, dynamic>> openRows = [];
    try {
      final report = await ReportsService.getFullReport();
      keepUsers(report["users"]);
      openRows = fromReport(report["permissionList"]);
    } catch (_) {}

    final openDepartments = openRows
        .map((item) => (item["department"] ?? "").toString().trim())
        .where((name) => name.isNotEmpty)
        .toSet();

    List<String> companyDepartments = [];
    try {
      final leaves = await getHrLeaves();
      companyDepartments = leaves
          .map((item) => (item["department"] ?? "").toString().trim())
          .where((name) => name.isNotEmpty)
          .toSet()
          .toList();
    } catch (_) {}

    List<Map<String, dynamic>> rows = openRows;
    if (openDepartments.length <= 1 &&
        companyDepartments.length > openDepartments.length) {
      final merged = <String, Map<String, dynamic>>{};
      final seenIn = <String, Set<String>>{};
      await Future.wait(
        companyDepartments.map((name) async {
          try {
            final report = await ReportsService.getFullReport(department: name);
            keepUsers(report["users"]);
            for (final item in fromReport(report["permissionList"])) {
              final id = (item["id"] ??
                      "${item["senderId"]}|${item["name"]}|${item["date"]}|${item["fromTime"]}")
                  .toString();
              seenIn.putIfAbsent(id, () => <String>{}).add(name);
              merged.putIfAbsent(id, () => item);
            }
          } catch (_) {}
        }),
      );
      for (final entry in merged.entries) {
        final departments = seenIn[entry.key] ?? const <String>{};
        final current = (entry.value["department"] ?? "").toString().trim();
        if (departments.length == 1 &&
            (current.isEmpty || current.toLowerCase() == "unknown")) {
          entry.value["department"] = departments.first;
          entry.value["_deptInferred"] = true;
        }
      }
      if (merged.isNotEmpty) rows = merged.values.toList();
    }

    if (rows.isEmpty && companyDepartments.isEmpty) {
      throw Exception("Could not load permission reports");
    }

    await _fillSenderDepartments(rows, reportUsers: reportUsers);
    return rows;
  }

  static Future<List<Map<String, dynamic>>?> _tryOpenList(String url) async {
    try {
      final response = await http.get(
        Uri.parse(url),
        headers: {"Content-Type": "application/json"},
      );
      if (response.statusCode != 200) return null;
      final decoded = jsonDecode(response.body);
      if (decoded is! List) return null;
      return decoded
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    } catch (_) {
      return null;
    }
  }

  static Map<String, dynamic> _normalizePermission(Map raw) {
    final item = Map<String, dynamic>.from(raw);
    final sender = item["sender"] ?? item["Sender"] ?? item["user"] ?? item["User"];
    if (sender is Map) {
      item["senderId"] ??= sender["senderId"] ?? sender["userId"] ?? sender["id"];
      item["name"] ??= sender["name"] ?? sender["Name"];
      item["department"] ??= sender["department"] ?? sender["Department"];
    }
    item["id"] ??= item["Id"];
    item["senderId"] ??= _firstValue(item, const [
      "senderId",
      "SenderId",
      "userId",
      "UserId",
      "staffId",
      "StaffId",
      "employeeId",
      "EmployeeId",
      "uid",
      "Uid",
    ]);
    item["name"] ??= _firstText(item, const [
      "name",
      "Name",
      "senderName",
      "SenderName",
      "staffName",
      "StaffName",
      "employeeName",
      "EmployeeName",
      "userName",
      "UserName",
    ]);
    item["department"] ??=
        item["Department"] ??
        item["senderDepartment"] ??
        item["SenderDepartment"] ??
        item["dept"] ??
        item["departmentName"];
    item["date"] ??= item["Date"] ?? item["fromDate"] ?? item["FromDate"];
    item["fromTime"] ??= item["FromTime"];
    item["toTime"] ??= item["ToTime"];
    item["totalHours"] ??= item["TotalHours"] ?? item["totalhours"];
    item["reason"] ??= item["Reason"];
    item["status"] ??= item["Status"];
    return item;
  }

  static bool _isApproved(Map<String, dynamic> item) {
    final status = (item["status"] ?? "").toString().trim().toLowerCase();
    return status.isEmpty || status == "approved";
  }

  /// Puts the permission sender's own department on the row.
  static Future<void> _fillSenderDepartments(
    List<Map<String, dynamic>> rows, {
    List<Map<String, dynamic>> reportUsers = const [],
  }) async {
    if (rows.isEmpty) return;
    final byId = <int, String>{};
    final nameById = <int, String>{};
    final byName = <String, String>{};

    void remember(dynamic id, dynamic name, dynamic department) {
      final dept = (department ?? "").toString().trim();
      final label = (name ?? "").toString().trim();
      final userId = int.tryParse(id?.toString().split("-").first.trim() ?? "");
      if (userId != null && userId > 0 && label.isNotEmpty) {
        nameById[userId] = label;
      }
      if (dept.isEmpty || dept.toLowerCase() == "unknown") return;
      if (userId != null && userId > 0) byId[userId] = dept;
      final key = label.toLowerCase();
      if (key.isNotEmpty) byName[key] = dept;
    }

    for (final user in reportUsers) {
      final model = UserModel.fromJson(user);
      final label = model.displayName.isEmpty ? model.name : model.displayName;
      remember(
        model.userId == 0 ? _senderId(user) : model.userId,
        label,
        model.department,
      );
    }

    try {
      final leaves = await getHrLeaves();
      for (final item in leaves) {
        remember(_senderId(item), item["name"], item["department"]);
      }
    } catch (_) {}

    try {
      final users = await SuperAdminService.getAllUsers();
      for (final user in users) {
        final label = user.displayName.isEmpty ? user.name : user.displayName;
        remember(user.userId, label, user.department);
        remember(user.userId, user.name, user.department);
      }
    } catch (_) {}

    for (final item in rows) {
      final senderId = _senderId(item);
      if ((item["name"] ?? "").toString().trim().isEmpty && senderId != null) {
        final found = nameById[senderId];
        if (found != null && found.isNotEmpty) item["name"] = found;
      }
      final current = (item["department"] ?? "").toString().trim();
      final inferred = item.remove("_deptInferred") == true;
      if (!inferred &&
          current.isNotEmpty &&
          current.toLowerCase() != "unknown") {
        continue;
      }
      final fromId = senderId == null ? null : byId[senderId];
      final fromName =
          byName[(item["name"] ?? "").toString().trim().toLowerCase()];
      final department = (fromId != null && fromId.isNotEmpty)
          ? fromId
          : fromName;
      if (department != null && department.isNotEmpty) {
        item["department"] = department;
      }
    }
  }

  static dynamic _firstValue(Map item, List<String> keys) {
    for (final key in keys) {
      final value = item[key];
      if (value == null) continue;
      final text = value.toString().trim();
      if (text.isEmpty || text.toLowerCase() == "null") continue;
      return value;
    }
    return null;
  }

  static String _firstText(Map item, List<String> keys) {
    final value = _firstValue(item, keys);
    return value == null ? "" : value.toString().trim();
  }

  static int? _senderId(Map item) {
    final value = _firstValue(item, const [
      "senderId",
      "SenderId",
      "userId",
      "UserId",
      "staffId",
      "StaffId",
      "employeeId",
      "EmployeeId",
      "uid",
      "Uid",
    ]);
    if (value == null) return null;
    return int.tryParse(value.toString().split("-").first.trim());
  }
}
