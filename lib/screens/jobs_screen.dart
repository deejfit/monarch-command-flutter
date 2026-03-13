import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/job.dart';
import '../services/api_client.dart';
import '../state/app_state.dart';

/// Screen listing all jobs. Running and Queued (PENDING) jobs can be cancelled.
class JobsScreen extends StatefulWidget {
  const JobsScreen({super.key});

  @override
  State<JobsScreen> createState() => _JobsScreenState();
}

class _JobsScreenState extends State<JobsScreen> {
  List<Job> _jobs = [];
  bool _loading = true;
  String? _error;
  String? _cancellingJobId;
  String? _redoingJobId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = context.read<AppState>();
    if (!state.hasValidApiUrl) {
      setState(() {
        _error = 'Set API URL in Settings';
        _loading = false;
      });
      return;
    }
    setState(() {
      _error = null;
      _loading = true;
    });
    try {
      final api = ApiClient(baseUrl: state.apiBaseUrl);
      final list = await api.getJobs();
      if (!mounted) return;
      setState(() {
        _jobs = list;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _cancelJob(Job job) async {
    if (job.id == null || job.id!.isEmpty) return;
    final state = context.read<AppState>();
    if (!state.hasValidApiUrl) return;
    setState(() => _cancellingJobId = job.id);
    try {
      final api = ApiClient(baseUrl: state.apiBaseUrl);
      await api.cancelJob(job.id!);
      if (!mounted) return;
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Job cancelled')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _cancellingJobId = null);
    }
  }

  /// Redo a job (create new job with same prompt). Only for error/cancelled/failed jobs.
  Future<void> _redoJob(Job job, {VoidCallback? onSuccess}) async {
    final prompt = job.prompt ?? '';
    if (prompt.isEmpty) return;
    final state = context.read<AppState>();
    if (!state.hasValidApiUrl) return;
    setState(() => _redoingJobId = job.id);
    try {
      final api = ApiClient(baseUrl: state.apiBaseUrl);
      await api.postJob(
        prompt: prompt,
        machineId: job.machineId,
        client: job.client ?? 'cursor',
      );
      if (!mounted) return;
      onSuccess?.call();
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Job redo submitted')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _redoingJobId = null);
    }
  }

  void _showJobDetail(Job job) {
    String formatTs(int? ms) {
      if (ms == null) return '—';
      final d = DateTime.fromMillisecondsSinceEpoch(ms);
      return '${d.toIso8601String()}';
    }

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) {
        return DraggableScrollableSheet(
          initialChildSize: 0.6,
          minChildSize: 0.3,
          maxChildSize: 0.95,
          expand: false,
          builder: (context, scrollController) {
            return SingleChildScrollView(
              controller: scrollController,
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    job.id ?? 'Job',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  _detailRow('Status', job.status.label),
                  if (job.machineId != null && job.machineId!.isNotEmpty)
                    _detailRow('Machine', job.machineId!),
                  if (job.missionId != null && job.missionId!.isNotEmpty)
                    _detailRow('Mission', job.missionId!),
                  _detailRow('Created', formatTs(job.createdAt)),
                  _detailRow('Updated', formatTs(job.updatedAt)),
                  if (job.message != null && job.message!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Message',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 4),
                    Text(job.message!),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'Prompt',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
                  const SizedBox(height: 4),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: SelectableText(
                      job.prompt ?? '—',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ),
                  if (job.status == JobStatus.error &&
                      (job.prompt != null && job.prompt!.isNotEmpty)) ...[
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _redoingJobId == job.id
                            ? null
                            : () => _redoJob(
                                  job,
                                  onSuccess: () =>
                                      Navigator.of(context).pop(),
                                ),
                        icon: _redoingJobId == job.id
                            ? SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Theme.of(context)
                                      .colorScheme
                                      .onPrimary,
                                ),
                              )
                            : const Icon(Icons.replay),
                        label: Text(
                            _redoingJobId == job.id ? 'Submitting…' : 'Redo job'),
                      ),
                    ),
                  ],
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: Theme.of(context).textTheme.labelMedium,
            ),
          ),
          Expanded(
            child: SelectableText(value),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Jobs'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading && _jobs.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null && _jobs.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _load,
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    if (_jobs.isEmpty) {
      return Center(
        child: Text(
          'No jobs',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 16),
        itemCount: _jobs.length,
        itemBuilder: (_, i) {
          final job = _jobs[i];
          final canCancel = job.status == JobStatus.pending ||
              job.status == JobStatus.running;
          final canRedo = job.status == JobStatus.error &&
              (job.prompt != null && job.prompt!.isNotEmpty);
          final isCancelling = _cancellingJobId == job.id;
          final isRedoing = _redoingJobId == job.id;
          final promptPreview = (job.prompt ?? '')
              .replaceAll('\n', ' ')
              .trim();
          final promptShort = promptPreview.length > 60
              ? '${promptPreview.substring(0, 60)}…'
              : promptPreview;
          final statusLabel = job.status == JobStatus.pending
              ? 'Queued'
              : job.status.label;
          return Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              onTap: () => _showJobDetail(job),
              title: Text(
                job.id ?? '—',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (promptShort.isNotEmpty)
                    Text(
                      promptShort,
                      style: Theme.of(context).textTheme.bodySmall,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          statusLabel,
                          style: Theme.of(context).textTheme.labelSmall,
                        ),
                      ),
                      if (job.machineId != null && job.machineId!.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        Text(
                          job.machineId!,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ],
              ),
              trailing: canCancel
                  ? TextButton(
                      onPressed: isCancelling
                          ? null
                          : () => _cancelJob(job),
                      child: isCancelling
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                            )
                          : const Text('Cancel'),
                    )
                  : canRedo
                      ? TextButton(
                          onPressed: isRedoing
                              ? null
                              : () => _redoJob(job),
                          child: isRedoing
                              ? SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary,
                                  ),
                                )
                              : const Text('Redo'),
                        )
                      : null,
            ),
          );
        },
      ),
    );
  }
}
