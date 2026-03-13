import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/api_client.dart';
import '../state/app_state.dart';
import '../widgets/message_bubble.dart';

enum CommandMode { directJob, igrisPlan }

/// One message in the Igris Plan chat (separate from job timeline).
class _IgrisChatEntry {
  const _IgrisChatEntry({required this.isUser, required this.text, this.subtitle});
  final bool isUser;
  final String text;
  final String? subtitle;
}

/// Task prompts for the System Status Report test mission (validates multi-task pipeline).
const List<String> _systemStatusReportTaskPrompts = [
  'Gather system information and write it to a file named system_info_raw.txt in the current working directory. Include: (1) Operating system (e.g. uname -a or equivalent), (2) CPU information, (3) Memory information, (4) Current working directory (pwd), (5) Installed development tools you can detect (e.g. node, npm, git, python). Use simple key: value or section format. Add a line with timestamp: current date/time when gathered.',
  'Read the file system_info_raw.txt. Format its contents into a readable System Status Report with a clear header "System Status Report", sections for each category, and "Report generated at: <timestamp>" at the end. Write the formatted report to a file named system_status_report.txt in the current working directory.',
  'Verify that the file system_status_report.txt exists in the current working directory. List the file (e.g. ls -la), show its size, and print the first 25 lines of its contents. Reply with SUCCESS: system_status_report.txt verified and the requested details.',
  'Confirm the System Status Report mission is complete: the file system_status_report.txt was created and contains the required information (OS, CPU, memory, working directory, dev tools, timestamp). Reply with: Mission complete: System Status Report verified.',
];

/// Command screen (home): ChatGPT-like layout with job list and input.
class CommandScreen extends StatefulWidget {
  const CommandScreen({super.key});

  @override
  State<CommandScreen> createState() => _CommandScreenState();
}

