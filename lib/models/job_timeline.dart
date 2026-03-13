import 'job.dart';

/// A single immutable message in a job's timeline (chat-style).
/// Status updates are additive; never remove or overwrite.
enum JobTimelineRole {
  user,
  system,
}

class JobTimelineEntry {
  JobTimelineEntry({
    required this.role,
    required this.content,
    required this.status,
    required this.jobId,
    required this.timestamp,
    this.machineId = '',
    this.client = '',
    this.statusMessage,
  });

  final JobTimelineRole role;
  final String content;
  final JobStatus status;
  final String jobId;
  final DateTime timestamp;
  final String machineId;
  final String client;
  /// When status is error/done, the API message (e.g. "Cancelled by user") so UI can show "Cancelled" vs "Failed".
  final String? statusMessage;
}

/// A job plus its immutable timeline of messages.
/// Entries are appended when API status changes; prompt is never replaced.
class JobWithTimeline {
  const JobWithTimeline({
    required this.job,
    required this.entries,
    this.client,
  });

  final Job job;
  final List<JobTimelineEntry> entries;
  final String? client;

  /// Creates the initial timeline: one user message with the prompt and PENDING.
  static JobWithTimeline fromJob(Job job, {String? client}) {
    final prompt = job.prompt ?? '—';
    final jobId = job.id ?? '';
    final machineId = job.machineId ?? '';
    final clientStr = client ?? '';
    return JobWithTimeline(
      job: job,
      client: client,
      entries: [
        JobTimelineEntry(
          role: JobTimelineRole.user,
          content: prompt,
          status: JobStatus.pending,
          jobId: jobId,
          timestamp: DateTime.now(),
          machineId: machineId,
          client: clientStr,
        ),
      ],
    );
  }

  /// Appends status messages based on current API job; never mutates existing entries.
  /// Within a job, ordering is by timestamp.
  JobWithTimeline applyStatusFromApi(Job updatedJob) {
    final next = List<JobTimelineEntry>.from(entries);
    final hasDone = next.any((e) => e.status == JobStatus.done);
    final hasError = next.any((e) => e.status == JobStatus.error);
    final jobId = updatedJob.id ?? '';
    final machineId = updatedJob.machineId ?? '';
    final clientStr = client ?? '';

    // No "Running…" system message: queued jobs would all show it and it's confusing.
    // User bubble still gets status updated (double check when running/done/error).
    if (updatedJob.status == JobStatus.done && !hasDone) {
      next.add(JobTimelineEntry(
        role: JobTimelineRole.system,
        content: updatedJob.message?.isNotEmpty == true
            ? updatedJob.message!
            : 'Done',
        status: JobStatus.done,
        jobId: jobId,
        timestamp: DateTime.now(),
        machineId: machineId,
        client: clientStr,
      ));
    }
    if (updatedJob.status == JobStatus.error && !hasError) {
      next.add(JobTimelineEntry(
        role: JobTimelineRole.system,
        content: updatedJob.message?.isNotEmpty == true
            ? updatedJob.message!
            : 'Error',
        status: JobStatus.error,
        jobId: jobId,
        timestamp: DateTime.now(),
        machineId: machineId,
        client: clientStr,
      ));
    }

    next.sort((a, b) => a.timestamp.compareTo(b.timestamp));

    // Update the first (user) entry's status so the bubble shows double check when received by API.
    if (next.isNotEmpty &&
        next.first.role == JobTimelineRole.user &&
        next.first.status != updatedJob.status) {
      final first = next.first;
      next[0] = JobTimelineEntry(
        role: first.role,
        content: first.content,
        status: updatedJob.status,
        jobId: first.jobId,
        timestamp: first.timestamp,
        machineId: first.machineId,
        client: first.client,
        statusMessage: updatedJob.message,
      );
    }

    return JobWithTimeline(job: updatedJob, entries: next, client: client);
  }
}
