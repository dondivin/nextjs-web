import '../services/api/generated/api_models.g.dart';

/// [m] isn't something a person wrote: a line of the chat itself (who joined, a group call, disappearing messages) or a
/// goal / card of a match. Nothing to answer, copy, keep or count as unread.
bool ocIsLine(ApiMessage m) => m.ev != null || m.note != null || m.sys != null;
