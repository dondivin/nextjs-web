import 'dart:async';
import 'dart:convert';

/// Reads a Server-Sent Events stream (text/event-stream) into the JSON objects of its `data:` lines.
/// Comments (`: ping`) and `retry:` lines are skipped; several `data:` lines of one event are joined.
class OcSseDecoder extends StreamTransformerBase<String, Map<String, Object?>> {
  const OcSseDecoder();

  @override
  Stream<Map<String, Object?>> bind(Stream<String> lines) async* {
    final data = <String>[];
    await for (final line in lines) {
      if (line.isEmpty) {
        if (data.isNotEmpty) {
          final text = data.join('\n');
          data.clear();
          Object? json;
          try {
            json = jsonDecode(text);
          } on FormatException {
            json = null;   // a broken event is skipped, never the whole stream
          }
          if (json is Map<String, Object?>) yield json;
        }
        continue;
      }
      if (line.startsWith(':')) continue;
      if (line.startsWith('data:')) data.add(line.substring(line.startsWith('data: ') ? 6 : 5));
    }
  }
}
