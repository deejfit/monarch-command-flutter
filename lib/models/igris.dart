/// Response from POST /igris/plan. Igris creates Mission + Tasks; Core translates Tasks → Jobs.
class IgrisPlanResult {
  const IgrisPlanResult({
    required this.missionId,
    required this.tasksCreated,
  });

  final String missionId;
  final int tasksCreated;

  factory IgrisPlanResult.fromJson(Map<String, dynamic> json) {
    final idRaw = json['mission_id'] ?? json['missionId'];
    final count = json['tasks_created'] ?? json['tasksCreated'] ?? 0;
    return IgrisPlanResult(
      missionId: idRaw is String ? idRaw : (idRaw?.toString() ?? ''),
      tasksCreated: count is int ? count : (count is num ? count.toInt() : 0),
    );
  }
}

/// Mission from GET /missions.
class Mission {
  const Mission({
    this.id,
    this.title,
    this.description,
    this.status,
    this.createdAt,
    this.taskCount,
  });

  final String? id;
  final String? title;
  final String? description;
  final String? status;
  final String? createdAt;
  final int? taskCount;

  factory Mission.fromJson(Map<String, dynamic> json) {
    final idRaw = json['id'] ?? json['mission_id'];
    final taskCountRaw = json['task_count'] ?? json['taskCount'];
    return Mission(
      id: idRaw is String ? idRaw : idRaw?.toString(),
      title: json['title'] as String?,
      description: json['description'] as String?,
      status: json['status'] as String?,
      createdAt: json['created_at'] as String?,
      taskCount: taskCountRaw is int
          ? taskCountRaw
          : (taskCountRaw is num ? taskCountRaw.toInt() : null),
    );
  }
}
