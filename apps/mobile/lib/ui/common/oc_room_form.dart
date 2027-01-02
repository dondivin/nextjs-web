import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../app/app.locator.dart';
import '../../app/app.router.dart';
import '../../models/chat_room.dart';
import '../../models/oc_error.dart';
import '../../services/api/generated/api_client.g.dart' show OcUpload;
import '../../services/api/generated/api_models.g.dart';
import '../../services/api_service.dart';
import '../../services/chat_service.dart';
import '../../services/page_note_service.dart';
import '../../services/room_service.dart';
import '../../utils/gradient.dart';
import 'oc_form_model.dart';
import 'profile_photo.dart';

/// A question being edited (E4); [key] names its text fields.
class OcQuestionDraft {
  OcQuestionDraft({required this.key, this.id, this.kind = ApiQuestionKind.choice, this.required = true, this.badge = ApiQuestionBadge.none});

  final String key;
  final String? id;
  ApiQuestionKind kind;
  bool required;
  ApiQuestionBadge badge;
}

/// What a new one starts with, so a name is all it needs (WhatsApp's way): a channel can be found, read and followed by
/// anyone; a group is private, for the people who are invited or have its link.
typedef OcReadyRoom = ({ApiGroupJoin join, ApiGroupVis visibility, bool preview});

const Map<ApiGroupKind, OcReadyRoom> ocReadyRooms = {
  ApiGroupKind.channel: (join: ApiGroupJoin.open, visibility: ApiGroupVis.public, preview: true),
  ApiGroupKind.group: (join: ApiGroupJoin.invite, visibility: ApiGroupVis.hidden, preview: false),
};

/// What a group's page and a channel's page have in common: a new one (E3, [groupId] null) or the settings of one that is
/// there (E4). Its picture, its fields, who sees it and how people come in, the questions, and saving. Each of the two pages
/// (`GroupFormViewModel`, `ChannelFormViewModel`) adds its own; the kind never changes. Drawn by `OcRoomFormPage`.
abstract class OcRoomForm extends OcFormModel {
  OcRoomForm({required this.kind, this.groupId}) {
    final g = group;
    if (g == null) {
      final ready = ocReadyRooms[kind]!;
      join = ready.join;
      visibility = ready.visibility;
      preview = ready.preview;
      return;
    }
    field('name').text = g.name;
    field('description').text = g.description;
    field('rules').text = g.rules;
    field('words').text = (g.bannedWords ?? const []).join('\n');
    join = g.join;
    visibility = g.vis;
    preview = g.preview;
    forward = g.forward;
    gradient = g.gradient;
    for (final q in g.questions) {
      final d = OcQuestionDraft(key: 'q${_n++}', id: q.id, kind: q.kind, required: q.required, badge: q.badge);
      field('${d.key}.text').text = q.text;
      field('${d.key}.options').text = q.options.join('\n');
      questions.add(d);
    }
  }

  final ApiGroupKind kind;
  final String? groupId;
  final chat = locator<ChatService>();
  final rooms = locator<RoomService>();
  int _n = 0;

  static const maxQuestions = 8;

  bool get creating => groupId == null;
  ApiGroup? get group => groupId == null ? null : chat.groupOf(OcRoomIds.group(groupId!));
  bool get canRemove => (group?.isOwner ?? false) || chat.canEdit;

  /// a text in the words of a group or of a channel
  String word(String key, [Map<String, Object> vars = const {}]) => roomText(kind, key, vars);

  late ApiGroupJoin join;
  late ApiGroupVis visibility;
  late bool preview;
  bool forward = true;
  String? gradient = OcGradient.roomColors.first;
  final questions = <OcQuestionDraft>[];

  /// only a group: end-to-end encrypted, and its members see and may write to each other (null: a channel has neither)
  bool get e2ee => false;
  bool? get contact => null;

  /// only a group: who writes, who sends links (null: a channel's admins do both)
  ApiGroupPost? get post => null;
  ApiGroupPost? get links => null;

  /// a new one: its settings are folded away, ready as they are; the person who wants it another way opens them
  bool settingsOpen = false;
  bool get showSettings => !creating || settingsOpen;
  void toggleSettings() => set(() => settingsOpen = !settingsOpen);

  /// what it will be, in a few lines on the fold: what, and how it stands
  List<(String, String)> get readyLines => [
        (word('rooms.vis'), word('rooms.vis.${visibility.wire}')),
        (word('rooms.join'), word('rooms.join.${join.wire}')),
      ];

  void set(void Function() change) {
    change();
    settle();
    rebuildUi();
  }

  /// after a change: settings that can't go together
  void settle() {}

  // ---- the picture: chosen here, sent with Create / Save ----
  OcUpload? _photo;
  ImageProvider? _fresh;
  bool _noPhoto = false;

  /// the one chosen now
  ImageProvider? get freshPhoto => _fresh;

  /// the one it has
  String? get photo {
    final u = group?.photo;
    return _noPhoto || u == null || u.isEmpty ? null : locator<ApiService>().fileUrl(u);
  }

  bool get hasPhoto => _fresh != null || photo != null;

