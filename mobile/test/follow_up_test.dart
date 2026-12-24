import 'package:flutter_test/flutter_test.dart';
import 'package:trailhead_mobile/features/chat/domain/follow_up.dart';

void main() {
  test('follow-ups preserve scope and explicit overrides win', () {
    expect(
      resolveQuestion(['walk this month', 'and last week?', 'how about runs?']),
      'how about runs? last week',
    );
    expect(
      resolveQuestion(['longest run', 'and walks?']),
      'and walks? longest',
    );
    expect(resolveQuestion(['walk last month', 'fastest run']), 'fastest run');
  });

  test('tracks goal, consistency, and route topics across follow-ups', () {
    expect(
      resolveQuestion(['my goal progress', 'and for walks?']),
      'and for walks? goal',
    );
    expect(
      resolveQuestion(['how consistent am I', 'and for runs?']),
      'and for runs? consistency',
    );
    expect(
      resolveQuestion(['my route', 'and for walks?']),
      'and for walks? route',
    );
  });
}
