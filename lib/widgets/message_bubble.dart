import 'package:flutter/material.dart';

import '../models/job.dart';
import '../models/job_timeline.dart';

/// WhatsApp-style chat bubble for one timeline entry (prompt or status update).
/// User messages: right, with tail; system: left, with tail. Timestamp and subtle status.
/// Shows Cancel on user bubbles when job hasn't finished (pending/running) if onCancelJob is provided.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.entry,
    this.onCancelJob,
    this.isCancelling = false,
  });

  final JobTimelineEntry entry;
  final void Function(String jobId)? onCancelJob;
  final bool isCancelling;

  static String _formatTime(DateTime t) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final messageDay = DateTime(t.year, t.month, t.day);
    final hour = t.hour > 12 ? t.hour - 12 : (t.hour == 0 ? 12 : t.hour);
    final period = t.hour >= 12 ? 'PM' : 'AM';
    final minute = t.minute.toString().padLeft(2, '0');
    if (messageDay == today) {
      return '$hour:$minute $period';
    }
    final yesterday = today.subtract(const Duration(days: 1));
    if (messageDay == yesterday) return 'Yesterday $hour:$minute $period';
    return '${t.month}/${t.day} $hour:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final isUser = entry.role == JobTimelineRole.user;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    // WhatsApp: user = right, green sent bubble; other = left, grey
    final bubbleColor = isUser
        ? (colorScheme.brightness == Brightness.dark
            ? colorScheme.primaryContainer
            : const Color(0xFFDCF8C6)) // light green sent bubble
        : colorScheme.surfaceContainerHighest;
    final contentColor = isUser && colorScheme.brightness == Brightness.light
        ? const Color(0xFF1A1A1A)
        : colorScheme.onSurface;

    // Tail: smaller radius on the bottom corner that "points" toward the sender
    final borderRadius = isUser
        ? const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(18),
            bottomRight: Radius.circular(4),
          )
        : const BorderRadius.only(
            topLeft: Radius.circular(18),
            topRight: Radius.circular(18),
            bottomLeft: Radius.circular(4),
            bottomRight: Radius.circular(18),
          );

    final statusLabel = _statusLabel(entry);

    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        constraints: BoxConstraints(
          maxWidth: MediaQuery.of(context).size.width * 0.82,
        ),
        decoration: BoxDecoration(
          color: bubbleColor,
          borderRadius: borderRadius,
          boxShadow: [
            BoxShadow(
              color: colorScheme.shadow.withValues(alpha: 0.06),
              blurRadius: 2,
              offset: const Offset(0, 1),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (entry.jobId.isNotEmpty ||
                entry.client.isNotEmpty ||
                entry.machineId.isNotEmpty) ...[
              Text(
                [
                  if (entry.jobId.isNotEmpty) entry.jobId,
                  if (entry.client.isNotEmpty) entry.client,
                  if (entry.machineId.isNotEmpty) entry.machineId,
                ].join(' · '),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: contentColor.withValues(alpha: 0.65),
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 6),
            ],
            Text(
              entry.content,
              style: theme.textTheme.bodyLarge?.copyWith(
                height: 1.35,
                color: contentColor,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Text(
                  _formatTime(entry.timestamp),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: contentColor.withValues(alpha: 0.6),
                    fontSize: 11,
                  ),
                ),
                if (statusLabel != null) ...[
                  const SizedBox(width: 6),
                  Icon(
                    _statusIcon(entry),
                    size: 14,
                    color: contentColor.withValues(alpha: 0.6),
                  ),
                  const SizedBox(width: 2),
                  Text(
                    statusLabel,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: contentColor.withValues(alpha: 0.6),
                      fontSize: 11,
                    ),
                  ),
                ],
                if (isUser &&
                    entry.jobId.isNotEmpty &&
                    (entry.status == JobStatus.pending ||
                        entry.status == JobStatus.running) &&
                    onCancelJob != null) ...[
                  const SizedBox(width: 10),
                  if (isCancelling)
                    SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: contentColor.withValues(alpha: 0.7),
                      ),
                    )
                  else
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: Size.zero,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: () => onCancelJob!(entry.jobId),
                      child: Text(
                        'Cancel',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: contentColor.withValues(alpha: 0.9),
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  String? _statusLabel(JobTimelineEntry entry) {
    switch (entry.status) {
      case JobStatus.pending:
        return 'Sent';
      case JobStatus.running:
        return 'Running';
      case JobStatus.done:
        return 'Done';
      case JobStatus.error:
        final msg = entry.statusMessage?.toLowerCase() ?? '';
        return msg.contains('cancel') ? 'Cancelled' : 'Failed';
    }
  }

  /// Single check = sent (pending). Double check = received by API (running/done/error).
  IconData _statusIcon(JobTimelineEntry entry) {
    switch (entry.status) {
      case JobStatus.pending:
        return Icons.done; // single check: sent
      case JobStatus.running:
      case JobStatus.done:
        return Icons.done_all; // double check: received by API
      case JobStatus.error:
        final msg = entry.statusMessage?.toLowerCase() ?? '';
        return msg.contains('cancel') ? Icons.cancel_outlined : Icons.done_all;
    }
  }
}
