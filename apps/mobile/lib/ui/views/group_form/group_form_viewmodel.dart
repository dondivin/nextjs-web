import '../../../services/api/generated/api_models.g.dart';
import '../../common/oc_room_form.dart';

/// E3 New group, its second step ([people]: who was chosen in the first), and E4 Group settings. Only a group has encryption,
/// members who may message each other, and questions before joining.
class GroupFormViewModel extends OcRoomForm {
  GroupFormViewModel({super.groupId, this.people = const []}) : super(kind: ApiGroupKind.group) {
    contact = group?.contact == true;
    e2ee = group?.e2ee == true;
  }

  /// invited as soon as it is made
  final List<String> people;

  /// members can open each other's profile and write privately; off by default (members only see the admins)
  @override
  bool contact = false;

  /// end-to-end encrypted: chosen when creating, never changed later
  @override
  bool e2ee = false;

  /// encryption needs a group joined by request or invite that isn't public (the server's rule, `e2ee.err.groupKind`)
  bool get e2eeAllowed => join != ApiGroupJoin.open && visibility != ApiGroupVis.public;

  /// it is there and encrypted: it can't be opened to everyone any more
  bool get closed => !creating && e2ee;

  @override
  void settle() {
    if (creating && !e2eeAllowed) e2ee = false;
    if (e2ee) preview = false;
  }

  // (it can't be changed later, so the fold says it)
  @override
  List<(String, String)> get readyLines => [...super.readyLines, (t('rooms.e2ee'), t(e2ee ? 'app.security.on' : 'app.security.off'))];

  @override
  Future<String?> finish(String id) async {
    if (people.isEmpty) return null;
    final left = await rooms.inviteAll(id, people);
    return left.isEmpty ? null : t('rooms.peopleLater', {'names': left.map(chat.nameOf).join(', ')});
  }
}
