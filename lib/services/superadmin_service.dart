import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:staff_work_track/Models/auditlog.dart';
import 'package:staff_work_track/Models/department.dart';
import 'package:staff_work_track/Models/getusers.dart';
import 'package:staff_work_track/Models/rolesmodel.dart';
import 'package:staff_work_track/Models/userstask.dart';
import 'package:staff_work_track/services/auth_service.dart';
import 'package:staff_work_track/core/constant/apiurl.dart';
import 'package:staff_work_track/core/constant/role_catalog.dart';

class SuperAdminService {
  static const String baseUrl = ApiConstants.apiurl;

  static Future<List<UserModel>> getAllUsers() async {
    try {
      final token = await AuthService.getToken();

      final response = await http.get(
        Uri.parse("$baseUrl/Director/getallusers"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        final raw = decoded is Map
            ? (decoded['users'] ??
                decoded['Users'] ??
                decoded['data'] ??
                decoded['Data'] ??
                [])
            : decoded;
        final List list = raw is List ? raw : [];

        return list
            .whereType<Map>()
            .map((e) => UserModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      } else {
        throw Exception("Failed to load users");
      }
    } catch (e) {
      throw Exception("UserService Error: $e");
    }
  }

  static List<dynamic> parseGoalList(dynamic decoded) {
    if (decoded is List) return decoded;
    if (decoded is Map) {
      for (final key in ['goals', 'Goals', 'data', 'result', 'items']) {
        final value = decoded[key];
        if (value is List) return value;
      }
      if (decoded.containsKey('title') ||
          decoded.containsKey('Title') ||
          decoded.containsKey('goalCode') ||
          decoded.containsKey('GoalCode')) {
        return [decoded];
      }
    }
    return [];
  }

  static Future<List<dynamic>> getGoals() async {
    try {
      final token = await AuthService.getToken();

      final response = await http.get(
        Uri.parse("$baseUrl/Director/GetGoalsWithTasks"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        return parseGoalList(decoded);
      }
      debugPrint("GetGoalsWithTasks failed ${response.statusCode}: ${response.body}");
      throw Exception("Failed to load goals");
    } catch (e) {
      debugPrint("getGoals error: $e");
      rethrow;
    }
  }

  // get all admin
  static Future<List<dynamic>> getGoalsname() async {
    final token = await AuthService.getToken();
    final response = await http.get(
      Uri.parse("$baseUrl/Director/GetGoals"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      return parseGoalList(jsonDecode(response.body));
    } else {
      throw Exception("Failed to load goals");
    }
  }

  static Future<List<UserModel>> getAdmins() async {
    final response = await http.get(
      Uri.parse("$baseUrl/Director/getAllManager"),
      headers: {"Content-Type": "application/json"},
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to load admins");
    }

    final Map<String, dynamic> json = jsonDecode(response.body);

    // Fix key here
    final List list = json['admins'] ?? [];

    return list.map((e) => UserModel.fromJson(e)).toList();
  }

  // get admin details
  static Future<UsersDetails> getAdminDetails(int adminId) async {
    final token = await AuthService.getToken();
    final response = await http
        .get(
          Uri.parse("$baseUrl/Director/usersdetails/$adminId"),
          headers: {
            "Content-Type": "application/json",
            if (token != null && token.isNotEmpty)
              "Authorization": "Bearer $token",
          },
        )
        .timeout(const Duration(seconds: 15));

    if (response.statusCode == 200) {
      return UsersDetails.fromJson(jsonDecode(response.body));
    } else {
      throw Exception("Failed to load admin details");
    }
  }

  // update users status

  static Future<void> updateusersstatus(int userId, String status) async {
    final token = await AuthService.getToken();

    final response = await http.put(
      Uri.parse("$baseUrl/Director/update-usersstatus/$userId/"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({"Status": status}),
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to update status");
    }
  }

  // get all employees

  static Future<List<UserModel>> getEmployees() async {
    final token = await AuthService.getToken();
    final response = await http.get(
      Uri.parse("$baseUrl/Director/getallstaff"),
      headers: {
        "Accept": "application/json",
        if (token != null && token.isNotEmpty) "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode != 200) {
      throw Exception("Failed to load employees");
    }

    final Map<String, dynamic> json = jsonDecode(response.body);
    final List list = json['employees'] ?? [];

    return list.map((e) => UserModel.fromJson(e)).toList();
  }

  // create task to users

  static Future<String?> createGoal({
    required String goalType,
    required String title,
    required String priority,
    required DateTime startDate,
    required DateTime dueDate,
    int? targetQuantity,
    String performanceType = 'Default',
    double? targetPercent,
    String? percentDirection,
    List<int>? assignedUserIds,
    List<int>? yearlyAssignedUserIds,
    List<Map<String, dynamic>>? monthlyGoals,
    int? parentGoalId,
    bool sendParentGoalId = false,
  }) async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception("User not logged in");
    final isYearly = goalType.toLowerCase() == "yearly";
    final response = await http.post(
      Uri.parse("$baseUrl/Director/CreateGoal"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({
        "goalType": goalType,
        "title": title,
        "priority": priority,
        "startDate": startDate.toIso8601String(),
        "dueDate": dueDate.toIso8601String(),
        if (targetQuantity != null) "targetQuantity": targetQuantity,
        "performanceType": performanceType,
        if (targetPercent != null) "targetPercent": targetPercent,
        if (percentDirection != null) "percentDirection": percentDirection,
        if (sendParentGoalId && parentGoalId != null) "parentGoalId": parentGoalId,
        if (assignedUserIds != null) "assignedUserIds": assignedUserIds,
        if (isYearly && yearlyAssignedUserIds != null)
          "yearlyAssignedUserIds": yearlyAssignedUserIds,
        if (isYearly && monthlyGoals != null && monthlyGoals.isNotEmpty)
          "monthlyGoals": monthlyGoals,
      }),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return null;
    }
    debugPrint("CreateGoal failed ${response.statusCode}: ${response.body}");
    final body = response.body.trim();
    if (body.isEmpty) return "Failed to create Goal";
    try {
      final decoded = jsonDecode(body);
      if (decoded is String && decoded.trim().isNotEmpty) return decoded;
      if (decoded is Map) {
        final message = decoded['message'] ??
            decoded['title'] ??
            decoded['error'] ??
            decoded['detail'];
        if (message != null && message.toString().trim().isNotEmpty) {
          return message.toString();
        }
      }
    } catch (_) {}
    return body;
  }

  static Future<String?> updateGoalQuantity({
    required int goalId,
    required int completedQuantity,
  }) async {
    final token = await AuthService.getToken();
    if (token == null) return "User not logged in";

    final response = await http.put(
      Uri.parse("$baseUrl/Director/UpdateGoalQuantity/$goalId"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({"completedQuantity": completedQuantity}),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return null;
    }

    final body = response.body.trim();
    if (body.isEmpty) return "Failed to update quantity";
    try {
      final decoded = jsonDecode(body);
      if (decoded is String && decoded.trim().isNotEmpty) return decoded;
      if (decoded is Map) {
        final message = decoded['message'] ??
            decoded['title'] ??
            decoded['error'] ??
            decoded['detail'];
        if (message != null && message.toString().trim().isNotEmpty) {
          return message.toString();
        }
      }
    } catch (_) {}
    return body;
  }

  static Future<bool> createTask({
    required String task,
    required String description,
    String? goalCode,
    required String priority,
    required DateTime assignedAt,
    required DateTime dueDate,
    required String performanceType,
    int? quantity,
    String? startTime,
    String? endTime,
    required List<int> assignedToIds,
    List<Map<String, dynamic>> quantitySplits = const [],
    bool allowSubtasks = false,
    double? targetPercent,
    String? percentDirection,
  }) async {
    try {
      final token = await AuthService.getToken();

      if (token == null) {
        throw Exception("User not logged in");
      }

      // Convert "09:30" -> "09:30:00"
      String? formatTime(String? time) {
        if (time == null || time.isEmpty) return null;

        final parts = time.split(':');

        if (parts.length == 2) {
          return "$time:00";
        }

        return time;
      }

      final formattedStartTime = formatTime(startTime);
      final formattedEndTime = formatTime(endTime);

      final body = {
        "task": task,
        "description": description,

        if (goalCode != null) "goalCode": goalCode,

        "priority": priority,

        "start_date": assignedAt.toIso8601String(),
        "due_Date": dueDate.toIso8601String(),

        "performanceType": performanceType,

        if (quantity != null) "quantity": quantity,

        if (quantitySplits.isNotEmpty) "quantitySplits": quantitySplits,

        if (formattedStartTime != null) "startTime": formattedStartTime,

        if (formattedEndTime != null) "endTime": formattedEndTime,

        "assignedToIds": assignedToIds,

        "allowSubtasks": allowSubtasks,

        if (targetPercent != null) "targetPercent": targetPercent,
        if (percentDirection != null) "percentDirection": percentDirection,
      };

      print("CREATE TASK BODY:");
      print(jsonEncode(body));

      final response = await http.post(
        Uri.parse("$baseUrl/Director/Task-assign"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(body),
      );

      print("STATUS: ${response.statusCode}");
      print("RESPONSE: ${response.body}");

      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      }

      print("Create task failed: ${response.body}");
      return false;
    } catch (e) {
      print("Error creating task: $e");
      return false;
    }
  }
  // get all users task

  static Future<Map<String, dynamic>> getAllTasks() async {
    final response = await http.get(
      Uri.parse("$baseUrl/Director/tasks"),
      headers: {"Content-Type": "application/json"},
    );

    if (response.statusCode == 200) {
      return json.decode(response.body);
    } else {
      throw Exception("Failed to load tasks");
    }
  }

  static Future<Map<String, dynamic>> getTaskByCode(String taskCode) async {
    final token = await AuthService.getToken();
    if (token == null) throw Exception("User not logged in");

    final response = await http.get(
      Uri.parse("$baseUrl/Director/taskbyid/$taskCode"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
      throw Exception("Failed to load task details");
    }

    var message = "Failed to load task details";
    final body = response.body.trim();
    if (body.isNotEmpty) {
      try {
        final decoded = jsonDecode(body);
        if (decoded is String && decoded.trim().isNotEmpty) {
          message = decoded;
        } else if (decoded is Map) {
          final detail = decoded["message"] ?? decoded["title"] ?? decoded["detail"];
          if (detail != null && detail.toString().trim().isNotEmpty) {
            message = detail.toString();
          }
        }
      } catch (_) {
        message = body;
      }
    }
    throw Exception(message);
  }

  static Future<bool> updateTask(EditTaskRequest request) async {
    try {
      final token = await AuthService.getToken();

      final response = await http.put(
        Uri.parse("$baseUrl/Director/Task-edit"),
        headers: {
          "Content-Type": "application/json",
          "Authorization": "Bearer $token",
        },
        body: jsonEncode(request.toJson()),
      );

      if (response.statusCode == 200) {
        return true;
      } else {
        debugPrint("Update task failed: ${response.body}");
        return false;
      }
    } catch (e) {
      debugPrint("Update task error: $e");
      return false;
    }
  }

  static Future<List<dynamic>> getTaskMemberRemovals() async {
    try {
      final token = await AuthService.getToken();

      final response = await http.get(
        Uri.parse("$baseUrl/Director/task-member-removals"),
        headers: {"Authorization": "Bearer $token"},
      );

      if (response.statusCode == 200) {
        return jsonDecode(response.body);
      }

      return [];
    } catch (e) {
      debugPrint("Error: $e");
      return [];
    }
  }

  static Future<bool> processRemovalRequest({
    required String taskCode,
    required int userId,
    required bool applyPenalty,
  }) async {
    try {
      final response = await http.post(
        Uri.parse(
          "$baseUrl/Director/penalty-points"
          "?taskCode=$taskCode"
          "&userId=$userId"
          "&applyPenalty=$applyPenalty",
        ),
        headers: {"Content-Type": "application/json"},
      );

      if (response.statusCode == 200) {
        return true;
      }

      debugPrint(
        "Process removal failed: ${response.statusCode} ${response.body}",
      );
      return false;
    } catch (e) {
      debugPrint("Process removal error: $e");
      return false;
    }
  }

  static Future<bool> deleteTask(String taskCode) async {
    try {
      final response = await http.delete(
        Uri.parse("$baseUrl/Director/Task-delete/$taskCode"),
        headers: {
          "Authorization": "Bearer ${await AuthService.getToken()}",
          "Content-Type": "application/json",
        },
      );

      return response.statusCode == 200;
    } catch (e) {
      debugPrint("Delete task error: $e");
      return false;
    }
  }

  static Future<Map<String, dynamic>> updateUser({
    required int userId,
    required String name,
    required String email,
    required String department,
    required String role,
  }) async {
    final token = await AuthService.getToken();
    final response = await http.put(
      Uri.parse('$baseUrl/Director/user-edit/$userId'),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({
        "name": name,
        "email": email,
        "department": department,
        "role": role,
      }),
    );

    if (response.statusCode == 200) {
      return jsonDecode(response.body);
    } else {
      throw Exception("Failed to update user");
    }
  }

  static Future<bool> deleteUser(int userId) async {
    final token = await AuthService.getToken();

    final response = await http.delete(
      Uri.parse('$baseUrl/Director/user-delete/$userId'),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      return true;
    } else {
      return false;
    }
  }

  static Future<List<AuditLogModel>> getAuditLogs() async {
    final token = await AuthService.getToken();

    final response = await http.get(
      Uri.parse("$baseUrl/Director/auditlog"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      final List data = jsonDecode(response.body);
      return data.map((e) => AuditLogModel.fromJson(e)).toList();
    } else {
      throw Exception("Failed to load audit logs");
    }
  }

  static Future<List<AuditLogModel>> getMyDepartmentAuditLogs() async {
    final token = await AuthService.getToken();
    final paths = [
      '/Director/my-department-auditlogs',
    ];

    for (final path in paths) {
      final response = await http.get(
        Uri.parse('$baseUrl$path'),
        headers: {
          'Content-Type': 'application/json',
          if (token != null && token.isNotEmpty) 'Authorization': 'Bearer $token',
        },
      );

      if (response.statusCode == 200) {
        final decoded = jsonDecode(response.body);
        List list = [];
        if (decoded is List) { 
          list = decoded;
        } else if (decoded is Map) {
          list = decoded['auditLogs'] ??
              decoded['AuditLogs'] ??
              decoded['data'] ??
              decoded['Data'] ??
              [];
        }
        return list
            .whereType<Map>()
            .map((e) => AuditLogModel.fromJson(Map<String, dynamic>.from(e)))
            .toList();
      }
      if (response.statusCode == 401) {
        throw Exception('Unauthorized. Please login again.');
      }
    }

    throw Exception('Failed to load department audit logs');
  }

  static List<String> _consultantDepartmentNames(dynamic decoded) {
    final raw = decoded is Map
        ? (decoded['departments'] ?? decoded['Departments'] ?? [])
        : decoded;
    if (raw is! List) return [];
    return [
      for (final item in raw)
        if (item is Map)
          (item['name'] ?? item['Name'] ?? item['departmentName'] ?? '')
              .toString()
              .trim()
        else
          item.toString().trim(),
    ].where((name) => name.isNotEmpty).toList();
  }

  static Future<List<String>> getMyConsultantDepartments() async {
    final token = await AuthService.getToken();
    final response = await http.get(
      Uri.parse('$baseUrl/Director/my-consultant-departments'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to load consultant departments');
    }
    return _consultantDepartmentNames(jsonDecode(response.body));
  }

  static Future<List<String>> getConsultantDepartments(int userId) async {
    final token = await AuthService.getToken();
    final response = await http.get(
      Uri.parse('$baseUrl/Director/consultant-departments/$userId'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
    );
    if (response.statusCode != 200) {
      throw Exception('Failed to load consultant departments');
    }
    return _consultantDepartmentNames(jsonDecode(response.body));
  }

  static Future<void> saveConsultantDepartments({
    required int userId,
    required List<String> departmentNames,
  }) async {
    final token = await AuthService.getToken();
    final response = await http.post(
      Uri.parse('$baseUrl/Director/consultant-departments'),
      headers: {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      },
      body: jsonEncode({
        'userId': userId,
        'departmentNames': departmentNames,
      }),
    );
    if (response.statusCode != 200) {
      var message = 'Failed to save consultant departments';
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map && decoded['message'] != null) {
          message = decoded['message'].toString();
        } else if (decoded is String && decoded.trim().isNotEmpty) {
          message = decoded;
        }
      } catch (_) {}
      throw Exception(message);
    }
  }

  Future<List<Department>> getDepartments() async {
    final token = await AuthService.getToken();
    final response = await http.get(
      Uri.parse("$baseUrl/Director/getdepartments"),
      headers: {
        "Content-Type": "application/json",
        if (token != null && token.isNotEmpty) "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      final decoded = json.decode(response.body);
      final raw = decoded is List
          ? decoded
          : decoded is Map
              ? (decoded['data'] ??
                  decoded['Data'] ??
                  decoded['departments'] ??
                  decoded['Departments'] ??
                  [])
              : [];
      final jsonData = raw is List ? raw : [];
      return jsonData
          .whereType<Map>()
          .map((e) => Department.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } else {
      throw Exception('Failed to load departments');
    }
  }

  Future<Department> addDepartment(Department department) async {
    final response = await http.post(
      Uri.parse("$baseUrl/Director/adddepartment"),
      headers: {
        'Content-Type': 'application/json',
        // add Authorization if your API requires it
      },
      body: json.encode(department.toJson()),
    );

    print("POST JSON: ${json.encode(department.toJson())}");
    print("Response status: ${response.statusCode}, body: ${response.body}");

    if (response.statusCode == 201) {
      return Department.fromJson(json.decode(response.body));
    } else if (response.statusCode == 400) {
      // Show validation errors
      final error = jsonDecode(response.body);
      throw Exception("Validation error: $error");
    } else {
      throw Exception('Failed to add department');
    }
  }

  static Future<String?> updateGoal({
    required String goalCode,
    required String title,
    String? priority,
    required DateTime dueDate,
    int? targetQuantity,
    double? targetPercent,
    String? percentDirection,
    List<int>? assignedUserIds,
  }) async {
    final token = await AuthService.getToken();
    if (token == null) return "User not logged in";

    final response = await http.put(
      Uri.parse("$baseUrl/Director/UpdateGoal/${Uri.encodeComponent(goalCode)}"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
      body: jsonEncode({
        "title": title,
        "priority": priority,
        "dueDate": dueDate.toIso8601String(),
        if (targetQuantity != null) "targetQuantity": targetQuantity,
        if (targetPercent != null) "targetPercent": targetPercent,
        if (percentDirection != null) "percentDirection": percentDirection,
        if (assignedUserIds != null) "assignedUserIds": assignedUserIds,
      }),
    );

    if (response.statusCode == 200) return null;

    final body = response.body.trim();
    if (body.isEmpty) return "Failed to update goal";
    try {
      final decoded = jsonDecode(body);
      if (decoded is String && decoded.trim().isNotEmpty) return decoded;
      if (decoded is Map) {
        final message = decoded['message'] ??
            decoded['title'] ??
            decoded['error'] ??
            decoded['detail'];
        if (message != null && message.toString().trim().isNotEmpty) {
          return message.toString();
        }
      }
    } catch (_) {}
    return body;
  }

  // ✅ DELETE
  static Future<bool> deleteGoal(String id) async {
    final token = await AuthService.getToken();

    final response = await http.delete(
      Uri.parse("$baseUrl/Director/DeleteGoal/$id"),
      headers: {
        "Content-Type": "application/json",
        "Authorization": "Bearer $token",
      },
    );

    return response.statusCode >= 200 && response.statusCode < 300;
  }

  static Future<void> ensureRolesLoaded() async {
    if (RoleCatalog.roles.isNotEmpty) return;
    try {
      await getRoles();
    } catch (_) {}
  }

  static Future<List<Role>> getRoles() async {
    final token = await AuthService.getToken();
    final url = Uri.parse('$baseUrl/Director/getall-roles');

    final response = await http.get(
      url,
      headers: {
        'Content-Type': 'application/json',
        if (token != null) "Authorization": "Bearer $token",
      },
    );

    if (response.statusCode == 200) {
      final decoded = jsonDecode(response.body);
      final List<dynamic> data = decoded is List
          ? decoded
          : (decoded['roles'] ?? decoded['data'] ?? []);

      final roles = data.map((json) => Role.fromJson(json)).toList();
      RoleCatalog.replace(roles);
      return roles;
    }

    throw Exception(
      'Failed to load roles. Status code: ${response.statusCode}',
    );
  }

  static Future<Role> addRole({
    required String name,
    required int position,
    required bool status,
  }) async {
    final url = Uri.parse('$baseUrl/Director/addnewrole');

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'roleName': name,
        'position': position,
        'status': status,
      }),
    );

    if (response.statusCode == 200 || response.statusCode == 201) {
      return Role.fromJson(jsonDecode(response.body));
    }

    if (response.statusCode == 409) {
      throw Exception('Role already exists');
    }

    if (response.statusCode == 400) {
      final data = jsonDecode(response.body);

      throw Exception(data['message'] ?? 'Invalid role data');
    }

    throw Exception('Failed to add role. Status code: ${response.statusCode}');
  }

  static Future<Role> updateRole({
    required int id,
    required String name,
    required int position,
    required bool status,
  }) async {
    final url = Uri.parse('$baseUrl/Director/editrole/$id');

    final response = await http.put(
      url,
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode({
        'roleName': name,
        'position': position,
        'status': status,
      }),
    );

    if (response.statusCode == 200) {
      return Role.fromJson(jsonDecode(response.body));
    }

    if (response.statusCode == 404) {
      throw Exception('Role not found');
    }

    if (response.statusCode == 409) {
      throw Exception('Another role with this name already exists');
    }

    if (response.statusCode == 400) {
      final data = jsonDecode(response.body);

      throw Exception(data['message'] ?? 'Invalid role data');
    }

    throw Exception(
      'Failed to update role. Status code: ${response.statusCode}',
    );
  }

  static Future<void> deleteRole(int id) async {
    final url = Uri.parse('$baseUrl/Director/deleterole/$id');

    final response = await http.delete(
      url,
      headers: {'Content-Type': 'application/json'},
    );

    if (response.statusCode == 200) {
      return;
    }

    if (response.statusCode == 404) {
      throw Exception('Role not found');
    }

    throw Exception(
      'Failed to delete role. Status code: ${response.statusCode}',
    );
  }

  static List<Map<String, dynamic>> _asMapList(dynamic decoded) {
    List<dynamic> data = [];
    if (decoded is List) {
      data = decoded;
    } else if (decoded is Map) {
      final list =
          decoded['data'] ??
          decoded['leaves'] ??
          decoded['permissions'] ??
          decoded['result'] ??
          decoded['items'];
      if (list is List) data = list;
    }
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  static Map<String, dynamic> _normalizeLeaveItem(Map<String, dynamic> item) {
    item["id"] ??= item["Id"];
    item["senderId"] ??= item["SenderId"];
    item["receiverId"] ??= item["ReceiverId"];
    item["name"] ??=
        item["senderName"] ?? item["SenderName"] ?? item["Name"];
    item["department"] ??=
        item["senderDepartment"] ??
        item["SenderDepartment"] ??
        item["dept"] ??
        item["departmentName"];
    item["leaveType"] ??= item["LeaveType"];
    item["leaveTyp"] ??= item["LeaveTyp"];
    item["status"] ??= item["Status"];
    item["fromDate"] ??= item["FromDate"];
    item["toDate"] ??= item["ToDate"];
    item["reason"] ??= item["Reason"];
    item["submittedDate"] ??= item["SubmittedDate"];
    item["approvedDate"] ??= item["ApprovedDate"];
    item["rejectionReason"] ??= item["RejectionReason"];
    return item;
  }

  static Map<String, dynamic> _normalizePermissionItem(
    Map<String, dynamic> item,
  ) {
    item["id"] ??= item["Id"];
    item["senderId"] ??= item["SenderId"];
    item["receiverId"] ??= item["ReceiverId"];
    item["name"] ??= item["Name"];
    item["designation"] ??= item["Designation"];
    item["reason"] ??= item["Reason"];
    item["date"] ??= item["Date"] ?? item["fromDate"] ?? item["FromDate"];
    item["fromTime"] ??= item["FromTime"];
    item["toTime"] ??= item["ToTime"];
    item["totalHours"] ??= item["TotalHours"] ?? item["totalhours"];
    item["status"] ??= item["Status"];
    item["submittedDate"] ??= item["SubmittedDate"];
    item["department"] ??=
        item["senderDepartment"] ??
        item["SenderDepartment"] ??
        item["dept"] ??
        item["departmentName"];
    return item;
  }

  static Future<List<Map<String, dynamic>>> _getFirstList(
    List<String> paths, {
    Map<String, dynamic> Function(Map<String, dynamic>)? normalize,
  }) async {
    final token = await AuthService.getToken();

    if (token == null || token.isEmpty) {
      throw Exception('Authentication token not found.');
    }

    final mapper = normalize ?? _normalizeLeaveItem;

    for (final path in paths) {
      final response = await http.get(
        Uri.parse('$baseUrl$path'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );
      if (response.statusCode == 200) {
        return _asMapList(jsonDecode(response.body)).map(mapper).toList();
      }
      if (response.statusCode == 401) {
        throw Exception('Unauthorized. Please login again.');
      }
    }

    return [];
  }

  static Map<int, String> departmentByUserId(List<UserModel> users) {
    return {
      for (final user in users)
        if (user.department.trim().isNotEmpty) user.userId: user.department.trim(),
    };
  }

  static void attachSenderDepartments(
    List<Map<String, dynamic>> items,
    Map<int, String> departmentByUserId,
  ) {
    if (departmentByUserId.isEmpty) return;
    for (final item in items) {
      final current =
          (item["department"] ??
                  item["senderDepartment"] ??
                  item["SenderDepartment"] ??
                  item["dept"] ??
                  "")
              .toString()
              .trim();
      if (current.isNotEmpty) continue;

      final senderId = int.tryParse(
        (item["senderId"] ??
                item["SenderId"] ??
                item["userId"] ??
                item["uid"] ??
                "")
            .toString(),
      );
      if (senderId == null) continue;

      final department = departmentByUserId[senderId];
      if (department != null && department.isNotEmpty) {
        item["department"] = department;
      }
    }
  }

  static Future<List<Map<String, dynamic>>> getLeaveList() {
    return _getFirstList(['/Manager/leave-list']);
  }

  static Future<List<Map<String, dynamic>>> getMyReceivedPermissions() {
    return _getFirstList(
      ['/Manager/my-received-permissions'],
      normalize: _normalizePermissionItem,
    );
  }

  static Future<List<Map<String, dynamic>>> getPermissionList() {
    return getMyReceivedPermissions();
  }
}
