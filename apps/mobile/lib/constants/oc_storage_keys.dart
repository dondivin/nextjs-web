/// Every key the app saves on the device. No feature writes a key of its own.
abstract final class OcStorageKeys {
  // secure storage (keychain / keystore)
  static const token = 'oc.session.token';
  static const tokenExp = 'oc.session.exp';
  static const name = 'oc.session.name';
  static const team = 'oc.session.team';
  static const device = 'oc.device.id';   // this install's device id (code sign-in, one device per account)
  static const dbKey = 'oc.db.key';       // database encryption key (32 bytes, hex)
  static const deviceKey = 'oc.device.key';   // this phone's private key (P-256, 32 bytes hex): never sent (DeviceKeyService)
  static const deviceKeyOnServer = 'oc.device.keyOnServer';   // '1' once the server has the public half
  static const appLock = 'oc.app.lock';   // app lock: minutes away before it locks (absent: off)

  // preferences
  static const palette = 'oc.theme.palette';
  static const style = 'oc.theme.style';
  static const look = 'oc.theme.look';   // OcChatLook: bubbles, text size, wallpaper, font
  static const locale = 'oc.locale';
  static const config = 'oc.config.';   // + locale: the last configuration, for offline starts
  static const seen = 'oc.chat.seen.';   // + uid or "guest": last message time seen per room (unread counts)
  static const hello = 'oc.chat.hello.';   // + "me" or "guest": the last `hello`, to show the list offline (deleted on sign-out)
  static const searches = 'oc.chat.searches';   // recent searches (B2)
  static const hiddenBy = 'oc.chat.hiddenBy';   // J4: per room, the people whose messages I hid (JSON)
  static const shield = 'oc.chat.shield';   // rooms with the spoiler shield on (J3), a JSON list of ids
  static const breakUntil = 'oc.break.until';
  static const awayAt = 'oc.chat.away';
  static const saved = 'oc.chat.saved';   // (an older version: saved messages in plain text; SavedService takes them into the database)
  static const voiceSpeed = 'oc.chat.voiceSpeed';   // C5: 1.0 · 1.5 · 2.0
  static const recentStickers = 'oc.chat.recentStickers';   // C8: the last 16 stickers I sent
  static const recentEmoji = 'oc.emoji.recent';   // the last 32 emoji I picked in the tray
  static const emojiTones = 'oc.emoji.tones';   // the skin tone I chose, per emoji (JSON)
  static const translateChats = 'oc.translate.chats';   // the chats translated by themselves (JSON list of room ids)
  static const translateTo = 'oc.translate.to';   // J9: the language messages were last translated into
  static const voiceTextLang = 'oc.voiceText.lang';   // the language of the last voice message written down
  static const autoVideos = 'oc.data.videos', autoDocs = 'oc.data.docs';
  static const autoPhotos = 'oc.data.photos';   // J11: always / wifi / never   // J2: when the app last went to the background (ISO)   // the end of a break (I7), ISO time
}
