import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:stacked/stacked.dart';
import 'package:stacked/stacked_annotations.dart';

import '../app/app.locator.dart';
import '../ui/common/theme/oc_chat_look.dart';
import 'api/generated/api_models.g.dart';
import 'api_service.dart';
import 'db/oc_repositories.dart';
import 'logger_service.dart';
import 'media_service.dart';
import 'theme_service.dart';

/// How the chats look: a chat theme and a wallpaper for all of them (kept with the look, ThemeService) and, for a chat that
/// has its own, those (in the phone's database). On this phone only: nothing goes to the server and nobody else sees it.
///
/// A picture is copied into the app's own folder, small enough for a screen; what no chat uses any more is deleted. My
/// own photos go when I sign out.
class WallpaperService with ListenableServiceMixin implements InitializableDependency {
  /// where the pictures are (tests: a temporary folder)
  static Future<Directory> Function() folder = () async => Directory('${(await getApplicationSupportDirectory()).path}/wallpapers');

  final _log = locator<LoggerService>();
  ThemeService get _theme => locator<ThemeService>();
  ChatLookRepository get _repo => ChatLookRepository();

  Directory? _dir;
  var _own = <String, OcWall>{};
  var _themes = <String, String>{};

  /// (until they are read, no file is deleted: it may be a chat's)
  bool _loaded = false;

  /// copied in, on their way to a chat
  final _coming = <String>{};

  @override
  Future<void> init() async {
    try {
      _dir = await folder();
    } catch (e) {
      _log.warn('wallpaper: no folder', e);
    }
  }

  /// read the chats' own ones (once the phone's database is open)
  Future<void> load() async {
    _own = {for (final e in (await _repo.walls()).entries) e.key: OcWall.fromJson(e.value)};
    _themes = {for (final e in (await _repo.themes()).entries) e.key: OcChatTheme.of('${e.value}').id};
    _loaded = true;
    notifyListeners();
    await _tidy();
  }

  /// how [room] looks (null: all chats that have nothing of their own). A chat with its own theme gets that theme's
  /// wallpaper too, unless one was picked for it; bubbles, text size and font are the same in every chat.
  OcChatLook look(String? room) {
    final all = _theme.look, theme = _themes[room];
    return all.copyWith(theme: theme, wall: _own[room] ?? (theme == null ? null : OcWall.own));
  }

  /// what is drawn behind all chats / behind [room]
  OcWall get all => _theme.look.paper;
  OcWall of(String? room) => look(room).paper;

  /// it has a theme or a wallpaper of its own
  bool hasOwn(String room) => _own.containsKey(room) || _themes.containsKey(room);

  /// the chat theme [id] for [room] (null: for all chats). A wallpaper, bubbles or a font that were picked stay.
  Future<void> setTheme(String id, {String? room}) async {
    if (room == null) return _theme.setLook(_theme.look.copyWith(theme: id));
    _themes[room] = id;
    notifyListeners();
    await _save();
  }

  /// the picture itself (null: a pattern or a colour); [width]: a small one, in the phone's pixels
  ImageProvider? picture(OcWall wall, {int? width}) {
    final dir = _dir;
    if (wall.file == null || dir == null) return null;
    final image = FileImage(File('${dir.path}/${wall.file}'), scale: wall.tile ? 2 : 1);
    return width == null || wall.tile ? image : ResizeImage(image, width: width);
  }

  /// put [wall] behind [room] (null: behind all chats without their own). [keep] false: only shown (a slider that moves).
  Future<void> set(OcWall wall, {String? room, bool keep = true}) async {
    _coming.remove(wall.file);
    if (room == null) {
      await _theme.setLook(_theme.look.copyWith(wall: wall));
    } else {
      _own[room] = wall;
      notifyListeners();
      if (keep) await _save();
    }
    if (keep) await _tidy();
  }

  /// [room] is like the others again: its theme and its wallpaper
  Future<void> unset(String room) async {
    if (!hasOwn(room)) return;
    _own.remove(room);
    _themes.remove(room);
    notifyListeners();
    await _save();
    await _tidy();
  }

  /// a photo of mine, copied into the app; null when none was picked. Throws when it can't be used.
  Future<OcWall?> pickPhoto() async {
    final photo = await locator<MediaService>().pickPhoto(camera: false);
    if (photo == null) return null;
    return OcWall.picture(await _write(photo.upload.bytes));
  }

  /// one of the team's, copied into the app (it shows without a connection too)
  Future<OcWall> take(ApiWallpaper w) async {
    final api = locator<ApiService>();
    return OcWall.picture(await _write(await api.download(api.fileUrl(w.url))), team: w.id, tile: w.mode == ApiWallpaperMode.tile, dim: (w.dim / 100).clamp(0, OcWall.maxDim));   // (the server's is in percent)
  }

  Future<String> _write(List<int> bytes) async {
    final dir = _dir ??= await folder();
    await dir.create(recursive: true);
    final name = 'w${DateTime.now().microsecondsSinceEpoch}';
    _coming.add(name);
    await File('${dir.path}/$name').writeAsBytes(bytes, flush: true);
    return name;
  }

  Future<void> _save() async {
    try {
      await _repo.saveWalls({for (final e in _own.entries) e.key: e.value.toJson()});
      await _repo.saveThemes(_themes);
    } catch (e) {
      _log.warn('wallpaper: not kept', e);
    }
  }

  /// signed out: the chats' own ones went with the database; a photo of mine goes too
  Future<void> signedOut() async {
    _own = {};
    _themes = {};
    _coming.clear();
    if (all.file != null && all.team == null) await _theme.setLook(_theme.look.copyWith(wall: OcWall.own));
    notifyListeners();
    _loaded = true;
    await _tidy();
    _loaded = false;
  }

  /// delete the pictures nothing uses
  Future<void> _tidy() async {
    final dir = _dir;
    if (!_loaded || dir == null) return;
    try {
      if (!await dir.exists()) return;
      final used = {_theme.look.wall.file, ..._coming, for (final w in _own.values) w.file};
      await for (final f in dir.list()) {
        if (f is File && !used.contains(f.uri.pathSegments.last)) await f.delete();
      }
    } catch (e) {
      _log.warn('wallpaper: old pictures not deleted', e);
    }
  }
}
