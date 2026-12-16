/// How asking for a new token with the device key ended (SessionService.renew).
enum OcRenew {
  /// a new token is kept: the call that failed can be made again
  renewed,

  /// this sign-in is over: the server says this phone is no longer the account's device (signed out, replaced,
  /// deleted), or the phone has no key to ask with (a sign-in from before keys): sign out here
  revoked,

  /// no answer, a busy server, or the phone's clock is off: nothing is ended, try again later
  unknown,
}
