import '../../../services/api/generated/api_models.g.dart';
import '../../common/oc_room_form.dart';

/// E3 New group, its second step ([people]: who was chosen in the first), and E4 Group settings. Only a group has encryption,
/// members who write (or only its admins), send links and see each other, and questions before joining.
class GroupFormViewModel extends OcRoomForm {
  GroupFormViewModel({super.groupId, this.people = const []}) : super(kind: ApiGroupKind.group) {
    // (a new one is open among its members, unless the person wants it another way: an announcement group, for instance)
    contact = creating || group?.contact == true;
    membersPost = group?.post != ApiGroupPost.admins;
    membersLink = group?.links == ApiGroupPost.everyone;
    e2ee = group?.e2ee == true;
  }

  /// invited as soon as it is made
  final List<String> people;

  /// members see each other, and can open a profile and write privately (off: they only see the admins)
  @override
  bool contact = false;

  /// turning it on shows the people who joined when they were told only the admins see them
  bool get shows => !creating && contact && group?.contact != true;

  /// its members write (off: only its admins, for announcements), and send web links
  bool membersPost = true, membersLink = false;
  static ApiGroupPost _who(bool everyone) => everyone ? ApiGroupPost.everyone : ApiGroupPost.admins;
  @override
  ApiGroupPost get post => _who(membersPost);
  @override
  ApiGroupPost get links => _who(membersLink);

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
  List<(String, String)> get readyLines => [
        ...super.readyLines,
        for (final (label, on) in [('rooms.fold.write', membersPost), ('rooms.fold.links', membersPost && membersLink)]) (t(label), t(on ? 'rooms.fold.everyone' : 'rooms.fold.admins')),
        for (final (label, on) in [('rooms.fold.meet', contact), ('rooms.e2ee', e2ee)]) (t(label), t(on ? 'app.security.on' : 'app.security.off')),
      ];

  @override
  Future<String?> finish(String id) async {
    if (people.isEmpty) return null;
    final left = await rooms.inviteAll(id, people);
    return left.isEmpty ? null : t('rooms.peopleLater', {'names': left.map(chat.nameOf).join(', ')});
  }
}
