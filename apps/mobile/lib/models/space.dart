/// The files of a chat that take space on this phone (J11 Data and storage).
enum OcFileKind { photo, video, doc, voice }

/// An attachment of an encrypted chat, as a message kept here names it. [sha]: its file's name on the phone. [gone]: the
/// server deleted its copy (Chat settings: delete media after N days), so this one can't be downloaded again.
typedef OcKeptFile = ({String id, String room, OcFileKind kind, String sha, bool gone});

/// One kind of file of a chat: how much is here, and how much of it may leave the phone (the server still has it, and
/// it isn't in a saved message).
class OcSpacePart {
  const OcSpacePart({this.count = 0, this.bytes = 0, this.free = 0});

  final int count, bytes, free;

  OcSpacePart add(int size, {required bool canGo}) => OcSpacePart(count: count + 1, bytes: bytes + size, free: free + (canGo ? size : 0));
}

/// What a chat takes on this phone. [room]: the server's room id.
class OcRoomSpace {
  const OcRoomSpace({required this.room, this.files = const {}, this.text = 0, this.waiting = 0});

  final String room;
  final Map<OcFileKind, OcSpacePart> files;

  /// its messages (with the small previews of their photos), and files of mine still waiting to be sent
  final int text, waiting;

  int get fileBytes => files.values.fold(0, (n, x) => n + x.bytes);
  int get bytes => fileBytes + text + waiting;
}

/// What the app takes on this phone.
class OcPhoneSpace {
  const OcPhoneSpace({required this.rooms, required this.temp, required this.other});

  /// the chats, the biggest first
  final List<OcRoomSpace> rooms;

  /// what "Clear" removes: temporary files, and opened files no message here needs any more
  final int temp;

  /// stories (they go by themselves), files that just arrived
  final int other;

  int of(OcFileKind k) => rooms.fold(0, (n, r) => n + (r.files[k]?.bytes ?? 0));
  int get text => rooms.fold(0, (n, r) => n + r.text);
  int get bytes => rooms.fold(0, (n, r) => n + r.bytes) + temp + other;
}
