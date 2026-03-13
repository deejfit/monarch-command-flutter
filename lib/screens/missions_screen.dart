import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/igris.dart';
import '../services/api_client.dart';
import '../state/app_state.dart';

/// Mission Overview: GET /missions. Shows mission_id, status, created_at.
/// On tap shows task count (optional). Does not mix tasks and jobs.
class MissionsScreen extends StatefulWidget {
  const MissionsScreen({super.key});

  @override
  State<MissionsScreen> createState() => _MissionsScreenState();
}

class _MissionsScreenState extends State<MissionsScreen> {
  List<Mission> _missions = [];
  bool _loading = true;
  String? _error;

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
      final list = await api.getMissions();
      if (!mounted) return;
      setState(() {
        _missions = list;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mission Overview'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: _loading ? null : _load,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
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
    if (_missions.isEmpty) {
      return Center(
        child: Text(
          'No missions',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(vertical: 8),
        itemCount: _missions.length,
        itemBuilder: (_, i) {
          final m = _missions[i];
          final title = (m.title ?? m.id ?? '—').trim();
          final subtitleParts = <String>[
            if (m.description != null && m.description!.isNotEmpty) m.description!,
            if (m.status != null) m.status!,
            if (m.createdAt != null) m.createdAt!,
            if (m.taskCount != null) '${m.taskCount} tasks',
          ];
          return ListTile(
            title: Text(title.isEmpty ? 'Mission' : title),
            subtitle: subtitleParts.isEmpty
                ? null
                : Text(subtitleParts.join(' · ')),
            isThreeLine: m.description != null && m.description!.length > 40,
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _showMissionDetail(m),
          );
        },
      ),
    );
  }

  void _showMissionDetail(Mission mission) {
    final state = context.read<AppState>();
    if (!state.hasValidApiUrl) return;
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        final title = (mission.title ?? mission.id ?? 'Mission').trim();
        return SafeArea(
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title.isEmpty ? 'Mission' : title,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  if (mission.description != null &&
                      mission.description!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      mission.description!,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                  const SizedBox(height: 16),
                  Text(
                    'ID: ${mission.id ?? '—'}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  if (mission.status != null)
                    Text('Status: ${mission.status}',
                        style: Theme.of(context).textTheme.bodySmall),
                  if (mission.createdAt != null)
                    Text('Created: ${mission.createdAt}',
                        style: Theme.of(context).textTheme.bodySmall),
                  if (mission.taskCount != null)
                    Text('Tasks: ${mission.taskCount}',
                        style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
