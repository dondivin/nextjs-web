import '../services/api/generated/api_models.g.dart';

/// A poll as it is shown: the answers with who chose each. Made from a message as the phone shows it (`E2eeService.show`),
/// so a sealed poll is already open here. The question is the message's text.
class OcPoll {
  const OcPoll._({required this.options, required this.multi, required this.voters, required this.people});

  /// null: [m] is not a poll, or its answers can't be read (then only its question shows)
  static OcPoll? of(ApiMessage m) {
    final options = m.poll?.options;
    if (options == null || options.isEmpty) return null;
    final voters = List.generate(options.length, (_) => <String>[]);
    var people = 0;
    m.poll!.votes.forEach((uid, v) {
      final c = choices(v).where((i) => i >= 0 && i < options.length).toSet();
      if (c.isEmpty || (c.length > 1 && m.poll!.multi != true)) return;
      people++;
      for (final i in c) {
        voters[i].add(uid);
      }
    });
    return OcPoll._(options: options, multi: m.poll!.multi == true, voters: voters, people: people);
  }

  /// the limits (the server's: src/chat/polls.ts)
  static const questionMax = 250, optionMax = 100, optionsMin = 2, optionsMax = 12;

  final List<String> options;

  /// several answers allowed
  final bool multi;

  /// per answer, who chose it
  final List<List<String>> voters;

  /// how many voted
  final int people;

  Set<int> choiceOf(String? uid) => {for (var i = 0; i < options.length; i++) if (voters[i].contains(uid)) i};

  /// what [uid] chooses after a tap on answer [i]: it is added or taken back; with one answer it replaces the other
  Set<int> tapped(String? uid, int i) {
    final now = choiceOf(uid);
    if (now.contains(i)) return now..remove(i);
    return multi ? (now..add(i)) : {i};
  }

  /// "0,2" as the server keeps it
  static List<int> choices(String v) => [for (final x in v.split(',')) ?int.tryParse(x)];
  static String text(Iterable<int> choice) => (choice.toList()..sort()).join(',');
}
