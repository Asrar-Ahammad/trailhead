import 'dart:convert';

/// Read-only, strongly typed tool descriptor modeled after MCP `tools/list`.
class LocalMcpTool {
  const LocalMcpTool({
    required this.name,
    required this.description,
    required this.inputSchema,
    required this.handler,
  });

  final String name;
  final String description;
  final Map<String, dynamic> inputSchema;
  final Future<LocalMcpResult> Function(Map<String, dynamic> args) handler;

  Map<String, dynamic> toDescriptor() => {
    'name': name,
    'description': description,
    'inputSchema': inputSchema,
  };
}

class LocalMcpCall {
  const LocalMcpCall({required this.name, this.arguments = const {}});

  final String name;
  final Map<String, dynamic> arguments;
}

class LocalMcpResult {
  const LocalMcpResult._({
    required this.toolName,
    required this.ok,
    required this.summary,
    this.data = const {},
    this.error,
  });

  const LocalMcpResult.success({
    required String toolName,
    required String summary,
    Map<String, dynamic> data = const {},
  }) : this._(toolName: toolName, ok: true, summary: summary, data: data);

  const LocalMcpResult.failure({
    required String toolName,
    required String error,
  }) : this._(toolName: toolName, ok: false, summary: error, error: error);

  final String toolName;
  final bool ok;
  final String summary;
  final Map<String, dynamic> data;
  final String? error;

  Map<String, dynamic> toJson() => {
    'tool': toolName,
    'ok': ok,
    'summary': summary,
    if (data.isNotEmpty) 'data': data,
    if (error != null) 'error': error,
  };
}

/// In-process, read-only MCP-style tool server for local AI models.
///
/// Only explicitly registered, allowlisted tools can be executed. No arbitrary
/// database queries, shell commands, network calls, or destructive writes are
/// permitted.
class LocalMcpServer {
  LocalMcpServer(Iterable<LocalMcpTool> tools)
    : _tools = {for (final tool in tools) tool.name: tool};

  final Map<String, LocalMcpTool> _tools;

  /// Canonical read-only fitness tool names supported by Trailhead.
  static const standardToolNames = [
    'get_recent_activities',
    'get_weekly_stats',
    'get_monthly_stats',
    'get_goal_progress',
    'get_personal_records',
    'get_shoe_stats',
    'get_longest_activities',
    'get_pace_forecast',
  ];

  bool hasTool(String name) => _tools.containsKey(name);

  List<Map<String, dynamic>> listTools() => [
    for (final tool in _tools.values) tool.toDescriptor(),
  ];

  /// Compact tool catalog suitable for small local LLM prompts.
  String toToolManifest() {
    if (_tools.isEmpty) return '';
    final buffer = StringBuffer('Available local read-only tools:\n');
    for (final tool in _tools.values) {
      buffer.writeln('- ${tool.name}: ${tool.description}');
    }
    return buffer.toString().trimRight();
  }

  /// Parses an optional JSON tool call `{"tool": "...", "args": {...}}`.
  /// Returns `null` for ordinary natural-language text.
  static LocalMcpCall? parseToolCall(String text) {
    final trimmed = text.trim();
    if (!trimmed.startsWith('{') || !trimmed.endsWith('}')) return null;
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is! Map<String, dynamic>) return null;
      final name = decoded['tool'] ?? decoded['name'];
      if (name is! String || name.trim().isEmpty) return null;
      final rawArgs = decoded['args'] ?? decoded['arguments'];
      final args = rawArgs is Map<String, dynamic>
          ? Map<String, dynamic>.unmodifiable(rawArgs)
          : const <String, dynamic>{};
      return LocalMcpCall(name: name.trim(), arguments: args);
    } catch (_) {
      return null;
    }
  }

  Future<LocalMcpResult> call(LocalMcpCall request) async {
    final tool = _tools[request.name];
    if (tool == null) {
      return LocalMcpResult.failure(
        toolName: request.name,
        error: 'Tool "${request.name}" is not allowlisted.',
      );
    }
    try {
      return await tool.handler(request.arguments);
    } catch (_) {
      return LocalMcpResult.failure(
        toolName: request.name,
        error: 'Tool "${request.name}" failed safely.',
      );
    }
  }
}
