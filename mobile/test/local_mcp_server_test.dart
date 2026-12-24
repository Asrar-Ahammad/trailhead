import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/ai/domain/local_mcp_server.dart';

void main() {
  test('lists registered tools and executes allowlisted call', () async {
    final server = LocalMcpServer([
      LocalMcpTool(
        name: 'get_weekly_stats',
        description: 'Return weekly distance and pace totals.',
        inputSchema: const {'type': 'object', 'properties': {}},
        handler: (_) async => const LocalMcpResult.success(
          toolName: 'get_weekly_stats',
          summary: '18.4 km across 4 runs',
          data: {'distanceKm': 18.4, 'count': 4},
        ),
      ),
    ]);

    expect(server.listTools(), hasLength(1));
    expect(server.toToolManifest(), contains('get_weekly_stats'));

    final result = await server.call(
      const LocalMcpCall(name: 'get_weekly_stats'),
    );
    expect(result.ok, isTrue);
    expect(result.summary, '18.4 km across 4 runs');
    expect(result.data['count'], 4);
  });

  test('rejects unallowlisted tool calls safely', () async {
    final server = LocalMcpServer(const []);
    final result = await server.call(
      const LocalMcpCall(name: 'drop_database'),
    );
    expect(result.ok, isFalse);
    expect(result.error, contains('not allowlisted'));
  });

  test('parses valid JSON tool call and ignores prose', () {
    expect(LocalMcpServer.parseToolCall('Nice job on your 5k!'), isNull);
    final call = LocalMcpServer.parseToolCall(
      '{"tool":"get_recent_activities","args":{"limit":5}}',
    );
    expect(call, isNotNull);
    expect(call!.name, 'get_recent_activities');
    expect(call.arguments['limit'], 5);
  });
}
