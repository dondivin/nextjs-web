import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../app/app.router.dart';
import '../../../models/chat_room.dart';
import '../../../services/api/generated/api_models.g.dart';
import '../../../services/chat_service.dart';
import '../../../services/room_service.dart';
import '../../../services/toast_service.dart';
import '../../../utils/gradient.dart';
import '../../common/oc_form_model.dart';
import '../../widgets/common/oc_toast.dart';

/// A question being edited (E4); [key] names its text fields.
class OcQuestionDraft {
  OcQuestionDraft({required this.key, this.id, this.kind = ApiQuestionKind.choice, this.required = true, this.badge = ApiQuestionBadge.none});

  final String key;
  final String? id;
  ApiQuestionKind kind;
  bool required;
  ApiQuestionBadge badge;
}

/// E3 Create a group / channel ([groupId] null) and E4 Room settings: every field the server keeps.
class RoomFormViewModel extends OcFormModel {
  RoomFormViewModel({this.groupId, bool channel = false}) {
    final g = group;
    if (g == null) {
      if (channel) kind = ApiGroupKind.channel;
      return;
    }
    field('name').text = g.name;
    field('description').text = g.description;
    field('rules').text = g.rules;
    field('words').text = (g.bannedWords ?? const []).join('\n');
    kind = g.kind;
    join = g.join;
    visibility = g.vis;
    preview = g.preview;
    forward = g.forward;
    contact = g.contact == true;
    gradient = g.gradient;
    e2ee = g.e2ee == true;
    for (final q in g.questions) {
      final d = OcQuestionDraft(key: 'q${_n++}', id: q.id, kind: q.kind, required: q.required, badge: q.badge);
      field('${d.key}.text').text = q.text;
      field('${d.key}.options').text = q.options.join('\n');
      questions.add(d);
    }
  }

  final String? groupId;
  final chat = locator<ChatService>();
  int _n = 0;

  static const maxQuestions = 8;

  bool get creating => groupId == null;
  ApiGroup? get group => groupId == null ? null : chat.groupOf(OcRoomIds.group(groupId!));
  bool get canRemove => (group?.isOwner ?? false) || chat.canEdit;

  ApiGroupKind kind = ApiGroupKind.group;
  ApiGroupJoin join = ApiGroupJoin.open;
  ApiGroupVis visibility = ApiGroupVis.public;
  bool preview = true;
  bool forward = true;

  /// members can open each other's profile and write privately; off by default (members only see the admins)
  bool contact = false;
  String? gradient = OcGradient.roomColors.first;
  final questions = <OcQuestionDraft>[];

  /// end-to-end encrypted (a group only; chosen when creating, never changed later)
  bool e2ee = false;

  /// encryption needs a group joined by request or invite that isn't public (the server's rule, `e2ee.err.groupKind`)
  bool get e2eeAllowed => kind == ApiGroupKind.group && join != ApiGroupJoin.open && visibility != ApiGroupVis.public;

  /// kinds my role may make (the team: both)
  List<ApiGroupKind> get kinds => [
        if (chat.canEdit || (chat.perms?.createGroups ?? false) || kind == ApiGroupKind.group) ApiGroupKind.group,
        if (chat.canEdit || (chat.perms?.createChannels ?? false) || kind == ApiGroupKind.channel) ApiGroupKind.channel,
      ];

  void set(void Function() change) {
    change();
    if (creating && !e2eeAllowed) e2ee = false;
    if (e2ee) preview = false;
    rebuildUi();
  }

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

  @override
  Map<String, List<String>> get serverErrors => const {'name': ['rooms.err.name']};

  @override
  bool check() {
    var ok = keep('name', value('name').trim().runes.length < 2 || value('name').trim().runes.length > 60 ? 'rooms.err.name' : null);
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
    return ok;
  }

  Future<void> save() async {
    String? id;
    final rooms = locator<RoomService>();
    final ok = await submit(() async {
      if (creating) {
        id = await rooms.create(ApiRoomCreateInput(
          name: value('name').trim(),
          description: value('description').trim(),
          rules: value('rules').trim(),
          kind: kind,
          join: join,
          visibility: visibility,
          preview: preview,
          forward: forward,
          contact: kind == ApiGroupKind.group ? contact : null,
          gradient: gradient,
          questions: _questions,
          bannedWords: _words,
          e2ee: e2ee ? true : null,
        ));
      } else {
        await rooms.update(ApiRoomUpdateInput(
          id: groupId!,
          name: value('name').trim(),
          description: value('description').trim(),
          rules: value('rules').trim(),
          kind: kind,
          join: join,
          visibility: visibility,
          preview: preview,
          forward: forward,
          contact: kind == ApiGroupKind.group ? contact : null,
          questions: _questions,
          bannedWords: _words,
        ));
        if (gradient != null && gradient != group?.gradient) await rooms.color(groupId!, gradient!);
      }
    });
    if (!ok) return;
    final nav = locator<NavigationService>();
    if (creating) {
      locator<ToastService>().show(t('rooms.created', {'name': value('name').trim()}), kind: OcToastKind.ok);
      await nav.replaceWithConversationView(roomId: OcRoomIds.group(id!));
    } else {
      locator<ToastService>().show(t('rooms.saved'), kind: OcToastKind.ok);
      nav.back();
    }
  }

  void remove() => locator<NavigationService>().navigateToRemoveRoomView(groupId: groupId!);
}
