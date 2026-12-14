import 'package:flutter_test/flutter_test.dart';
import 'package:oddsclub/utils/sse.dart';

void main() {
  test('reads data events, skips comments, retry lines and broken JSON', () async {
    final lines = Stream.fromIterable([
      ': ping',
      'retry: 4000',
      'data: {"type":"hello","conn":"c1"}',
      '',
      'data: {"type":"msg",',
      'data: "x":1}',
      '',
      'data: not json',
      '',
      'data:{"type":"receipt"}',
      '',
      'data: {"type":"cut off"',   // no blank line after: never yielded
    ]);
    final out = await lines.transform(const OcSseDecoder()).toList();
    expect(out, [
      {'type': 'hello', 'conn': 'c1'},
      {'type': 'msg', 'x': 1},
      {'type': 'receipt'},
    ]);
  });
}
