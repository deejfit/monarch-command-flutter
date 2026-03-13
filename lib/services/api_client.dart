import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/igris.dart';
import '../models/job.dart';
import '../models/machine.dart';

/// API client for Monarch Core.
/// All state is read from the API; no local inference.
class ApiClient {
  ApiClient({required this.baseUrl});

  final String baseUrl;

  Uri _uri(String path) => Uri.parse('$baseUrl$path');

  /// GET /machines
  Future<List<Machine>> getMachines() async {
    final response = await http.get(_uri('/machines'));
    if (response.statusCode != 200) {
      throw ApiException(
        'Failed to fetch machines: ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((e) => Machine.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// GET /machines/:machineId
  Future<Machine> getMachine(String machineId) async {
    final response = await http.get(_uri('/machines/$machineId'));
    if (response.statusCode != 200) {
      throw ApiException(
        'Failed to fetch machine: ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    return Machine.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// POST /jobs
  /// Sends a job prompt. Optionally include machineId and client.
  Future<Job> postJob({
    required String prompt,
    String? machineId,
    String? client,
  }) async {
    final body = <String, dynamic>{'prompt': prompt};
    if (machineId != null && machineId.isNotEmpty) {
      body['machineId'] = machineId;
    }
    if (client != null && client.isNotEmpty) {
      body['client'] = client;
    }
    final response = await http.post(
      _uri('/jobs'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw ApiException(
        'Failed to create job: ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    return Job.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// GET /jobs – list all jobs
  Future<List<Job>> getJobs() async {
    final response = await http.get(_uri('/jobs'));
    if (response.statusCode != 200) {
      throw ApiException(
        'Failed to fetch jobs: ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final list = body['jobs'] as List<dynamic>? ?? [];
    return list
        .map((e) => Job.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// POST /jobs/:jobId/cancel – cancel a PENDING or RUNNING job
  Future<Job> cancelJob(String jobId) async {
    final response = await http.post(_uri('/jobs/$jobId/cancel'));
    if (response.statusCode != 200) {
      throw ApiException(
        'Failed to cancel job: ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    return Job.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// GET /jobs/:jobId
  Future<Job> getJob(String jobId) async {
    final response = await http.get(_uri('/jobs/$jobId'));
    if (response.statusCode != 200) {
      throw ApiException(
        'Failed to fetch job: ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    return Job.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// POST /igris/plan — Igris creates Mission + Tasks; Core translates Tasks → Jobs.
  /// If [tasks] is provided and non-empty, one job is created per task; otherwise [decisionRecord] is the single task.
  Future<IgrisPlanResult> postIgrisPlan({
    required String decisionRecord,
    String? machineId,
    List<String>? tasks,
  }) async {
    final body = <String, dynamic>{
      'decision_record': decisionRecord,
    };
    if (machineId != null && machineId.isNotEmpty) {
      body['machineId'] = machineId;
    }
    if (tasks != null && tasks.isNotEmpty) {
      body['tasks'] = tasks;
    }
    final response = await http.post(
      _uri('/igris/plan'),
      headers: {'Content-Type': 'application/json'},
      body: jsonEncode(body),
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw ApiException(
        'Failed to create mission: ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    return IgrisPlanResult.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }

  /// GET /missions
  Future<List<Mission>> getMissions() async {
    final response = await http.get(_uri('/missions'));
    if (response.statusCode != 200) {
      throw ApiException(
        'Failed to fetch missions: ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    final list = jsonDecode(response.body) as List<dynamic>;
    return list
        .map((e) => Mission.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  /// GET /missions/:id — optional, for task count etc.
  Future<Mission> getMission(String missionId) async {
    final response = await http.get(_uri('/missions/$missionId'));
    if (response.statusCode != 200) {
      throw ApiException(
        'Failed to fetch mission: ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
    return Mission.fromJson(
      jsonDecode(response.body) as Map<String, dynamic>,
    );
  }
}

class ApiException implements Exception {
  ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}
