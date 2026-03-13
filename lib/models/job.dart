/// Job model representing a Monarch Core job.
/// All fields that the API may return as null are nullable.
/// createdAt and updatedAt are numeric timestamps (ms), not strings.
class Job {
  const Job({
    this.id,
    this.prompt,
    required this.status,
    this.machineId,
    this.client,
    this.message,
    this.missionId,
    this.createdAt,
    this.updatedAt,
  });

  final String? id;
  final String? prompt;
  final JobStatus status;
  final String? machineId;
  /// Target app client (e.g. cursor, codex). Required by API when creating a job.
  final String? client;
  final String? message;
  /// Set when job is a task belonging to a mission (Igris). Direct jobs have no missionId.
  final String? missionId;
  /// Unix timestamp in milliseconds. API returns a number.
  final int? createdAt;
  /// Unix timestamp in milliseconds. API returns a number.
  final int? updatedAt;

  factory Job.fromJson(Map<String, dynamic> json) {
    final idRaw = json['id'] ?? json['jobId'] ?? json['job_id'];
    final id = idRaw is String ? idRaw : idRaw?.toString();
    return Job(
      id: id,
      prompt: json['prompt'] as String?,
      status: _parseStatus(json['status']),
      machineId: json['machineId'] as String?,
      client: json['client'] as String?,
      message: json['message'] as String?,
      missionId: json['missionId'] as String?,
      createdAt: _parseTimestamp(json['createdAt']),
      updatedAt: _parseTimestamp(json['updatedAt']),
    );
  }

  static int? _parseTimestamp(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.toInt();
    return null;
  }

  static JobStatus _parseStatus(dynamic value) {
    if (value == null) return JobStatus.pending;
    final s = value is String ? value : value.toString();
    return jobStatusFromString(s);
  }

  Job copyWith({
    String? id,
    String? prompt,
    JobStatus? status,
    String? machineId,
    String? client,
    String? message,
    String? missionId,
    int? createdAt,
    int? updatedAt,
  }) {
    return Job(
      id: id ?? this.id,
      prompt: prompt ?? this.prompt,
      status: status ?? this.status,
      machineId: machineId ?? this.machineId,
      client: client ?? this.client,
      message: message ?? this.message,
      missionId: missionId ?? this.missionId,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  /// True if this job is a direct job (no mission). Mission tasks have missionId set.
  bool get isDirectJob => missionId == null || missionId!.isEmpty;
}

enum JobStatus {
  pending,
  running,
  done,
  error,
}

JobStatus jobStatusFromString(String value) {
  final normalized = value.toUpperCase();
  switch (normalized) {
    case 'PENDING':
      return JobStatus.pending;
    case 'RUNNING':
      return JobStatus.running;
    case 'DONE':
      return JobStatus.done;
    case 'ERROR':
      return JobStatus.error;
    default:
      return JobStatus.pending;
  }
}

extension JobStatusX on JobStatus {
  String get label {
    switch (this) {
      case JobStatus.pending:
        return 'PENDING';
      case JobStatus.running:
        return 'RUNNING';
      case JobStatus.done:
        return 'DONE';
      case JobStatus.error:
        return 'ERROR';
    }
  }
}
