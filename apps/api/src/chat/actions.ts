import * as chat from './service'
import { predict, predictions } from './predictions'
import { myTeams, teams } from './teams'

/** The JSON actions of POST /chat-api/<action> (the route adds sign-in / sign-out and the multipart uploads: SPECIAL_ACTIONS). */
type Handler = (ctx: chat.Ctx, body: Record<string, unknown>) => Promise<Record<string, unknown>>
export const ACTIONS: Record<string, Handler> = {
  send: chat.send,
  'sticker-send': chat.sendSticker,
  react: chat.react,
  report: chat.report,
  remove: chat.remove,
  edit: chat.edit,
  mute: chat.mute,
  rules: chat.acceptRules,
  presence: chat.presence,
  seen: chat.seen,
  receipt: chat.receipt,
  stickers: chat.myStickers,
  'sticker-remove': chat.removeSticker,
  thread: chat.thread,
  profiles: chat.profiles,
  forgot: chat.forgot,
  'reset-status': chat.resetStatus,
  profile: chat.updateProfile,
  people: chat.people,
  'chat-request': chat.chatRequest,
  'chat-respond': chat.chatRespond,
  groups: chat.groups,
  'group-join': chat.groupJoin,
  'group-leave': chat.groupLeave, 'group-answers': chat.groupAnswers,
  'room-create': chat.roomCreate,
  'room-update': chat.roomUpdate,
  'room-remove': chat.roomRemove,
  'room-members': chat.roomMembers,
  'room-info': chat.roomInfo,
  history: chat.history,
  'room-color': chat.roomColor,
  'room-member': chat.roomMember,
  'room-invite': chat.roomInvite,
  'join-link': chat.roomJoinLink,
  'push-subscribe': chat.pushSubscribe,
  'push-unsubscribe': chat.pushUnsubscribe,
  'push-prefs': chat.pushPrefs,
  forward: chat.forward,
  'pm-policy': chat.pmPolicy,
  'chat-prefs': chat.chatPrefs,
  'chat-folders': chat.chatFolders,
  predict,
  predictions,
  teams,
  'my-teams': myTeams,
  'delete-account': chat.deleteAccount,
}

/** Handled by the route itself, not through ACTIONS. */
export const SPECIAL_ACTIONS = ['signup', 'login', 'reset', 'refresh', 'logout', 'avatar', 'image', 'voice', 'sticker', 'room-photo']
