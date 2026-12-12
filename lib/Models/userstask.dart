import 'package:staff_work_track/utils/goal_quantity.dart';

class TaskModel {
  final String taskCode;
  final int totalTasks;
  final int pendingCount;
  final int inProgressCount;
  final int completedCount;
  final String task;
  final String description;
  final String priority;
  final String status;
  final String createdAt;
  final String? dueDate;
  final String? completed_date;
  final int totalMembers;
  final String? assignedBy;
  final String? assignerRole;
  final String? assignerDepartment;
  final List assignedTo;
  final bool wasEdited;
  final String performanceType;
  final int? quantity;
  final int? completedQuantity;
  final int? pendingQuantity;
  final String? goalCode;
  final String? startTime;
  final String? endTime;
  final bool allowSubtasks;
  final String? parentTaskCode;
  final int subtasksTotal;
  final int subtasksCompleted;
  final bool canCompleteMain;
  final List<Map<String, dynamic>> subtasks;
  final double? targetPercent;
  final String? percentDirection;
  final double? achievedPercent;
  final String? percentResult;
  TaskModel({
    required this.taskCode,
    required this.task,
    required this.description,
    required this.priority,
    required this.status,
    required this.createdAt,
    this.dueDate,
    required this.totalMembers,
    required this.assignedTo,
    required this.assignedBy,
    this.assignerRole,
    this.assignerDepartment,
    required this.totalTasks,
    required this.pendingCount,
    required this.inProgressCount,
    required this.completedCount,
    required this.wasEdited,
    this.completed_date,
    required this.performanceType,
    this.quantity,
    this.completedQuantity,
    this.pendingQuantity,
    this.goalCode,
    this.startTime,
    this.endTime,
    this.allowSubtasks = false,
    this.parentTaskCode,
    this.subtasksTotal = 0,
    this.subtasksCompleted = 0,
    this.canCompleteMain = true,
    this.subtasks = const [],
    this.targetPercent,
    this.percentDirection,
    this.achievedPercent,
    this.percentResult,
  });

  factory TaskModel.fromJson(Map<String, dynamic> json) {
    return TaskModel(
      taskCode: json['taskCode']?.toString() ?? '',
      task: json['task']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      priority: json['priority']?.toString() ?? '',
      status: json['status']?.toString() ?? '',
      createdAt: json['createdAt']?.toString() ?? '',
      dueDate: json['dueDate']?.toString(),
      totalMembers: json['totalMembers'] ?? 0,
      assignedTo: json['assignedTo'] ?? [],
      assignerRole: (json['assignerRole'] ??
              json['AssignerRole'] ??
              json['createdByRole'] ??
              json['creatorRole'])
          ?.toString(),
      assignerDepartment: json['assignerDepartment'],
      assignedBy: _assignedByLabel(
        json['assignedBy'] ??
            json['AssignedBy'] ??
            json['createdBy'] ??
            json['CreatedBy'] ??
            json['createdByName'] ??
            json['assignBy'],
      ),
      totalTasks: json["totalTasks"] ?? 0,
      pendingCount: json["pendingCount"] ?? 0,
      inProgressCount: json["inProgressCount"] ?? 0,
      completedCount: json["completedCount"] ?? 0,
      wasEdited: json["wasEdited"] ?? false,
      completed_date: (json['completedDate'] ?? json['completed_date'])?.toString(),
      performanceType: json['performanceType'] ?? json['PerformanceType'] ?? 'Default',
      quantity: readGoalInt(json, const [
        "quantity",
        "Quantity",
        "qty",
        "Qty",
        "taskQuantity",
        "TaskQuantity",
      ]),
      completedQuantity: readGoalInt(json, const [
        "completedQuantity",
        "CompletedQuantity",
        "achievedQuantity",
        "AchievedQuantity",
      ]),
      pendingQuantity: readGoalInt(json, const [
        "pendingQuantity",
        "PendingQuantity",
      ]),
      goalCode: json['goalCode'],
      startTime: json['startTime'],
      endTime: json['endTime'],
      allowSubtasks: json['allowSubtasks'] == true ||
          json['AllowSubtasks'] == true,
      parentTaskCode: (json['parentTaskCode'] ?? json['ParentTaskCode'])
          ?.toString(),
      subtasksTotal: int.tryParse('${json['subtasksTotal'] ?? 0}') ?? 0,
      subtasksCompleted:
          int.tryParse('${json['subtasksCompleted'] ?? 0}') ?? 0,
      canCompleteMain: json['canCompleteMain'] != false,
      subtasks: _parseSubtasks(json['subtasks']),
      targetPercent: _readDouble(json['targetPercent'] ?? json['TargetPercent']),
      percentDirection:
          (json['percentDirection'] ?? json['PercentDirection'])?.toString(),
      achievedPercent:
          _readDouble(json['achievedPercent'] ?? json['AchievedPercent']),
      percentResult:
          (json['percentResult'] ?? json['PercentResult'])?.toString(),
    );
  }
}

double? _readDouble(dynamic v) {
  if (v == null) return null;
  if (v is num) return v.toDouble();
  return double.tryParse(v.toString());
}

List<Map<String, dynamic>> _parseSubtasks(dynamic raw) {
  if (raw is! List) return const [];
  return raw
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList();
}

String? _assignedByLabel(dynamic raw) {
  if (raw == null) return null;
  if (raw is String) return raw;
  if (raw is Map) {
    final id = raw["userId"] ?? raw["UserId"];
    final name = raw["name"] ?? raw["Name"];
    if (id != null && name != null) return "$id-$name";
    return name?.toString() ?? id?.toString();
  }
  return raw.toString();
}

class EditTaskRequest {
  final String taskCode;
  final String task;
  final String description;
  final String priority;
  final DateTime dueDate;
  final List<int> assignedToIds;
  final List<RemovedUser> removedUsers;
  final int? quantity;
  final String performanceType;
  final String? startTime;
  final String? endTime;
  final double? targetPercent;
  final String? percentDirection;

  EditTaskRequest({
    required this.taskCode,
    required this.task,
    required this.description,
    required this.priority,
    required this.dueDate,
    required this.assignedToIds,
    required this.removedUsers,
    required this.performanceType,
    this.quantity,
    this.startTime,
    this.endTime,
    this.targetPercent,
    this.percentDirection,
  });

  Map<String, dynamic> toJson() {
    return {
      "taskCode": taskCode,
      "task": task,
      "description": description,
      "priority": priority,
      "due_Date": dueDate.toIso8601String(),
      "assignedToIds": assignedToIds,
      "removedMembers": removedUsers.map((e) => e.toJson()).toList(),
      "performanceType": performanceType,
      "quantity": quantity,
      "startTime": startTime,
      "endTime": endTime,
      "targetPercent": targetPercent,
      "percentDirection": percentDirection,
    };
  }
}

class RemovedUser {
  final int userId;
  final String reason;

  RemovedUser({required this.userId, required this.reason});

  Map<String, dynamic> toJson() {
    return {"userId": userId, "reason": reason};
  }
}