  /// for the initials of its picture (no name yet: the first letter of what it will be)
  String get name => value('name').trim().isEmpty ? t('rooms.kind.${kind.wire}') : value('name');

  Future<void> pickPhoto() async {
    final file = await pickProfilePhoto(title: t(hasPhoto ? 'rooms.photoChange' : 'rooms.photoAdd'));
    if (file != null) takePhoto(file);
  }

  void takePhoto(OcUpload file) {
    _photo = file;
    _fresh = MemoryImage(Uint8List.fromList(file.bytes));
    rebuildUi();
  }

  void dropPhoto() {
    _photo = null;
    _fresh = null;
    _noPhoto = true;
    rebuildUi();
  }

  // ---- the questions ----
  void addQuestion() {
    if (questions.length >= maxQuestions) return;
    questions.add(OcQuestionDraft(key: 'q${_n++}'));
    rebuildUi();
  }

  void removeQuestion(OcQuestionDraft q) {
    questions.remove(q);
    rebuildUi();
  }

  List<String> _options(OcQuestionDraft q) => value('${q.key}.options').split('\n').map((x) => x.trim()).where((x) => x.isNotEmpty).toList();

  List<ApiQuestionInput> get _questions => [
        for (final q in questions)
          ApiQuestionInput(
            id: q.id,
            text: value('${q.key}.text').trim(),
            kind: q.kind,
            options: q.kind == ApiQuestionKind.choice ? _options(q) : const [],
            required: q.required,
            badge: q.badge,
          ),
      ];

  List<String> get _words => value('words').split(RegExp(r'[\n,]')).map((w) => w.trim()).where((w) => w.isNotEmpty).take(100).toList();

  // ---- saving ----
  @override
  Map<String, List<String>> get serverErrors => const {'name': ['rooms.err.name', 'rooms.err.name.channel']};

  @override
  bool check() {
    final long = value('name').trim().runes.length;
    var ok = true;
    if (long < 2 || long > 60) {
      errors['name'] = word('rooms.err.name');
      ok = false;
    }
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      final text = value('${q.key}.text').trim();
      if (text.runes.length < 2 || text.runes.length > 120) {
        errors['${q.key}.text'] = t('rooms.err.q.text', {'n': i + 1});
        ok = false;
      }
      if (q.kind == ApiQuestionKind.choice) {
        final o = _options(q);
        if (o.length < 2 || o.length > 12 || o.toSet().length != o.length) {
          errors['${q.key}.options'] = t('rooms.err.q.options', {'n': i + 1});
          ok = false;
        }
      }
    }
    // (a wrong question is in the folded part: it opens, and the page goes there)
    if (errors.keys.any((k) => k != 'name')) settingsOpen = true;
    return ok;
  }

  Future<void> save() async {
    if (creating) return _create();
    final id = groupId!;
    final ok = await submit(() async {
      await rooms.update(ApiRoomUpdateInput(
        id: id,
        name: value('name').trim(),
        description: value('description').trim(),
        rules: value('rules').trim(),
        kind: kind,
        join: join,
        visibility: visibility,
        preview: preview,
        forward: forward,
        contact: contact,
        post: post,
        links: links,
        questions: _questions,
        bannedWords: _words,
      ));
      if (gradient != null && gradient != group?.gradient) await rooms.color(id, gradient!);
      if (_photo != null) {
        await rooms.photo(id, _photo);
      } else if (_noPhoto && (group?.photo ?? '').isNotEmpty) {
        await rooms.photo(id, null);
      }
    });
    if (ok) locator<NavigationService>().back();
  }

  Future<void> _create() async {
    String? id;
    final notes = <String>[];
    final ok = await submit(() async {
      id = await rooms.create(ApiRoomCreateInput(
        name: value('name').trim(),
        description: value('description').trim(),
        rules: value('rules').trim(),
        kind: kind,
        join: join,
        visibility: visibility,
        preview: preview,
        forward: forward,
        contact: contact,
        post: post,
        links: links,
        gradient: gradient,
        questions: _questions,
        bannedWords: _words,
        e2ee: e2ee ? true : null,
      ));
      // (it exists from here on: what does not go now must not make a second one. It opens, and says what is missing)
      if (_photo case final file?) {
        try {
          await rooms.photo(id!, file);
        } catch (e) {
          final why = e is OcError && !e.offline ? e.message : null;
          notes.add([t('rooms.photoLater'), ?why].join(' '));
        }
      }
      if (await finish(id!) case final note?) notes.add(note);
    });
    if (!ok) return;
    if (notes.isNotEmpty) locator<PageNoteService>().say(notes.join(' '), leaving: true);
    // (the pages it was made on are done: back from it goes to the chats)
    locator<NavigationService>().pushNamedAndRemoveUntil<void>(Routes.conversationView, predicate: (r) => r.isFirst, arguments: ConversationViewArguments(roomId: OcRoomIds.group(id!)))?.ignore();
    opened(id!);
  }

  /// it was just made, before it opens: what else has to be done; the words for what could not (never throws)
  Future<String?> finish(String id) async => null;

  /// its chat is opening
  void opened(String id) {}

  void remove() => locator<NavigationService>().navigateToRemoveRoomView(groupId: groupId!);
}
