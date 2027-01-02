import * as chat from './service'
import { predict, predictions } from './predictions'
import { myTeams, teams } from './teams'
import { sync } from './sync'
import { deviceApprove, deviceRemove } from './devices'
import * as auth from './auth'
import * as e2ee from './e2ee'
import * as st from './stories'
import * as calls from './calls'
import * as gcalls from './group-calls'
import * as backup from './backup'
import { pollVote } from './polls'
import { linkPreview } from './preview'
import { translate } from './translate'
import { privacy } from './privacy'
import { chatTimer, onceOpen } from './timers'

/** The JSON actions of POST /chat-api/<action> (the route adds sign-in / sign-out and the multipart uploads: SPECIAL_ACTIONS). */
type Handler = (ctx: chat.Ctx, body: Record<string, unknown>) => Promise<Record<string, unknown>>
export const ACTIONS: Record<string, Handler> = {
  send: chat.send,
  'sticker-send': chat.sendSticker,
  react: chat.react,
  report: chat.report,
  remove: chat.remove,
  edit: chat.edit,
  'message-edits': chat.messageEdits,
  'link-preview': linkPreview,
  translate,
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
  'pin-message': chat.pinMessage,
  pins: chat.pins,
  'chat-timer': chatTimer,
  'once-open': onceOpen,
  'poll-vote': pollVote,
  'room-color': chat.roomColor,
  'room-member': chat.roomMember,
  'room-invite': chat.roomInvite,
  'join-link': chat.roomJoinLink,
  'join-look': chat.roomLinkLook,
  'push-subscribe': chat.pushSubscribe,
  'push-unsubscribe': chat.pushUnsubscribe,
  'push-prefs': chat.pushPrefs,
  forward: chat.forward,
  'pm-policy': chat.pmPolicy,
  privacy,
  'chat-prefs': chat.chatPrefs,
  'chat-folders': chat.chatFolders,
  predict,
  predictions,
  sync,
  teams,
  'my-teams': myTeams,
  'delete-account': chat.deleteAccount,
  // sign-in by code (src/chat/auth.ts), linked devices (src/chat/devices.ts): the steps that sign in are in AUTH_SESSION_ACTIONS
  'auth-start': auth.authStart,
  'auth-resend': auth.authResend,
  'auth-status': auth.authStatus,
  'auth-password-forgot': auth.authPasswordForgot,
  'auth-requests': auth.authRequests,
  'device-key-set': auth.deviceKeySet,
  'auth-deny': auth.authDeny,
  devices: auth.devices,
  'device-approve': deviceApprove,
  'device-remove': deviceRemove,
  security: auth.security,
  'two-step-set': auth.twoStepSet,
  'two-step-off': auth.twoStepOff,
  'two-step-reset-cancel': auth.twoStepResetCancel,
  // end-to-end encryption (src/chat/e2ee.ts)
  'keys-upload': e2ee.keysUpload,
  'keys-count': e2ee.keysCount,
  'keys-get': e2ee.keysGet,
  'keys-devices': e2ee.keysDevices,
  'inbox-send': e2ee.inboxSend,
  inbox: e2ee.inbox,
  'inbox-ack': e2ee.inboxAck,
  // stories (src/chat/stories.ts; posting is a multipart upload)
  stories: st.stories,
  'stories-of': st.storiesOf,
  'story-view': st.storyView,
  'story-viewers': st.storyViewers,
  'story-reply': st.storyReply,
  'story-delete': st.storyDelete,
  'story-settings': st.storySettings,
  'story-mute': st.storyMute,
  'story-hide': st.storyHide,
  // calls (src/chat/calls.ts)
  ice: calls.ice,
  'call-start': calls.callStart,
  'call-get': calls.callGet,
  'call-ring': calls.callRing,
  'call-answer': calls.callAnswer,
  'call-ice': calls.callIce,
  'call-update': calls.callUpdate,
  'call-end': calls.callEnd,
  'call-add': calls.callAdd,
  calls: calls.calls,
  'calls-delete': calls.callsDelete,
  // calls in a group (src/chat/group-calls.ts)
  'gcall-start': gcalls.gcallStart,
  'gcall-join': gcalls.gcallJoin,
  'gcall-get': gcalls.gcallGet,
  'gcall-signal': gcalls.gcallSignal,
  'gcall-set': gcalls.gcallSet,
  'gcall-beat': gcalls.gcallBeat,
  'gcall-leave': gcalls.gcallLeave,
  'gcall-add': gcalls.gcallAdd,
  'gcall-decline': gcalls.gcallDecline,
  // encrypted backup (src/chat/backup.ts; uploading is multipart)
  'backup-info': backup.backupInfo,
  'backup-delete': backup.backupDelete,
}

/** Sign-in steps that may end signed in: the route sets the cookie (website) or returns the token (app). */
export const AUTH_SESSION_ACTIONS: Record<string, Handler> = {
  'auth-verify': auth.authVerify,
  'auth-password': auth.authPassword,
  'auth-name': auth.authName,
  'auth-devices': auth.authDevices,
  'session-renew': auth.sessionRenew,   // a new token from the device's proof (no code)
}

/** Handled by the route itself, not through ACTIONS. */
export const SPECIAL_ACTIONS = ['signup', 'login', 'reset', 'refresh', 'logout', 'avatar', 'image', 'voice', 'sticker', 'room-photo', 'file', 'video', 'doc', 'story-post', 'backup-put', ...Object.keys(AUTH_SESSION_ACTIONS)]
