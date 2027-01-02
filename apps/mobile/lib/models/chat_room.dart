import '../services/api/generated/api_models.g.dart';

/// The kinds of conversation (docs/CHAT-MOBILE-API.md §4).
enum OcRoomKind {
  /// my help chat with the team (members)
  support,

  /// a member's help chat, seen by the team
  sup,

  /// a private chat between two members
  pm,

  /// the community lounge
  lounge,

  /// a group or a channel
  group,

  /// a match room (one per match on the board)
  match,
}

/// Room ids. The app always uses the **app id** (`support`, `pm:<other>`, `sup:<member>`, `g:<id>`, `lounge`,
/// `<matchId>`); the stream's messages carry the **stored** id, converted by [app].
abstract final class OcRoomIds {
  static const lounge = 'lounge';
  static const support = 'support';

  /// stored id → app id (null: not a conversation of mine)
  static String? app(String stored, {required String? uid, required bool staff}) {
    if (stored.startsWith('dm:')) {
      final member = stored.substring(3);
      if (!staff && member == uid) return support;
      return staff ? 'sup:$member' : null;
    }
    if (stored.startsWith('pm:')) {
      final pair = stored.substring(3).split('_');
      if (pair.length != 2) return null;
      if (pair[0] == uid) return 'pm:${pair[1]}';
      if (pair[1] == uid) return 'pm:${pair[0]}';
      return null;
    }
    return stored;   // lounge, <matchId>, g:<id>
  }

  /// app id → stored id (the reverse of [app]): `pm:<a>_<b>` sorted as the server names it, `dm:<member>`
  static String stored(String app, {required String? uid}) {
    if (app == support) return 'dm:$uid';
    if (app.startsWith('sup:')) return 'dm:${app.substring(4)}';
    if (app.startsWith('pm:')) return 'pm:${([uid ?? '', app.substring(3)]..sort()).join('_')}';
    return app;
  }

  static String pm(String other) => 'pm:$other';
  static String group(String id) => 'g:$id';
  static bool isGroup(String app) => app.startsWith('g:');

  /// a call of several people without a group: named like a room of a group, but there is none
  static bool isCall(String app) => app.startsWith('g:call-');
  static String sup(String member) => 'sup:$member';

  /// the other member of `pm:<uid>`, else null
  static String? pmUid(String id) => id.startsWith('pm:') ? id.substring(3) : null;

  /// the group of `g:<id>`, else null
  static String? groupId(String id) => id.startsWith('g:') ? id.substring(2) : null;

  /// the member of `sup:<uid>`, else null
  static String? supUid(String id) => id.startsWith('sup:') ? id.substring(4) : null;

  /// a one-to-one conversation (receipts per reader, "online" of the other person)
  static bool oneToOne(String id) => id == support || id.startsWith('pm:') || id.startsWith('sup:');
}

/// One conversation in the list.
/// Whether a group or channel is one of mine: I'm in it, invited, asked to join, or run it (the team runs them all).
/// The others are only under Find channels / Find groups, not on my lists.
abstract final class OcJoined {
  static bool of(ApiGroup g) => g.status != ApiGroupStatus.none || g.isAdmin || g.isOwner;

  /// invited and not in it: it isn't one of my chats yet (the invitation is in the chat with who sent it, or a request)
  static bool invited(ApiGroup g) => g.status == ApiGroupStatus.invited && !g.isAdmin && !g.isOwner;
}

class OcRoom {
  const OcRoom({required this.id, required this.kind, required this.title, this.uid, this.group, this.match, this.pendingOut = false});

  /// app id
  final String id;
  final OcRoomKind kind;
  final String title;

  /// the other person (pm, sup) or the team agent (support)
  final String? uid;
  final ApiGroup? group;
  final ApiMatch? match;

  /// a private chat I asked for, not accepted yet
  final bool pendingOut;

  bool get isMatch => kind == OcRoomKind.match;
  bool get isPerson => kind == OcRoomKind.pm || kind == OcRoomKind.sup || kind == OcRoomKind.support;
  bool get live => match?.status == ApiMatchStatus.live;
  bool get channel => group?.kind == ApiGroupKind.channel;
}