class _CommandScreenState extends State<CommandScreen> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final _igrisScrollController = ScrollController();

  CommandMode _mode = CommandMode.igrisPlan;
  String? _lastMissionId;
  bool _isIgrisLoading = false;
  final List<_IgrisChatEntry> _igrisChatEntries = [];
  int _previousDirectJobEntryCount = 0;
  String? _cancellingJobId;

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      if (!mounted) return;
      context.read<AppState>().refreshMachines();
      context.read<AppState>().startPolling();
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _igrisScrollController.dispose();
    super.dispose();
  }

  void _send() {
    if (_mode == CommandMode.igrisPlan) {
      _sendIgris();
      return;
    }
    final prompt = _controller.text.trim();
    if (prompt.isEmpty) return;
    final state = context.read<AppState>();
    final client = state.selectedClient?.trim();
    if (client == null || client.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Select an app client before sending'),
        ),
      );
      return;
    }
    _controller.clear();
    state.createJob(prompt, client: client).then((_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      });
    });
  }

  Future<void> _sendIgris() async {
    final decisionRecord = _controller.text.trim();
    if (decisionRecord.isEmpty) return;
    final state = context.read<AppState>();
    if (!state.hasValidApiUrl) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Set API URL in Settings first')),
      );
      return;
    }
    setState(() {
      _igrisChatEntries.add(_IgrisChatEntry(
        isUser: true,
        text: decisionRecord,
        subtitle: null,
      ));
      _isIgrisLoading = true;
      _controller.clear();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_igrisScrollController.hasClients) {
        _igrisScrollController.animateTo(
          _igrisScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
    try {
      final api = ApiClient(baseUrl: state.apiBaseUrl);
      final result = await api.postIgrisPlan(
        decisionRecord: decisionRecord,
        machineId: null,
      );
      if (!mounted) return;
      setState(() {
        _lastMissionId = result.missionId;
        _isIgrisLoading = false;
        _igrisChatEntries.add(_IgrisChatEntry(
          isUser: false,
          text: 'Mission created. ${result.tasksCreated} task(s) generated.',
          subtitle: 'Mission: ${result.missionId}',
        ));
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_igrisScrollController.hasClients) {
          _igrisScrollController.animateTo(
            _igrisScrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isIgrisLoading = false;
        _igrisChatEntries.add(_IgrisChatEntry(
          isUser: false,
          text: e.message,
          subtitle: 'Error',
        ));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isIgrisLoading = false;
        _igrisChatEntries.add(_IgrisChatEntry(
          isUser: false,
          text: e.toString(),
          subtitle: 'Error',
        ));
      });
    }
  }

  Widget _buildIgrisChat() {
    if (_igrisChatEntries.isEmpty && !_isIgrisLoading) {
      return Center(
        child: Text(
          'Submit a decision record to create a mission.',
          style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );
    }
    return ListView.builder(
      controller: _igrisScrollController,
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
      itemCount: _igrisChatEntries.length + (_isIgrisLoading ? 1 : 0),
      itemBuilder: (_, i) {
        if (_isIgrisLoading && i == _igrisChatEntries.length) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        final entry = _igrisChatEntries[i];
        return Align(
          alignment: entry.isUser ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 6),
            padding: const EdgeInsets.all(14),
            constraints: BoxConstraints(
              maxWidth: MediaQuery.of(context).size.width * 0.85,
            ),
            decoration: BoxDecoration(
              color: entry.isUser
                  ? Theme.of(context).colorScheme.primaryContainer
                  : Theme.of(context).colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (entry.subtitle != null) ...[
                  Text(
                    entry.subtitle!,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context)
                              .colorScheme
                              .onSurface
                              .withValues(alpha: 0.7),
                        ),
                  ),
                  const SizedBox(height: 6),
                ],
                Text(
                  entry.text,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _createTestMission() async {
    final state = context.read<AppState>();
    if (!state.hasValidApiUrl) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Set API URL in Settings first')),
      );
      return;
    }
    setState(() {
      _igrisChatEntries.add(const _IgrisChatEntry(
        isUser: true,
        text: 'Create test mission: System Status Report (4 tasks)',
        subtitle: null,
      ));
      _isIgrisLoading = true;
    });
    try {
      final api = ApiClient(baseUrl: state.apiBaseUrl);
      final result = await api.postIgrisPlan(
        decisionRecord: 'System Status Report Test',
        machineId: null,
        tasks: _systemStatusReportTaskPrompts,
      );
      if (!mounted) return;
      setState(() {
        _lastMissionId = result.missionId;
        _isIgrisLoading = false;
        _igrisChatEntries.add(_IgrisChatEntry(
          isUser: false,
          text: 'Test mission created. ${result.tasksCreated} tasks. Mission: ${result.missionId}. Check Jobs screen to see execution.',
          subtitle: 'Mission: ${result.missionId}',
        ));
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isIgrisLoading = false;
        _igrisChatEntries.add(_IgrisChatEntry(isUser: false, text: e.message, subtitle: 'Error'));
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _isIgrisLoading = false;
        _igrisChatEntries.add(_IgrisChatEntry(isUser: false, text: e.toString(), subtitle: 'Error'));
      });
    }
  }

  void _showMachineSelector(BuildContext context) {
    final state = context.read<AppState>();
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'Select machine',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              if (state.machines.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No machines. Set API URL and refresh.'),
                )
              else
                ...state.machines.map((m) {
                  final machineId = m.machineId ?? m.id;
                  final isSelected = state.selectedMachineId == machineId;
                  final appsText = m.clients.isEmpty
                      ? (m.status ?? '—')
                      : '${m.status ?? '—'} · Apps: ${m.clients.join(', ')}';
                  return ListTile(
                    title: Text(machineId.isNotEmpty ? machineId : '—'),
                    subtitle: Text(appsText),
                    selected: isSelected,
                    onTap: () {
                      state.setSelectedMachine(
                        isSelected ? null : (machineId.isNotEmpty ? machineId : null),
                      );
                      Navigator.pop(ctx);
                    },
                  );
                }),
              ListTile(
                title: const Text('None'),
                subtitle: const Text('No specific machine'),
                selected: state.selectedMachineId == null,
                onTap: () {
                  state.setSelectedMachine(null);
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Monarch Command'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Clear chat',
            onPressed: () {
              final state = context.read<AppState>();
              if (state.jobTimelines.isEmpty) return;
              showDialog<bool>(
                context: context,
                builder: (ctx) => AlertDialog(
                  title: const Text('Clear chat?'),
                  content: const Text(
                    'Remove all messages from this view. This does not cancel jobs on the server.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Clear'),
                    ),
                  ],
                ),
              ).then((ok) {
                if (ok == true && context.mounted) {
                  context.read<AppState>().clearChat();
                }
              });
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () {
              context.read<AppState>().refreshMachines();
              context.read<AppState>().refreshJobs();
            },
          ),
          IconButton(
            icon: const Icon(Icons.list),
            tooltip: 'Jobs',
            onPressed: () => Navigator.pushNamed(context, '/jobs'),
          ),
          IconButton(
            icon: const Icon(Icons.flag),
            tooltip: 'Mission overview',
            onPressed: () => Navigator.pushNamed(context, '/missions'),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            onPressed: () {
              Navigator.pushNamed(context, '/settings');
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Mode selector
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: SegmentedButton<CommandMode>(
              segments: const [
                ButtonSegment<CommandMode>(
                  value: CommandMode.igrisPlan,
                  label: Text('Igris Plan'),
                  icon: Icon(Icons.assignment),
                ),
                ButtonSegment<CommandMode>(
                  value: CommandMode.directJob,
                  label: Text('Direct Job'),
                  icon: Icon(Icons.send),
                ),
              ],
              selected: {_mode},
              onSelectionChanged: (Set<CommandMode> selected) {
                setState(() => _mode = selected.first);
              },
            ),
          ),
          if (_mode == CommandMode.igrisPlan)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: OutlinedButton.icon(
                onPressed: _isIgrisLoading ? null : _createTestMission,
                icon: const Icon(Icons.bug_report_outlined, size: 18),
                label: const Text('Create test mission (System Status Report)'),
              ),
            ),
          if (_lastMissionId != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              child: Row(
                children: [
                  Icon(Icons.flag, size: 16, color: Theme.of(context).colorScheme.primary),
                  const SizedBox(width: 8),
                  Text(
                    'Mission: $_lastMissionId',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          // Machine selector bar (Direct Job only)
          if (_mode == CommandMode.directJob)
            Consumer<AppState>(
              builder: (_, state, __) {
                final machineId = state.selectedMachineId;
                return Material(
                  color: Theme.of(context).colorScheme.surfaceContainerLow,
                  child: InkWell(
                    onTap: () => _showMachineSelector(context),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.computer,
                            size: 20,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              (machineId != null && machineId.isNotEmpty)
                                  ? machineId
                                  : 'Select machine',
                              style: Theme.of(context).textTheme.bodyMedium,
                            ),
                          ),
                          const Icon(Icons.arrow_drop_down),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          // App client selector bar (Direct Job only; Igris assigns tasks)
          if (_mode == CommandMode.directJob)
            Consumer<AppState>(
              builder: (_, state, __) {
                final clients = state.availableClients;
                final selected = state.selectedClient;
                return Material(
                  color: Theme.of(context).colorScheme.surfaceContainerLowest,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 8,
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.apps,
                          size: 20,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'App: ',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: selected != null && clients.contains(selected)
                                  ? selected
                                  : null,
                              hint: Text(
                                clients.isEmpty
                                    ? 'No clients'
                                    : 'Select client',
                                style: Theme.of(context).textTheme.bodyMedium,
                              ),
                              isExpanded: true,
                              items: clients
                                  .map((c) => DropdownMenuItem<String>(
                                        value: c,
                                        child: Text(c),
                                      ))
                                  .toList(),
                              onChanged: clients.isEmpty
                                  ? null
                                  : (String? value) {
                                      state.setSelectedClient(value);
                                    },
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          // Error banner
          Consumer<AppState>(
            builder: (_, state, __) {
              if (state.error == null) return const SizedBox.shrink();
              return Material(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          state.error!,
                          style: TextStyle(
                            color: Theme.of(context)
                                .colorScheme
                                .onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          // Igris Plan: own chat. Direct Job: job timeline.
          Expanded(
            child: _mode == CommandMode.igrisPlan
                ? _buildIgrisChat()
                : Consumer<AppState>(
                    builder: (_, state, __) {
                      final entries = state.entriesInOrder;
                      if (entries.isEmpty) {
                        if (_previousDirectJobEntryCount != 0) {
                          WidgetsBinding.instance.addPostFrameCallback((_) {
                            if (mounted) setState(() => _previousDirectJobEntryCount = 0);
                          });
                        }
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.chat_bubble_outline,
                                size: 56,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant
                                    .withValues(alpha: 0.4),
                              ),
                              const SizedBox(height: 20),
                              Text(
                                'No messages yet',
                                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                    ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'Send a message to run a job',
                                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant
                                          .withValues(alpha: 0.8),
                                    ),
                              ),
                            ],
                          ),
                        );
                      }
                      if (entries.length > _previousDirectJobEntryCount) {
                        WidgetsBinding.instance.addPostFrameCallback((_) {
                          if (!mounted) return;
                          setState(() => _previousDirectJobEntryCount = entries.length);
                          if (_scrollController.hasClients) {
                            _scrollController.animateTo(
                              _scrollController.position.maxScrollExtent,
                              duration: const Duration(milliseconds: 300),
                              curve: Curves.easeOut,
                            );
                          }
                        });
                      }
                      return ListView.builder(
                        controller: _scrollController,
                        reverse: false,
                        padding: const EdgeInsets.symmetric(
                          vertical: 16,
                          horizontal: 4,
                        ),
                        itemCount: entries.length,
                        itemBuilder: (_, i) {
                          final entry = entries[i];
                          return MessageBubble(
                            entry: entry,
                            onCancelJob: (jobId) {
                              setState(() => _cancellingJobId = jobId);
                              context.read<AppState>().cancelJob(jobId).then((_) {
                                if (mounted) {
                                  setState(() => _cancellingJobId = null);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Job cancelled')),
                                  );
                                }
                              }).catchError((_) {
                                if (mounted) setState(() => _cancellingJobId = null);
                              });
                            },
                            isCancelling: _cancellingJobId == entry.jobId,
                          );
                        },
                      );
                    },
                  ),
          ),
          // Input
          Container(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 12,
              bottom: MediaQuery.of(context).padding.bottom + 12,
            ),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surface,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    decoration: InputDecoration(
                      hintText: _mode == CommandMode.igrisPlan
                          ? 'Decision Record'
                          : 'Message',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                      ),
                      filled: _mode == CommandMode.directJob,
                      fillColor: _mode == CommandMode.directJob
                          ? Theme.of(context)
                              .colorScheme
                              .surfaceContainerHighest
                              .withValues(alpha: 0.5)
                          : null,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 12,
                      ),
                    ),
                    maxLines: _mode == CommandMode.directJob ? 6 : 4,
                    minLines: 1,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 8),
                Consumer<AppState>(
                  builder: (_, state, __) {
                    final loading = state.isLoading || _isIgrisLoading;
                    return IconButton.filled(
                      onPressed: loading ? null : _send,
                      icon: loading
                          ? SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Theme.of(context).colorScheme.onPrimary,
                              ),
                            )
                          : const Icon(Icons.send),
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