/// The state of my last message in a conversation (WhatsApp ticks).
enum OcTick { pending, sent, delivered, read }

/// How the preview line reads.
enum OcPreviewKind {
  /// the last message, a reaction, an event
  normal,

  /// "Ana is typing…" (action colour)
  typing,

  /// a hint when nothing was said yet
  hint,

  /// something to answer: an invitation (action colour)
  invite,

  /// what I wrote and didn't send ("Draft:" before it)
  draft,
}

/// A row of the chat list: everything the row shows, already worked out (ChatService.rows).
class OcRoomRow {
  const OcRoomRow({
    required this.room,
    required this.preview,
    this.previewKind = OcPreviewKind.normal,
    this.ts = 0,
    this.unread = 0,
    this.marked = false,
    this.tick,
    this.online = false,
    this.here = 0,
    this.muted = false,
  });

  final OcRoom room;
  final String preview;
  final OcPreviewKind previewKind;

  /// time of the last activity (milliseconds; 0 = none)
  final int ts;
  final int unread;

  /// I marked it as unread (a dot, no number)
  final bool marked;

  /// something to read: new messages, or marked so by me
  bool get isUnread => unread > 0 || marked;

  /// my last message's state (null: the last one isn't mine)
  final OcTick? tick;

  /// the other person is online (one-to-one chats)
  final bool online;

  /// people in this room now (match rooms, lounge, groups)
  final int here;

  /// notifications off for this group
  final bool muted;
}

/// The list's tabs (B1).
enum OcRoomFilter {
  /// everything except match rooms
  all,

  /// match rooms
  matches,
  live,
  upcoming,
  groups,
  unread,
}

/// The tabs of the bottom menu (WhatsApp's way): only the ones switched on in `OcFeatures` are shown.
enum OcHomeTab { chats, updates, groups, matches, watch, radio, calls }

/// A message of mine that isn't on the server yet.
enum OcSendState {
  /// on its way (clock)
  pending,

  /// refused or no network (Retry)
  failed,
}

/// What replaces the composer (C13), and why.
enum OcGate {
  signIn,
  muted,
  readOnly,
  teamOnly,
  channel,

  /// a group where only its admins write
  adminsOnly,
  join,
  ask,
  requested,
  invited,
  answer,

  /// a private chat I asked for, not accepted yet
  waiting,
  blocked,

  /// a private chat that ended (declined, removed)
  closed,
}

/// How I relate to a person: what their card (D1) shows and offers.
enum OcRelation {
  me,

  /// I'm a guest
  signedOut,

  /// the partner team (the help chat)
  team,

  /// my role can't start private chats
  cantPm,

  /// they take no new private chats
  closed,

  /// they take messages from anyone: the chat opens at once
  open,

  /// they accept requests first (D2)
  askFirst,

  /// I asked; waiting
  sent,

  /// they asked me
  received,

  /// we chat
  chatting,

  /// I blocked them
  blocked,
}

/// What a chat's avatar shows: a name (initials), a gradient, a photo, the online dot.
typedef OcRoomPicture = ({String name, String? gradient, String? photo, bool online});

/// I5 A saved message: a copy kept on this phone, with where it came from.
class OcSaved {
  const OcSaved({required this.room, required this.roomTitle, required this.author, required this.message, required this.savedAt});

  /// the app conversation id, to open it again
  final String room;
  final String roomTitle, author;
  final ApiMessage message;
  final int savedAt;

  bool get isPhoto => message.image != null;
  bool get isVoice => message.voice != null;
  bool get hasLink => RegExp(r'(https?://|www\.)', caseSensitive: false).hasMatch(message.text);

  factory OcSaved.fromJson(Map<String, Object?> j) => OcSaved(
        room: j['room'] as String? ?? '',
        roomTitle: j['roomTitle'] as String? ?? '',
        author: j['author'] as String? ?? '',
        message: ApiMessage.fromJson((j['message'] as Map).cast<String, Object?>()),
        savedAt: (j['savedAt'] as num?)?.toInt() ?? 0,
      );

  Map<String, Object?> toJson() => {'room': room, 'roomTitle': roomTitle, 'author': author, 'message': message.toJson(), 'savedAt': savedAt};
}
