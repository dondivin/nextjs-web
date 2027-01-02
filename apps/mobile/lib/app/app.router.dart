// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// StackedNavigatorGenerator
// **************************************************************************

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:ui' as _i92;

import 'package:flutter/material.dart';
import 'package:flutter/material.dart' as _i85;
import 'package:flutter/widgets.dart' as _i87;
import 'package:stacked/stacked.dart' as _i1;
import 'package:stacked_services/stacked_services.dart' as _i97;
import 'package:talkbie/models/photo_edit.dart' as _i93;
import 'package:talkbie/models/place.dart' as _i90;
import 'package:talkbie/services/api/generated/api_models.g.dart' as _i88;
import 'package:talkbie/services/media_service.dart' as _i91;
import 'package:talkbie/services/permission_service.dart' as _i89;
import 'package:talkbie/ui/common/oc_gallery.dart' as _i95;
import 'package:talkbie/ui/common/oc_transitions.dart' as _i86;
import 'package:talkbie/ui/views/account/account_view.dart' as _i67;
import 'package:talkbie/ui/views/app_lock/app_lock_view.dart' as _i73;
import 'package:talkbie/ui/views/appearance/appearance_view.dart' as _i75;
import 'package:talkbie/ui/views/archived/archived_view.dart' as _i80;
import 'package:talkbie/ui/views/backup/backup_view.dart' as _i30;
import 'package:talkbie/ui/views/backup_password/backup_password_view.dart'
    as _i31;
import 'package:talkbie/ui/views/blocked/blocked_view.dart' as _i56;
import 'package:talkbie/ui/views/call/call_view.dart' as _i52;
import 'package:talkbie/ui/views/call_add/call_add_view.dart' as _i48;
import 'package:talkbie/ui/views/catch_up/catch_up_view.dart' as _i20;
import 'package:talkbie/ui/views/channel_form/channel_form_view.dart' as _i61;
import 'package:talkbie/ui/views/chat_list/chat_list_view.dart' as _i13;
import 'package:talkbie/ui/views/chat_unavailable/chat_unavailable_view.dart'
    as _i3;
import 'package:talkbie/ui/views/contact_pick/contact_pick_view.dart' as _i37;
import 'package:talkbie/ui/views/conversation/conversation_view.dart' as _i15;
import 'package:talkbie/ui/views/data_storage/data_storage_view.dart' as _i26;
import 'package:talkbie/ui/views/delete_account/delete_account_view.dart'
    as _i81;
import 'package:talkbie/ui/views/edit_profile/edit_profile_view.dart' as _i68;
import 'package:talkbie/ui/views/find_groups/find_groups_view.dart' as _i50;
import 'package:talkbie/ui/views/forward/forward_view.dart' as _i17;
import 'package:talkbie/ui/views/foundations/foundations_view.dart' as _i84;
import 'package:talkbie/ui/views/group_call/group_call_view.dart' as _i51;
import 'package:talkbie/ui/views/group_form/group_form_view.dart' as _i60;
import 'package:talkbie/ui/views/group_info/group_info_view.dart' as _i57;
import 'package:talkbie/ui/views/invite_link/invite_link_view.dart' as _i64;
import 'package:talkbie/ui/views/invite_people/invite_people_view.dart' as _i63;
import 'package:talkbie/ui/views/join_link/join_link_view.dart' as _i65;
import 'package:talkbie/ui/views/join_questions/join_questions_view.dart'
    as _i58;
import 'package:talkbie/ui/views/language/language_view.dart' as _i76;
import 'package:talkbie/ui/views/last_seen/last_seen_view.dart' as _i70;
import 'package:talkbie/ui/views/link_approve/link_approve_view.dart' as _i10;
import 'package:talkbie/ui/views/link_waiting/link_waiting_view.dart' as _i9;
import 'package:talkbie/ui/views/match_stats/match_stats_view.dart' as _i83;
import 'package:talkbie/ui/views/media_viewer/media_viewer_view.dart' as _i41;
import 'package:talkbie/ui/views/message_info/message_info_view.dart' as _i16;
import 'package:talkbie/ui/views/new_call/new_call_view.dart' as _i47;
import 'package:talkbie/ui/views/new_chat/new_chat_view.dart' as _i49;
import 'package:talkbie/ui/views/new_group/new_group_view.dart' as _i59;
import 'package:talkbie/ui/views/notification_settings/notification_settings_view.dart'
    as _i74;
import 'package:talkbie/ui/views/once_viewer/once_viewer_view.dart' as _i72;
import 'package:talkbie/ui/views/permission/permission_view.dart' as _i24;
import 'package:talkbie/ui/views/person/person_view.dart' as _i53;
import 'package:talkbie/ui/views/photo_crop/photo_crop_view.dart' as _i40;
import 'package:talkbie/ui/views/photo_editor/photo_editor_view.dart' as _i38;
import 'package:talkbie/ui/views/pick_teams/pick_teams_view.dart' as _i23;
import 'package:talkbie/ui/views/place_send/place_send_view.dart' as _i35;
import 'package:talkbie/ui/views/place_view/place_view_view.dart' as _i36;
import 'package:talkbie/ui/views/poll_new/poll_new_view.dart' as _i33;
import 'package:talkbie/ui/views/poll_votes/poll_votes_view.dart' as _i34;
import 'package:talkbie/ui/views/predictions/predictions_view.dart' as _i22;
import 'package:talkbie/ui/views/remove_room/remove_room_view.dart' as _i66;
import 'package:talkbie/ui/views/report/report_view.dart' as _i19;
import 'package:talkbie/ui/views/requests/requests_view.dart' as _i55;
import 'package:talkbie/ui/views/restore_backup/restore_backup_view.dart'
    as _i32;
import 'package:talkbie/ui/views/room_members/room_members_view.dart' as _i62;
import 'package:talkbie/ui/views/room_space/room_space_view.dart' as _i27;
import 'package:talkbie/ui/views/saved/saved_view.dart' as _i21;
import 'package:talkbie/ui/views/search/search_view.dart' as _i14;
import 'package:talkbie/ui/views/security/security_view.dart' as _i28;
import 'package:talkbie/ui/views/security_code/security_code_view.dart' as _i54;
import 'package:talkbie/ui/views/send_preview/send_preview_view.dart' as _i39;
import 'package:talkbie/ui/views/share/share_view.dart' as _i18;
import 'package:talkbie/ui/views/sign_in/sign_in_view.dart' as _i5;
import 'package:talkbie/ui/views/sign_in_code/sign_in_code_view.dart' as _i6;
import 'package:talkbie/ui/views/sign_in_devices/sign_in_devices_view.dart'
    as _i8;
import 'package:talkbie/ui/views/sign_in_password/sign_in_password_view.dart'
    as _i7;
import 'package:talkbie/ui/views/sign_up/sign_up_view.dart' as _i11;
import 'package:talkbie/ui/views/startup/startup_view.dart' as _i2;
import 'package:talkbie/ui/views/story_people/story_people_view.dart' as _i45;
import 'package:talkbie/ui/views/story_post/story_post_view.dart' as _i43;
import 'package:talkbie/ui/views/story_post/story_post_viewmodel.dart' as _i96;
import 'package:talkbie/ui/views/story_privacy/story_privacy_view.dart' as _i46;
import 'package:talkbie/ui/views/story_viewer/story_viewer_view.dart' as _i42;
import 'package:talkbie/ui/views/story_viewers/story_viewers_view.dart' as _i44;
import 'package:talkbie/ui/views/take_break/take_break_view.dart' as _i82;
import 'package:talkbie/ui/views/terms/terms_view.dart' as _i12;
import 'package:talkbie/ui/views/timer/timer_view.dart' as _i71;
import 'package:talkbie/ui/views/translate_lang/translate_lang_view.dart'
    as _i78;
import 'package:talkbie/ui/views/two_step/two_step_view.dart' as _i29;
import 'package:talkbie/ui/views/update_required/update_required_view.dart'
    as _i25;
import 'package:talkbie/ui/views/voice_lang/voice_lang_view.dart' as _i77;
import 'package:talkbie/ui/views/wallpaper/wallpaper_view.dart' as _i79;
import 'package:talkbie/ui/views/welcome/welcome_view.dart' as _i4;
import 'package:talkbie/ui/views/who_can_message/who_can_message_view.dart'
    as _i69;
import 'package:talkbie/ui/widgets/common/widgets.dart' as _i94;

class Routes {
  static const startupView = '/';

  static const chatUnavailableView = '/chat-unavailable-view';

  static const welcomeView = '/welcome-view';

  static const signInView = '/sign-in-view';

  static const signInCodeView = '/sign-in-code-view';

  static const signInPasswordView = '/sign-in-password-view';

  static const signInDevicesView = '/sign-in-devices-view';

  static const linkWaitingView = '/link-waiting-view';

  static const linkApproveView = '/link-approve-view';

  static const signUpView = '/sign-up-view';

  static const termsView = '/terms-view';

  static const chatListView = '/chat-list-view';

  static const searchView = '/search-view';

  static const conversationView = '/conversation-view';

  static const messageInfoView = '/message-info-view';

  static const forwardView = '/forward-view';

  static const shareView = '/share-view';

  static const reportView = '/report-view';

  static const catchUpView = '/catch-up-view';

  static const savedView = '/saved-view';

  static const predictionsView = '/predictions-view';

  static const pickTeamsView = '/pick-teams-view';

  static const permissionView = '/permission-view';

  static const updateRequiredView = '/update-required-view';

  static const dataStorageView = '/data-storage-view';

  static const roomSpaceView = '/room-space-view';

  static const securityView = '/security-view';

  static const twoStepView = '/two-step-view';

  static const backupView = '/backup-view';

  static const backupPasswordView = '/backup-password-view';

  static const restoreBackupView = '/restore-backup-view';

  static const pollNewView = '/poll-new-view';

  static const pollVotesView = '/poll-votes-view';

  static const placeSendView = '/place-send-view';

  static const placeViewView = '/place-view-view';

  static const contactPickView = '/contact-pick-view';

  static const photoEditorView = '/photo-editor-view';

  static const sendPreviewView = '/send-preview-view';

  static const photoCropView = '/photo-crop-view';

  static const mediaViewerView = '/media-viewer-view';

  static const storyViewerView = '/story-viewer-view';

  static const storyPostView = '/story-post-view';

  static const storyViewersView = '/story-viewers-view';

  static const storyPeopleView = '/story-people-view';

  static const storyPrivacyView = '/story-privacy-view';

  static const newCallView = '/new-call-view';

  static const callAddView = '/call-add-view';

  static const newChatView = '/new-chat-view';

  static const findGroupsView = '/find-groups-view';

  static const groupCallView = '/group-call-view';

  static const callView = '/call-view';

  static const personView = '/person-view';

  static const securityCodeView = '/security-code-view';

  static const requestsView = '/requests-view';

  static const blockedView = '/blocked-view';

  static const groupInfoView = '/group-info-view';

  static const joinQuestionsView = '/join-questions-view';

  static const newGroupView = '/new-group-view';

  static const groupFormView = '/group-form-view';

  static const channelFormView = '/channel-form-view';

  static const roomMembersView = '/room-members-view';

  static const invitePeopleView = '/invite-people-view';

  static const inviteLinkView = '/invite-link-view';

  static const joinLinkView = '/join-link-view';

  static const removeRoomView = '/remove-room-view';

  static const accountView = '/account-view';

  static const editProfileView = '/edit-profile-view';

  static const whoCanMessageView = '/who-can-message-view';

  static const lastSeenView = '/last-seen-view';

  static const timerView = '/timer-view';

  static const onceViewerView = '/once-viewer-view';

  static const appLockView = '/app-lock-view';

  static const notificationSettingsView = '/notification-settings-view';

  static const appearanceView = '/appearance-view';

  static const languageView = '/language-view';

  static const voiceLangView = '/voice-lang-view';

  static const translateLangView = '/translate-lang-view';

  static const wallpaperView = '/wallpaper-view';

  static const archivedView = '/archived-view';

  static const deleteAccountView = '/delete-account-view';

  static const takeBreakView = '/take-break-view';

  static const matchStatsView = '/match-stats-view';

  static const foundationsView = '/foundations-view';

  static const all = <String>{
    startupView,
    chatUnavailableView,
    welcomeView,
    signInView,
    signInCodeView,
    signInPasswordView,
    signInDevicesView,
    linkWaitingView,
    linkApproveView,
    signUpView,
    termsView,
    chatListView,
    searchView,
    conversationView,
    messageInfoView,
    forwardView,
    shareView,
    reportView,
    catchUpView,
    savedView,
    predictionsView,
    pickTeamsView,
    permissionView,
    updateRequiredView,
    dataStorageView,
    roomSpaceView,
    securityView,
    twoStepView,
    backupView,
    backupPasswordView,
    restoreBackupView,
    pollNewView,
    pollVotesView,
    placeSendView,
    placeViewView,
    contactPickView,
    photoEditorView,
    sendPreviewView,
    photoCropView,
    mediaViewerView,
    storyViewerView,
    storyPostView,
    storyViewersView,
    storyPeopleView,
    storyPrivacyView,
    newCallView,
    callAddView,
    newChatView,
    findGroupsView,
    groupCallView,
    callView,
    personView,
    securityCodeView,
    requestsView,
    blockedView,
    groupInfoView,
    joinQuestionsView,
    newGroupView,
    groupFormView,
    channelFormView,
    roomMembersView,
    invitePeopleView,
    inviteLinkView,
    joinLinkView,
    removeRoomView,
    accountView,
    editProfileView,
    whoCanMessageView,
    lastSeenView,
    timerView,
    onceViewerView,
    appLockView,
    notificationSettingsView,
    appearanceView,
    languageView,
    voiceLangView,
    translateLangView,
    wallpaperView,
    archivedView,
    deleteAccountView,
    takeBreakView,
    matchStatsView,
    foundationsView,
  };
}

class StackedRouter extends _i1.RouterBase {
  final _routes = <_i1.RouteDef>[
    _i1.RouteDef(Routes.startupView, page: _i2.StartupView),
    _i1.RouteDef(Routes.chatUnavailableView, page: _i3.ChatUnavailableView),
    _i1.RouteDef(Routes.welcomeView, page: _i4.WelcomeView),
    _i1.RouteDef(Routes.signInView, page: _i5.SignInView),
    _i1.RouteDef(Routes.signInCodeView, page: _i6.SignInCodeView),
    _i1.RouteDef(Routes.signInPasswordView, page: _i7.SignInPasswordView),
    _i1.RouteDef(Routes.signInDevicesView, page: _i8.SignInDevicesView),
    _i1.RouteDef(Routes.linkWaitingView, page: _i9.LinkWaitingView),
    _i1.RouteDef(Routes.linkApproveView, page: _i10.LinkApproveView),
    _i1.RouteDef(Routes.signUpView, page: _i11.SignUpView),
    _i1.RouteDef(Routes.termsView, page: _i12.TermsView),
    _i1.RouteDef(Routes.chatListView, page: _i13.ChatListView),
    _i1.RouteDef(Routes.searchView, page: _i14.SearchView),
    _i1.RouteDef(Routes.conversationView, page: _i15.ConversationView),
    _i1.RouteDef(Routes.messageInfoView, page: _i16.MessageInfoView),
    _i1.RouteDef(Routes.forwardView, page: _i17.ForwardView),
    _i1.RouteDef(Routes.shareView, page: _i18.ShareView),
    _i1.RouteDef(Routes.reportView, page: _i19.ReportView),
    _i1.RouteDef(Routes.catchUpView, page: _i20.CatchUpView),
    _i1.RouteDef(Routes.savedView, page: _i21.SavedView),
    _i1.RouteDef(Routes.predictionsView, page: _i22.PredictionsView),
    _i1.RouteDef(Routes.pickTeamsView, page: _i23.PickTeamsView),
    _i1.RouteDef(Routes.permissionView, page: _i24.PermissionView),
    _i1.RouteDef(Routes.updateRequiredView, page: _i25.UpdateRequiredView),
    _i1.RouteDef(Routes.dataStorageView, page: _i26.DataStorageView),
    _i1.RouteDef(Routes.roomSpaceView, page: _i27.RoomSpaceView),
    _i1.RouteDef(Routes.securityView, page: _i28.SecurityView),
    _i1.RouteDef(Routes.twoStepView, page: _i29.TwoStepView),
    _i1.RouteDef(Routes.backupView, page: _i30.BackupView),
    _i1.RouteDef(Routes.backupPasswordView, page: _i31.BackupPasswordView),
    _i1.RouteDef(Routes.restoreBackupView, page: _i32.RestoreBackupView),
    _i1.RouteDef(Routes.pollNewView, page: _i33.PollNewView),
    _i1.RouteDef(Routes.pollVotesView, page: _i34.PollVotesView),
    _i1.RouteDef(Routes.placeSendView, page: _i35.PlaceSendView),
    _i1.RouteDef(Routes.placeViewView, page: _i36.PlaceViewView),
    _i1.RouteDef(Routes.contactPickView, page: _i37.ContactPickView),
    _i1.RouteDef(Routes.photoEditorView, page: _i38.PhotoEditorView),
    _i1.RouteDef(Routes.sendPreviewView, page: _i39.SendPreviewView),
    _i1.RouteDef(Routes.photoCropView, page: _i40.PhotoCropView),
    _i1.RouteDef(Routes.mediaViewerView, page: _i41.MediaViewerView),
    _i1.RouteDef(Routes.storyViewerView, page: _i42.StoryViewerView),
    _i1.RouteDef(Routes.storyPostView, page: _i43.StoryPostView),
    _i1.RouteDef(Routes.storyViewersView, page: _i44.StoryViewersView),
    _i1.RouteDef(Routes.storyPeopleView, page: _i45.StoryPeopleView),
    _i1.RouteDef(Routes.storyPrivacyView, page: _i46.StoryPrivacyView),
    _i1.RouteDef(Routes.newCallView, page: _i47.NewCallView),
    _i1.RouteDef(Routes.callAddView, page: _i48.CallAddView),
    _i1.RouteDef(Routes.newChatView, page: _i49.NewChatView),
    _i1.RouteDef(Routes.findGroupsView, page: _i50.FindGroupsView),
    _i1.RouteDef(Routes.groupCallView, page: _i51.GroupCallView),
    _i1.RouteDef(Routes.callView, page: _i52.CallView),
    _i1.RouteDef(Routes.personView, page: _i53.PersonView),
    _i1.RouteDef(Routes.securityCodeView, page: _i54.SecurityCodeView),
    _i1.RouteDef(Routes.requestsView, page: _i55.RequestsView),
    _i1.RouteDef(Routes.blockedView, page: _i56.BlockedView),
    _i1.RouteDef(Routes.groupInfoView, page: _i57.GroupInfoView),
    _i1.RouteDef(Routes.joinQuestionsView, page: _i58.JoinQuestionsView),
    _i1.RouteDef(Routes.newGroupView, page: _i59.NewGroupView),
    _i1.RouteDef(Routes.groupFormView, page: _i60.GroupFormView),
    _i1.RouteDef(Routes.channelFormView, page: _i61.ChannelFormView),
    _i1.RouteDef(Routes.roomMembersView, page: _i62.RoomMembersView),
    _i1.RouteDef(Routes.invitePeopleView, page: _i63.InvitePeopleView),
    _i1.RouteDef(Routes.inviteLinkView, page: _i64.InviteLinkView),
    _i1.RouteDef(Routes.joinLinkView, page: _i65.JoinLinkView),
    _i1.RouteDef(Routes.removeRoomView, page: _i66.RemoveRoomView),
    _i1.RouteDef(Routes.accountView, page: _i67.AccountView),
    _i1.RouteDef(Routes.editProfileView, page: _i68.EditProfileView),
    _i1.RouteDef(Routes.whoCanMessageView, page: _i69.WhoCanMessageView),
    _i1.RouteDef(Routes.lastSeenView, page: _i70.LastSeenView),
    _i1.RouteDef(Routes.timerView, page: _i71.TimerView),
    _i1.RouteDef(Routes.onceViewerView, page: _i72.OnceViewerView),
    _i1.RouteDef(Routes.appLockView, page: _i73.AppLockView),
    _i1.RouteDef(
      Routes.notificationSettingsView,
      page: _i74.NotificationSettingsView,
    ),
    _i1.RouteDef(Routes.appearanceView, page: _i75.AppearanceView),
    _i1.RouteDef(Routes.languageView, page: _i76.LanguageView),
    _i1.RouteDef(Routes.voiceLangView, page: _i77.VoiceLangView),
    _i1.RouteDef(Routes.translateLangView, page: _i78.TranslateLangView),
    _i1.RouteDef(Routes.wallpaperView, page: _i79.WallpaperView),
    _i1.RouteDef(Routes.archivedView, page: _i80.ArchivedView),
    _i1.RouteDef(Routes.deleteAccountView, page: _i81.DeleteAccountView),
    _i1.RouteDef(Routes.takeBreakView, page: _i82.TakeBreakView),
    _i1.RouteDef(Routes.matchStatsView, page: _i83.MatchStatsView),
    _i1.RouteDef(Routes.foundationsView, page: _i84.FoundationsView),
  ];

  final _pagesMap = <Type, _i1.StackedRouteFactory>{
    _i2.StartupView: (data) {
      final args = data.getArgs<StartupViewArguments>(
        orElse: () => const StartupViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i2.StartupView(key: args.key),
        settings: data,
      );
    },
    _i3.ChatUnavailableView: (data) {
      final args = data.getArgs<ChatUnavailableViewArguments>(nullOk: false);
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i3.ChatUnavailableView(key: args.key, offline: args.offline),
        settings: data,
        transitionsBuilder: data.transition ?? _i86.ocFade,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 220),
      );
    },
    _i4.WelcomeView: (data) {
      final args = data.getArgs<WelcomeViewArguments>(
        orElse: () => const WelcomeViewArguments(),
      );
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i4.WelcomeView(key: args.key),
        settings: data,
        transitionsBuilder: data.transition ?? _i86.ocFade,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 220),
      );
    },
    _i5.SignInView: (data) {
      final args = data.getArgs<SignInViewArguments>(
        orElse: () => const SignInViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i5.SignInView(key: args.key),
        settings: data,
      );
    },
    _i6.SignInCodeView: (data) {
      final args = data.getArgs<SignInCodeViewArguments>(
        orElse: () => const SignInCodeViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i6.SignInCodeView(key: args.key),
        settings: data,
      );
    },
    _i7.SignInPasswordView: (data) {
      final args = data.getArgs<SignInPasswordViewArguments>(
        orElse: () => const SignInPasswordViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i7.SignInPasswordView(key: args.key),
        settings: data,
      );
    },
    _i8.SignInDevicesView: (data) {
      final args = data.getArgs<SignInDevicesViewArguments>(
        orElse: () => const SignInDevicesViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i8.SignInDevicesView(key: args.key),
        settings: data,
      );
    },
    _i9.LinkWaitingView: (data) {
      final args = data.getArgs<LinkWaitingViewArguments>(
        orElse: () => const LinkWaitingViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i9.LinkWaitingView(key: args.key),
        settings: data,
      );
    },
    _i10.LinkApproveView: (data) {
      final args = data.getArgs<LinkApproveViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i10.LinkApproveView(key: args.key, id: args.id),
        settings: data,
      );
    },
    _i11.SignUpView: (data) {
      final args = data.getArgs<SignUpViewArguments>(
        orElse: () => const SignUpViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i11.SignUpView(key: args.key),
        settings: data,
      );
    },
    _i12.TermsView: (data) {
      final args = data.getArgs<TermsViewArguments>(
        orElse: () => const TermsViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i12.TermsView(key: args.key),
        settings: data,
      );
    },
    _i13.ChatListView: (data) {
      final args = data.getArgs<ChatListViewArguments>(
        orElse: () => const ChatListViewArguments(),
      );
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i13.ChatListView(key: args.key),
        settings: data,
        transitionsBuilder: data.transition ?? _i86.ocFade,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 220),
      );
    },
    _i14.SearchView: (data) {
      final args = data.getArgs<SearchViewArguments>(
        orElse: () => const SearchViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i14.SearchView(
          key: args.key,
          people: args.people,
          text: args.text,
        ),
        settings: data,
      );
    },
    _i15.ConversationView: (data) {
      final args = data.getArgs<ConversationViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i15.ConversationView(
          key: args.key,
          roomId: args.roomId,
          fromMinute: args.fromMinute,
          searchFor: args.searchFor,
          atMessage: args.atMessage,
        ),
        settings: data,
      );
    },
    _i16.MessageInfoView: (data) {
      final args = data.getArgs<MessageInfoViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i16.MessageInfoView(
          key: args.key,
          roomId: args.roomId,
          messageId: args.messageId,
        ),
        settings: data,
      );
    },
    _i17.ForwardView: (data) {
      final args = data.getArgs<ForwardViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i17.ForwardView(key: args.key, messages: args.messages),
        settings: data,
      );
    },
    _i18.ShareView: (data) {
      final args = data.getArgs<ShareViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i18.ShareView(key: args.key, shared: args.shared),
        settings: data,
      );
    },
    _i19.ReportView: (data) {
      final args = data.getArgs<ReportViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i19.ReportView(
          key: args.key,
          roomId: args.roomId,
          messageId: args.messageId,
        ),
        settings: data,
      );
    },
    _i20.CatchUpView: (data) {
      final args = data.getArgs<CatchUpViewArguments>(
        orElse: () => const CatchUpViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i20.CatchUpView(key: args.key),
        settings: data,
      );
    },
    _i21.SavedView: (data) {
      final args = data.getArgs<SavedViewArguments>(
        orElse: () => const SavedViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i21.SavedView(key: args.key),
        settings: data,
      );
    },
    _i22.PredictionsView: (data) {
      final args = data.getArgs<PredictionsViewArguments>(
        orElse: () => const PredictionsViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i22.PredictionsView(key: args.key),
        settings: data,
      );
    },
    _i23.PickTeamsView: (data) {
      final args = data.getArgs<PickTeamsViewArguments>(
        orElse: () => const PickTeamsViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i23.PickTeamsView(key: args.key),
        settings: data,
      );
    },
    _i24.PermissionView: (data) {
      final args = data.getArgs<PermissionViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i24.PermissionView(
          key: args.key,
          kind: args.kind,
          denied: args.denied,
        ),
        settings: data,
      );
    },
    _i25.UpdateRequiredView: (data) {
      final args = data.getArgs<UpdateRequiredViewArguments>(nullOk: false);
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i25.UpdateRequiredView(key: args.key, current: args.current),
        settings: data,
        transitionsBuilder: data.transition ?? _i86.ocFade,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 220),
      );
    },
    _i26.DataStorageView: (data) {
      final args = data.getArgs<DataStorageViewArguments>(
        orElse: () => const DataStorageViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i26.DataStorageView(key: args.key),
        settings: data,
      );
    },
    _i27.RoomSpaceView: (data) {
      final args = data.getArgs<RoomSpaceViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i27.RoomSpaceView(key: args.key, room: args.room),
        settings: data,
      );
    },
    _i28.SecurityView: (data) {
      final args = data.getArgs<SecurityViewArguments>(
        orElse: () => const SecurityViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i28.SecurityView(key: args.key),
        settings: data,
      );
    },
    _i29.TwoStepView: (data) {
      final args = data.getArgs<TwoStepViewArguments>(
        orElse: () => const TwoStepViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i29.TwoStepView(key: args.key),
        settings: data,
      );
    },
    _i30.BackupView: (data) {
      final args = data.getArgs<BackupViewArguments>(
        orElse: () => const BackupViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i30.BackupView(key: args.key),
        settings: data,
      );
    },
    _i31.BackupPasswordView: (data) {
      final args = data.getArgs<BackupPasswordViewArguments>(
        orElse: () => const BackupPasswordViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i31.BackupPasswordView(key: args.key),
        settings: data,
      );
    },
    _i32.RestoreBackupView: (data) {
      final args = data.getArgs<RestoreBackupViewArguments>(
        orElse: () => const RestoreBackupViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i32.RestoreBackupView(key: args.key, start: args.start),
        settings: data,
      );
    },
    _i33.PollNewView: (data) {
      final args = data.getArgs<PollNewViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i33.PollNewView(key: args.key, room: args.room),
        settings: data,
      );
    },
    _i34.PollVotesView: (data) {
      final args = data.getArgs<PollVotesViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i34.PollVotesView(key: args.key, messageId: args.messageId),
        settings: data,
      );
    },
    _i35.PlaceSendView: (data) {
      final args = data.getArgs<PlaceSendViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i35.PlaceSendView(key: args.key, room: args.room),
        settings: data,
      );
    },
    _i36.PlaceViewView: (data) {
      final args = data.getArgs<PlaceViewViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i36.PlaceViewView(
          key: args.key,
          place: args.place,
          from: args.from,
        ),
        settings: data,
      );
    },
    _i37.ContactPickView: (data) {
      final args = data.getArgs<ContactPickViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i37.ContactPickView(key: args.key, room: args.room),
        settings: data,
      );
    },
    _i38.PhotoEditorView: (data) {
      final args = data.getArgs<PhotoEditorViewArguments>(nullOk: false);
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i38.PhotoEditorView(
              key: args.key,
              photo: args.photo,
              image: args.image,
              caption: args.caption,
              canOnce: args.canOnce,
              to: args.to,
            ),
        settings: data,
        transitionsBuilder: data.transition ?? _i86.ocFade,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 220),
      );
    },
    _i39.SendPreviewView: (data) {
      final args = data.getArgs<SendPreviewViewArguments>(
        orElse: () => const SendPreviewViewArguments(),
      );
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i39.SendPreviewView(
              key: args.key,
              video: args.video,
              look: args.look,
              document: args.document,
              caption: args.caption,
              to: args.to,
            ),
        settings: data,
        transitionsBuilder: data.transition ?? _i86.ocFade,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 220),
      );
    },
    _i40.PhotoCropView: (data) {
      final args = data.getArgs<PhotoCropViewArguments>(nullOk: false);
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i40.PhotoCropView(
              key: args.key,
              image: args.image,
              crop: args.crop,
              square: args.square,
              board: args.board,
              room: args.room,
            ),
        settings: data,
        opaque: false,
        transitionsBuilder: data.transition ?? _i86.ocOwnMotion,
        transitionDuration: const Duration(milliseconds: 320),
        reverseTransitionDuration: const Duration(milliseconds: 280),
      );
    },
    _i41.MediaViewerView: (data) {
      final args = data.getArgs<MediaViewerViewArguments>(nullOk: false);
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i41.MediaViewerView(
              key: args.key,
              gallery: args.gallery,
              start: args.start,
            ),
        settings: data,
        opaque: false,
        transitionsBuilder: data.transition ?? _i86.ocOwnMotion,
        transitionDuration: const Duration(milliseconds: 340),
        reverseTransitionDuration: const Duration(milliseconds: 300),
      );
    },
    _i42.StoryViewerView: (data) {
      final args = data.getArgs<StoryViewerViewArguments>(nullOk: false);
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i42.StoryViewerView(
              key: args.key,
              people: args.people,
              start: args.start,
            ),
        settings: data,
        opaque: false,
        transitionsBuilder: data.transition ?? _i86.ocSlideUp,
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 340),
      );
    },
    _i43.StoryPostView: (data) {
      final args = data.getArgs<StoryPostViewArguments>(
        orElse: () => const StoryPostViewArguments(),
      );
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i43.StoryPostView(key: args.key, start: args.start),
        settings: data,
        opaque: false,
        transitionsBuilder: data.transition ?? _i86.ocFade,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 220),
      );
    },
    _i44.StoryViewersView: (data) {
      final args = data.getArgs<StoryViewersViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i44.StoryViewersView(key: args.key, storyId: args.storyId),
        settings: data,
      );
    },
    _i45.StoryPeopleView: (data) {
      final args = data.getArgs<StoryPeopleViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i45.StoryPeopleView(
          key: args.key,
          title: args.title,
          selected: args.selected,
        ),
        settings: data,
      );
    },
    _i46.StoryPrivacyView: (data) {
      final args = data.getArgs<StoryPrivacyViewArguments>(
        orElse: () => const StoryPrivacyViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i46.StoryPrivacyView(key: args.key),
        settings: data,
      );
    },
    _i47.NewCallView: (data) {
      final args = data.getArgs<NewCallViewArguments>(
        orElse: () => const NewCallViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i47.NewCallView(key: args.key),
        settings: data,
      );
    },
    _i48.CallAddView: (data) {
      final args = data.getArgs<CallAddViewArguments>(
        orElse: () => const CallAddViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i48.CallAddView(key: args.key),
        settings: data,
      );
    },
    _i49.NewChatView: (data) {
      final args = data.getArgs<NewChatViewArguments>(
        orElse: () => const NewChatViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i49.NewChatView(key: args.key),
        settings: data,
      );
    },
    _i50.FindGroupsView: (data) {
      final args = data.getArgs<FindGroupsViewArguments>(
        orElse: () => const FindGroupsViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i50.FindGroupsView(key: args.key, channels: args.channels),
        settings: data,
      );
    },
    _i51.GroupCallView: (data) {
      final args = data.getArgs<GroupCallViewArguments>(
        orElse: () => const GroupCallViewArguments(),
      );
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i51.GroupCallView(key: args.key),
        settings: data,
        transitionsBuilder: data.transition ?? _i86.ocSlideUp,
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 340),
      );
    },
    _i52.CallView: (data) {
      final args = data.getArgs<CallViewArguments>(
        orElse: () => const CallViewArguments(),
      );
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i52.CallView(key: args.key),
        settings: data,
        transitionsBuilder: data.transition ?? _i86.ocSlideUp,
        transitionDuration: const Duration(milliseconds: 400),
        reverseTransitionDuration: const Duration(milliseconds: 340),
      );
    },
    _i53.PersonView: (data) {
      final args = data.getArgs<PersonViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i53.PersonView(key: args.key, uid: args.uid, room: args.room),
        settings: data,
      );
    },
    _i54.SecurityCodeView: (data) {
      final args = data.getArgs<SecurityCodeViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i54.SecurityCodeView(key: args.key, uid: args.uid),
        settings: data,
      );
    },
    _i55.RequestsView: (data) {
      final args = data.getArgs<RequestsViewArguments>(
        orElse: () => const RequestsViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i55.RequestsView(key: args.key, sent: args.sent),
        settings: data,
      );
    },
    _i56.BlockedView: (data) {
      final args = data.getArgs<BlockedViewArguments>(
        orElse: () => const BlockedViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i56.BlockedView(key: args.key),
        settings: data,
      );
    },
    _i57.GroupInfoView: (data) {
      final args = data.getArgs<GroupInfoViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i57.GroupInfoView(key: args.key, groupId: args.groupId),
        settings: data,
      );
    },
    _i58.JoinQuestionsView: (data) {
      final args = data.getArgs<JoinQuestionsViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i58.JoinQuestionsView(
          key: args.key,
          groupId: args.groupId,
          edit: args.edit,
        ),
        settings: data,
      );
    },
    _i59.NewGroupView: (data) {
      final args = data.getArgs<NewGroupViewArguments>(
        orElse: () => const NewGroupViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i59.NewGroupView(key: args.key),
        settings: data,
      );
    },
    _i60.GroupFormView: (data) {
      final args = data.getArgs<GroupFormViewArguments>(
        orElse: () => const GroupFormViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i60.GroupFormView(
          key: args.key,
          groupId: args.groupId,
          people: args.people,
        ),
        settings: data,
      );
    },
    _i61.ChannelFormView: (data) {
      final args = data.getArgs<ChannelFormViewArguments>(
        orElse: () => const ChannelFormViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i61.ChannelFormView(key: args.key, groupId: args.groupId),
        settings: data,
      );
    },
    _i62.RoomMembersView: (data) {
      final args = data.getArgs<RoomMembersViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i62.RoomMembersView(key: args.key, groupId: args.groupId),
        settings: data,
      );
    },
    _i63.InvitePeopleView: (data) {
      final args = data.getArgs<InvitePeopleViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i63.InvitePeopleView(key: args.key, groupId: args.groupId),
        settings: data,
      );
    },
    _i64.InviteLinkView: (data) {
      final args = data.getArgs<InviteLinkViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i64.InviteLinkView(key: args.key, groupId: args.groupId),
        settings: data,
      );
    },
    _i65.JoinLinkView: (data) {
      final args = data.getArgs<JoinLinkViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i65.JoinLinkView(key: args.key, token: args.token),
        settings: data,
      );
    },
    _i66.RemoveRoomView: (data) {
      final args = data.getArgs<RemoveRoomViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i66.RemoveRoomView(key: args.key, groupId: args.groupId),
        settings: data,
      );
    },
    _i67.AccountView: (data) {
      final args = data.getArgs<AccountViewArguments>(
        orElse: () => const AccountViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i67.AccountView(key: args.key, embedded: args.embedded),
        settings: data,
      );
    },
    _i68.EditProfileView: (data) {
      final args = data.getArgs<EditProfileViewArguments>(
        orElse: () => const EditProfileViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i68.EditProfileView(key: args.key),
        settings: data,
      );
    },
    _i69.WhoCanMessageView: (data) {
      final args = data.getArgs<WhoCanMessageViewArguments>(
        orElse: () => const WhoCanMessageViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i69.WhoCanMessageView(key: args.key),
        settings: data,
      );
    },
    _i70.LastSeenView: (data) {
      final args = data.getArgs<LastSeenViewArguments>(
        orElse: () => const LastSeenViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i70.LastSeenView(key: args.key),
        settings: data,
      );
    },
    _i71.TimerView: (data) {
      final args = data.getArgs<TimerViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i71.TimerView(key: args.key, room: args.room),
        settings: data,
      );
    },
    _i72.OnceViewerView: (data) {
      final args = data.getArgs<OnceViewerViewArguments>(nullOk: false);
      return _i85.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i72.OnceViewerView(
              key: args.key,
              message: args.message,
              title: args.title,
              subtitle: args.subtitle,
            ),
        settings: data,
        transitionsBuilder: data.transition ?? _i86.ocFade,
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 220),
      );
    },
    _i73.AppLockView: (data) {
      final args = data.getArgs<AppLockViewArguments>(
        orElse: () => const AppLockViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i73.AppLockView(key: args.key),
        settings: data,
      );
    },
    _i74.NotificationSettingsView: (data) {
      final args = data.getArgs<NotificationSettingsViewArguments>(
        orElse: () => const NotificationSettingsViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i74.NotificationSettingsView(key: args.key),
        settings: data,
      );
    },
    _i75.AppearanceView: (data) {
      final args = data.getArgs<AppearanceViewArguments>(
        orElse: () => const AppearanceViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i75.AppearanceView(key: args.key, chats: args.chats),
        settings: data,
      );
    },
    _i76.LanguageView: (data) {
      final args = data.getArgs<LanguageViewArguments>(
        orElse: () => const LanguageViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i76.LanguageView(key: args.key),
        settings: data,
      );
    },
    _i77.VoiceLangView: (data) {
      final args = data.getArgs<VoiceLangViewArguments>(
        orElse: () => const VoiceLangViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i77.VoiceLangView(key: args.key),
        settings: data,
      );
    },
    _i78.TranslateLangView: (data) {
      final args = data.getArgs<TranslateLangViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i78.TranslateLangView(key: args.key, room: args.room),
        settings: data,
      );
    },
    _i79.WallpaperView: (data) {
      final args = data.getArgs<WallpaperViewArguments>(
        orElse: () => const WallpaperViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i79.WallpaperView(key: args.key, room: args.room),
        settings: data,
      );
    },
    _i80.ArchivedView: (data) {
      final args = data.getArgs<ArchivedViewArguments>(
        orElse: () => const ArchivedViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i80.ArchivedView(key: args.key),
        settings: data,
      );
    },
    _i81.DeleteAccountView: (data) {
      final args = data.getArgs<DeleteAccountViewArguments>(
        orElse: () => const DeleteAccountViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i81.DeleteAccountView(key: args.key),
        settings: data,
      );
    },
    _i82.TakeBreakView: (data) {
      final args = data.getArgs<TakeBreakViewArguments>(
        orElse: () => const TakeBreakViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i82.TakeBreakView(key: args.key),
        settings: data,
      );
    },
    _i83.MatchStatsView: (data) {
      final args = data.getArgs<MatchStatsViewArguments>(nullOk: false);
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i83.MatchStatsView(
          key: args.key,
          matchId: args.matchId,
          match: args.match,
          fromRoom: args.fromRoom,
        ),
        settings: data,
      );
    },
    _i84.FoundationsView: (data) {
      final args = data.getArgs<FoundationsViewArguments>(
        orElse: () => const FoundationsViewArguments(),
      );
      return _i85.MaterialPageRoute<dynamic>(
        builder: (context) => _i84.FoundationsView(key: args.key),
        settings: data,
      );
    },
  };

  @override
  List<_i1.RouteDef> get routes => _routes;

  @override
  Map<Type, _i1.StackedRouteFactory> get pagesMap => _pagesMap;
}

class StartupViewArguments {
  const StartupViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant StartupViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class ChatUnavailableViewArguments {
  const ChatUnavailableViewArguments({this.key, required this.offline});

  final _i87.Key? key;

  final bool offline;

  @override
  String toString() {
    return '{"key": "$key", "offline": "$offline"}';
  }

  @override
  bool operator ==(covariant ChatUnavailableViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.offline == offline;
  }

  @override
  int get hashCode {
    return key.hashCode ^ offline.hashCode;
  }
}

class WelcomeViewArguments {
  const WelcomeViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant WelcomeViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class SignInViewArguments {
  const SignInViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant SignInViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class SignInCodeViewArguments {
  const SignInCodeViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant SignInCodeViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class SignInPasswordViewArguments {
  const SignInPasswordViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant SignInPasswordViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class SignInDevicesViewArguments {
  const SignInDevicesViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant SignInDevicesViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class LinkWaitingViewArguments {
  const LinkWaitingViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant LinkWaitingViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class LinkApproveViewArguments {
  const LinkApproveViewArguments({this.key, required this.id});

  final _i87.Key? key;

  final String id;

  @override
  String toString() {
    return '{"key": "$key", "id": "$id"}';
  }

  @override
  bool operator ==(covariant LinkApproveViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.id == id;
  }

  @override
  int get hashCode {
    return key.hashCode ^ id.hashCode;
  }
}

class SignUpViewArguments {
  const SignUpViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant SignUpViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class TermsViewArguments {
  const TermsViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant TermsViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class ChatListViewArguments {
  const ChatListViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant ChatListViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class SearchViewArguments {
  const SearchViewArguments({this.key, this.people = false, this.text = ''});

  final _i87.Key? key;

  final bool people;

  final String text;

  @override
  String toString() {
    return '{"key": "$key", "people": "$people", "text": "$text"}';
  }

  @override
  bool operator ==(covariant SearchViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.people == people && other.text == text;
  }

  @override
  int get hashCode {
    return key.hashCode ^ people.hashCode ^ text.hashCode;
  }
}

class ConversationViewArguments {
  const ConversationViewArguments({
    this.key,
    required this.roomId,
    this.fromMinute,
    this.searchFor,
    this.atMessage,
  });

  final _i87.Key? key;

  final String roomId;

  final int? fromMinute;

  final String? searchFor;

  final String? atMessage;

  @override
  String toString() {
    return '{"key": "$key", "roomId": "$roomId", "fromMinute": "$fromMinute", "searchFor": "$searchFor", "atMessage": "$atMessage"}';
  }

  @override
  bool operator ==(covariant ConversationViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.roomId == roomId &&
        other.fromMinute == fromMinute &&
        other.searchFor == searchFor &&
        other.atMessage == atMessage;
  }

  @override
  int get hashCode {
    return key.hashCode ^
        roomId.hashCode ^
        fromMinute.hashCode ^
        searchFor.hashCode ^
        atMessage.hashCode;
  }
}

class MessageInfoViewArguments {
  const MessageInfoViewArguments({
    this.key,
    required this.roomId,
    required this.messageId,
  });

  final _i87.Key? key;

  final String roomId;

  final String messageId;

  @override
  String toString() {
    return '{"key": "$key", "roomId": "$roomId", "messageId": "$messageId"}';
  }

  @override
  bool operator ==(covariant MessageInfoViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.roomId == roomId &&
        other.messageId == messageId;
  }

  @override
  int get hashCode {
    return key.hashCode ^ roomId.hashCode ^ messageId.hashCode;
  }
}

class ForwardViewArguments {
  const ForwardViewArguments({this.key, required this.messages});

  final _i87.Key? key;

  final List<_i88.ApiMessage> messages;

  @override
  String toString() {
    return '{"key": "$key", "messages": "$messages"}';
  }

  @override
  bool operator ==(covariant ForwardViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.messages == messages;
  }

  @override
  int get hashCode {
    return key.hashCode ^ messages.hashCode;
  }
}

class ShareViewArguments {
  const ShareViewArguments({this.key, required this.shared});

  final _i87.Key? key;

  final ({int files, String id, String text}) shared;

  @override
  String toString() {
    return '{"key": "$key", "shared": "$shared"}';
  }

  @override
  bool operator ==(covariant ShareViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.shared == shared;
  }

  @override
  int get hashCode {
    return key.hashCode ^ shared.hashCode;
  }
}

class ReportViewArguments {
  const ReportViewArguments({
    this.key,
    required this.roomId,
    required this.messageId,
  });

  final _i87.Key? key;

  final String roomId;

  final String messageId;

  @override
  String toString() {
    return '{"key": "$key", "roomId": "$roomId", "messageId": "$messageId"}';
  }

  @override
  bool operator ==(covariant ReportViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.roomId == roomId &&
        other.messageId == messageId;
  }

  @override
  int get hashCode {
    return key.hashCode ^ roomId.hashCode ^ messageId.hashCode;
  }
}

class CatchUpViewArguments {
  const CatchUpViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant CatchUpViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class SavedViewArguments {
  const SavedViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant SavedViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class PredictionsViewArguments {
  const PredictionsViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant PredictionsViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class PickTeamsViewArguments {
  const PickTeamsViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant PickTeamsViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class PermissionViewArguments {
  const PermissionViewArguments({
    this.key,
    required this.kind,
    this.denied = false,
  });

  final _i87.Key? key;

  final _i89.OcPermission kind;

  final bool denied;

  @override
  String toString() {
    return '{"key": "$key", "kind": "$kind", "denied": "$denied"}';
  }

  @override
  bool operator ==(covariant PermissionViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.kind == kind && other.denied == denied;
  }

  @override
  int get hashCode {
    return key.hashCode ^ kind.hashCode ^ denied.hashCode;
  }
}

class UpdateRequiredViewArguments {
  const UpdateRequiredViewArguments({this.key, required this.current});

  final _i87.Key? key;

  final String current;

  @override
  String toString() {
    return '{"key": "$key", "current": "$current"}';
  }

  @override
  bool operator ==(covariant UpdateRequiredViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.current == current;
  }

  @override
  int get hashCode {
    return key.hashCode ^ current.hashCode;
  }
}

class DataStorageViewArguments {
  const DataStorageViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant DataStorageViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class RoomSpaceViewArguments {
  const RoomSpaceViewArguments({this.key, required this.room});

  final _i87.Key? key;

  final String room;

  @override
  String toString() {
    return '{"key": "$key", "room": "$room"}';
  }

  @override
  bool operator ==(covariant RoomSpaceViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.room == room;
  }

  @override
  int get hashCode {
    return key.hashCode ^ room.hashCode;
  }
}

class SecurityViewArguments {
  const SecurityViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant SecurityViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class TwoStepViewArguments {
  const TwoStepViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant TwoStepViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class BackupViewArguments {
  const BackupViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant BackupViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class BackupPasswordViewArguments {
  const BackupPasswordViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant BackupPasswordViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class RestoreBackupViewArguments {
  const RestoreBackupViewArguments({this.key, this.start = false});

  final _i87.Key? key;

  final bool start;

  @override
  String toString() {
    return '{"key": "$key", "start": "$start"}';
  }

  @override
  bool operator ==(covariant RestoreBackupViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.start == start;
  }

  @override
  int get hashCode {
    return key.hashCode ^ start.hashCode;
  }
}

class PollNewViewArguments {
  const PollNewViewArguments({this.key, required this.room});

  final _i87.Key? key;

  final String room;

  @override
  String toString() {
    return '{"key": "$key", "room": "$room"}';
  }

  @override
  bool operator ==(covariant PollNewViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.room == room;
  }

  @override
  int get hashCode {
    return key.hashCode ^ room.hashCode;
  }
}

class PollVotesViewArguments {
  const PollVotesViewArguments({this.key, required this.messageId});

  final _i87.Key? key;

  final String messageId;

  @override
  String toString() {
    return '{"key": "$key", "messageId": "$messageId"}';
  }

  @override
  bool operator ==(covariant PollVotesViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.messageId == messageId;
  }

  @override
  int get hashCode {
    return key.hashCode ^ messageId.hashCode;
  }
}

class PlaceSendViewArguments {
  const PlaceSendViewArguments({this.key, required this.room});

  final _i87.Key? key;

  final String room;

  @override
  String toString() {
    return '{"key": "$key", "room": "$room"}';
  }

  @override
  bool operator ==(covariant PlaceSendViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.room == room;
  }

  @override
  int get hashCode {
    return key.hashCode ^ room.hashCode;
  }
}

class PlaceViewViewArguments {
  const PlaceViewViewArguments({
    this.key,
    required this.place,
    required this.from,
  });

  final _i87.Key? key;

  final _i90.OcPlace place;

  final String from;

  @override
  String toString() {
    return '{"key": "$key", "place": "$place", "from": "$from"}';
  }

  @override
  bool operator ==(covariant PlaceViewViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.place == place && other.from == from;
  }

  @override
  int get hashCode {
    return key.hashCode ^ place.hashCode ^ from.hashCode;
  }
}

class ContactPickViewArguments {
  const ContactPickViewArguments({this.key, required this.room});

  final _i87.Key? key;

  final String room;

  @override
  String toString() {
    return '{"key": "$key", "room": "$room"}';
  }

  @override
  bool operator ==(covariant ContactPickViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.room == room;
  }

  @override
  int get hashCode {
    return key.hashCode ^ room.hashCode;
  }
}

class PhotoEditorViewArguments {
  const PhotoEditorViewArguments({
    this.key,
    required this.photo,
    this.image,
    this.caption = '',
    this.canOnce = false,
    this.to = '',
  });

  final _i87.Key? key;

  final _i91.OcPickedPhoto photo;

  final _i92.Image? image;

  final String caption;

  final bool canOnce;

  final String to;

  @override
  String toString() {
    return '{"key": "$key", "photo": "$photo", "image": "$image", "caption": "$caption", "canOnce": "$canOnce", "to": "$to"}';
  }

  @override
  bool operator ==(covariant PhotoEditorViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.photo == photo &&
        other.image == image &&
        other.caption == caption &&
        other.canOnce == canOnce &&
        other.to == to;
  }

  @override
  int get hashCode {
    return key.hashCode ^
        photo.hashCode ^
        image.hashCode ^
        caption.hashCode ^
        canOnce.hashCode ^
        to.hashCode;
  }
}

class SendPreviewViewArguments {
  const SendPreviewViewArguments({
    this.key,
    this.video,
    this.look,
    this.document,
    this.caption = '',
    this.to = '',
  });

  final _i87.Key? key;

  final String? video;

  final _i91.OcVideoLook? look;

  final _i91.OcPickedDoc? document;

  final String caption;

  final String to;

  @override
  String toString() {
    return '{"key": "$key", "video": "$video", "look": "$look", "document": "$document", "caption": "$caption", "to": "$to"}';
  }

  @override
  bool operator ==(covariant SendPreviewViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.video == video &&
        other.look == look &&
        other.document == document &&
        other.caption == caption &&
        other.to == to;
  }

  @override
  int get hashCode {
    return key.hashCode ^
        video.hashCode ^
        look.hashCode ^
        document.hashCode ^
        caption.hashCode ^
        to.hashCode;
  }
}

class PhotoCropViewArguments {
  const PhotoCropViewArguments({
    this.key,
    required this.image,
    required this.crop,
    this.square = false,
    this.board,
    this.room,
  });

  final _i87.Key? key;

  final _i92.Image image;

  final _i93.OcCrop crop;

  final bool square;

  final _i94.OcEditBoard? board;

  final _i92.Rect? room;

  @override
  String toString() {
    return '{"key": "$key", "image": "$image", "crop": "$crop", "square": "$square", "board": "$board", "room": "$room"}';
  }

  @override
  bool operator ==(covariant PhotoCropViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.image == image &&
        other.crop == crop &&
        other.square == square &&
        other.board == board &&
        other.room == room;
  }

  @override
  int get hashCode {
    return key.hashCode ^
        image.hashCode ^
        crop.hashCode ^
        square.hashCode ^
        board.hashCode ^
        room.hashCode;
  }
}

class MediaViewerViewArguments {
  const MediaViewerViewArguments({
    this.key,
    required this.gallery,
    required this.start,
  });

  final _i87.Key? key;

  final _i95.OcGallery gallery;

  final String start;

  @override
  String toString() {
    return '{"key": "$key", "gallery": "$gallery", "start": "$start"}';
  }

  @override
  bool operator ==(covariant MediaViewerViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.gallery == gallery && other.start == start;
  }

  @override
  int get hashCode {
    return key.hashCode ^ gallery.hashCode ^ start.hashCode;
  }
}

class StoryViewerViewArguments {
  const StoryViewerViewArguments({
    this.key,
    required this.people,
    this.start = 0,
  });

  final _i87.Key? key;

  final List<String> people;

  final int start;

  @override
  String toString() {
    return '{"key": "$key", "people": "$people", "start": "$start"}';
  }

  @override
  bool operator ==(covariant StoryViewerViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.people == people && other.start == start;
  }

  @override
  int get hashCode {
    return key.hashCode ^ people.hashCode ^ start.hashCode;
  }
}

class StoryPostViewArguments {
  const StoryPostViewArguments({this.key, this.start = _i96.OcStoryStart.text});

  final _i87.Key? key;

  final _i96.OcStoryStart start;

  @override
  String toString() {
    return '{"key": "$key", "start": "$start"}';
  }

  @override
  bool operator ==(covariant StoryPostViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.start == start;
  }

  @override
  int get hashCode {
    return key.hashCode ^ start.hashCode;
  }
}

class StoryViewersViewArguments {
  const StoryViewersViewArguments({this.key, required this.storyId});

  final _i87.Key? key;

  final String storyId;

  @override
  String toString() {
    return '{"key": "$key", "storyId": "$storyId"}';
  }

  @override
  bool operator ==(covariant StoryViewersViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.storyId == storyId;
  }

  @override
  int get hashCode {
    return key.hashCode ^ storyId.hashCode;
  }
}

class StoryPeopleViewArguments {
  const StoryPeopleViewArguments({
    this.key,
    required this.title,
    this.selected = const [],
  });

  final _i87.Key? key;

  final String title;

  final List<String> selected;

  @override
  String toString() {
    return '{"key": "$key", "title": "$title", "selected": "$selected"}';
  }

  @override
  bool operator ==(covariant StoryPeopleViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.title == title &&
        other.selected == selected;
  }

  @override
  int get hashCode {
    return key.hashCode ^ title.hashCode ^ selected.hashCode;
  }
}

class StoryPrivacyViewArguments {
  const StoryPrivacyViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant StoryPrivacyViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class NewCallViewArguments {
  const NewCallViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant NewCallViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class CallAddViewArguments {
  const CallAddViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant CallAddViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class NewChatViewArguments {
  const NewChatViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant NewChatViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class FindGroupsViewArguments {
  const FindGroupsViewArguments({this.key, this.channels = true});

  final _i87.Key? key;

  final bool channels;

  @override
  String toString() {
    return '{"key": "$key", "channels": "$channels"}';
  }

  @override
  bool operator ==(covariant FindGroupsViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.channels == channels;
  }

  @override
  int get hashCode {
    return key.hashCode ^ channels.hashCode;
  }
}

class GroupCallViewArguments {
  const GroupCallViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant GroupCallViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class CallViewArguments {
  const CallViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant CallViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class PersonViewArguments {
  const PersonViewArguments({this.key, required this.uid, this.room});

  final _i87.Key? key;

  final String uid;

  final String? room;

  @override
  String toString() {
    return '{"key": "$key", "uid": "$uid", "room": "$room"}';
  }

  @override
  bool operator ==(covariant PersonViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.uid == uid && other.room == room;
  }

  @override
  int get hashCode {
    return key.hashCode ^ uid.hashCode ^ room.hashCode;
  }
}

class SecurityCodeViewArguments {
  const SecurityCodeViewArguments({this.key, required this.uid});

  final _i87.Key? key;

  final String uid;

  @override
  String toString() {
    return '{"key": "$key", "uid": "$uid"}';
  }

  @override
  bool operator ==(covariant SecurityCodeViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.uid == uid;
  }

  @override
  int get hashCode {
    return key.hashCode ^ uid.hashCode;
  }
}

class RequestsViewArguments {
  const RequestsViewArguments({this.key, this.sent = false});

  final _i87.Key? key;

  final bool sent;

  @override
  String toString() {
    return '{"key": "$key", "sent": "$sent"}';
  }

  @override
  bool operator ==(covariant RequestsViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.sent == sent;
  }

  @override
  int get hashCode {
    return key.hashCode ^ sent.hashCode;
  }
}

class BlockedViewArguments {
  const BlockedViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant BlockedViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class GroupInfoViewArguments {
  const GroupInfoViewArguments({this.key, required this.groupId});

  final _i87.Key? key;

  final String groupId;

  @override
  String toString() {
    return '{"key": "$key", "groupId": "$groupId"}';
  }

  @override
  bool operator ==(covariant GroupInfoViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.groupId == groupId;
  }

  @override
  int get hashCode {
    return key.hashCode ^ groupId.hashCode;
  }
}

class JoinQuestionsViewArguments {
  const JoinQuestionsViewArguments({
    this.key,
    required this.groupId,
    this.edit = false,
  });

  final _i87.Key? key;

  final String groupId;

  final bool edit;

  @override
  String toString() {
    return '{"key": "$key", "groupId": "$groupId", "edit": "$edit"}';
  }

  @override
  bool operator ==(covariant JoinQuestionsViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.groupId == groupId && other.edit == edit;
  }

  @override
  int get hashCode {
    return key.hashCode ^ groupId.hashCode ^ edit.hashCode;
  }
}

class NewGroupViewArguments {
  const NewGroupViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant NewGroupViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class GroupFormViewArguments {
  const GroupFormViewArguments({
    this.key,
    this.groupId,
    this.people = const [],
  });

  final _i87.Key? key;

  final String? groupId;

  final List<String> people;

  @override
  String toString() {
    return '{"key": "$key", "groupId": "$groupId", "people": "$people"}';
  }

  @override
  bool operator ==(covariant GroupFormViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.groupId == groupId &&
        other.people == people;
  }

  @override
  int get hashCode {
    return key.hashCode ^ groupId.hashCode ^ people.hashCode;
  }
}

class ChannelFormViewArguments {
  const ChannelFormViewArguments({this.key, this.groupId});

  final _i87.Key? key;

  final String? groupId;

  @override
  String toString() {
    return '{"key": "$key", "groupId": "$groupId"}';
  }

  @override
  bool operator ==(covariant ChannelFormViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.groupId == groupId;
  }

  @override
  int get hashCode {
    return key.hashCode ^ groupId.hashCode;
  }
}

class RoomMembersViewArguments {
  const RoomMembersViewArguments({this.key, required this.groupId});

  final _i87.Key? key;

  final String groupId;

  @override
  String toString() {
    return '{"key": "$key", "groupId": "$groupId"}';
  }

  @override
  bool operator ==(covariant RoomMembersViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.groupId == groupId;
  }

  @override
  int get hashCode {
    return key.hashCode ^ groupId.hashCode;
  }
}

class InvitePeopleViewArguments {
  const InvitePeopleViewArguments({this.key, required this.groupId});

  final _i87.Key? key;

  final String groupId;

  @override
  String toString() {
    return '{"key": "$key", "groupId": "$groupId"}';
  }

  @override
  bool operator ==(covariant InvitePeopleViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.groupId == groupId;
  }

  @override
  int get hashCode {
    return key.hashCode ^ groupId.hashCode;
  }
}

class InviteLinkViewArguments {
  const InviteLinkViewArguments({this.key, required this.groupId});

  final _i87.Key? key;

  final String groupId;

  @override
  String toString() {
    return '{"key": "$key", "groupId": "$groupId"}';
  }

  @override
  bool operator ==(covariant InviteLinkViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.groupId == groupId;
  }

  @override
  int get hashCode {
    return key.hashCode ^ groupId.hashCode;
  }
}

class JoinLinkViewArguments {
  const JoinLinkViewArguments({this.key, required this.token});

  final _i87.Key? key;

  final String token;

  @override
  String toString() {
    return '{"key": "$key", "token": "$token"}';
  }

  @override
  bool operator ==(covariant JoinLinkViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.token == token;
  }

  @override
  int get hashCode {
    return key.hashCode ^ token.hashCode;
  }
}

class RemoveRoomViewArguments {
  const RemoveRoomViewArguments({this.key, required this.groupId});

  final _i87.Key? key;

  final String groupId;

  @override
  String toString() {
    return '{"key": "$key", "groupId": "$groupId"}';
  }

  @override
  bool operator ==(covariant RemoveRoomViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.groupId == groupId;
  }

  @override
  int get hashCode {
    return key.hashCode ^ groupId.hashCode;
  }
}

class AccountViewArguments {
  const AccountViewArguments({this.key, this.embedded = false});

  final _i87.Key? key;

  final bool embedded;

  @override
  String toString() {
    return '{"key": "$key", "embedded": "$embedded"}';
  }

  @override
  bool operator ==(covariant AccountViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.embedded == embedded;
  }

  @override
  int get hashCode {
    return key.hashCode ^ embedded.hashCode;
  }
}

class EditProfileViewArguments {
  const EditProfileViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant EditProfileViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class WhoCanMessageViewArguments {
  const WhoCanMessageViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant WhoCanMessageViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class LastSeenViewArguments {
  const LastSeenViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant LastSeenViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class TimerViewArguments {
  const TimerViewArguments({this.key, required this.room});

  final _i87.Key? key;

  final String room;

  @override
  String toString() {
    return '{"key": "$key", "room": "$room"}';
  }

  @override
  bool operator ==(covariant TimerViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.room == room;
  }

  @override
  int get hashCode {
    return key.hashCode ^ room.hashCode;
  }
}

class OnceViewerViewArguments {
  const OnceViewerViewArguments({
    this.key,
    required this.message,
    required this.title,
    required this.subtitle,
  });

  final _i87.Key? key;

  final _i88.ApiMessage message;

  final String title;

  final String subtitle;

  @override
  String toString() {
    return '{"key": "$key", "message": "$message", "title": "$title", "subtitle": "$subtitle"}';
  }

  @override
  bool operator ==(covariant OnceViewerViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.message == message &&
        other.title == title &&
        other.subtitle == subtitle;
  }

  @override
  int get hashCode {
    return key.hashCode ^ message.hashCode ^ title.hashCode ^ subtitle.hashCode;
  }
}

class AppLockViewArguments {
  const AppLockViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant AppLockViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class NotificationSettingsViewArguments {
  const NotificationSettingsViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant NotificationSettingsViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class AppearanceViewArguments {
  const AppearanceViewArguments({this.key, this.chats = false});

  final _i87.Key? key;

  final bool chats;

  @override
  String toString() {
    return '{"key": "$key", "chats": "$chats"}';
  }

  @override
  bool operator ==(covariant AppearanceViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.chats == chats;
  }

  @override
  int get hashCode {
    return key.hashCode ^ chats.hashCode;
  }
}

class LanguageViewArguments {
  const LanguageViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant LanguageViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class VoiceLangViewArguments {
  const VoiceLangViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant VoiceLangViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class TranslateLangViewArguments {
  const TranslateLangViewArguments({this.key, required this.room});

  final _i87.Key? key;

  final String room;

  @override
  String toString() {
    return '{"key": "$key", "room": "$room"}';
  }

  @override
  bool operator ==(covariant TranslateLangViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.room == room;
  }

  @override
  int get hashCode {
    return key.hashCode ^ room.hashCode;
  }
}

class WallpaperViewArguments {
  const WallpaperViewArguments({this.key, this.room});

  final _i87.Key? key;

  final String? room;

  @override
  String toString() {
    return '{"key": "$key", "room": "$room"}';
  }

  @override
  bool operator ==(covariant WallpaperViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.room == room;
  }

  @override
  int get hashCode {
    return key.hashCode ^ room.hashCode;
  }
}

class ArchivedViewArguments {
  const ArchivedViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant ArchivedViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class DeleteAccountViewArguments {
  const DeleteAccountViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant DeleteAccountViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class TakeBreakViewArguments {
  const TakeBreakViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant TakeBreakViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class MatchStatsViewArguments {
  const MatchStatsViewArguments({
    this.key,
    required this.matchId,
    this.match,
    this.fromRoom = false,
  });

  final _i87.Key? key;

  final String matchId;

  final _i88.ApiMatch? match;

  final bool fromRoom;

  @override
  String toString() {
    return '{"key": "$key", "matchId": "$matchId", "match": "$match", "fromRoom": "$fromRoom"}';
  }

  @override
  bool operator ==(covariant MatchStatsViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.matchId == matchId &&
        other.match == match &&
        other.fromRoom == fromRoom;
  }

  @override
  int get hashCode {
    return key.hashCode ^ matchId.hashCode ^ match.hashCode ^ fromRoom.hashCode;
  }
}

class FoundationsViewArguments {
  const FoundationsViewArguments({this.key});

  final _i87.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant FoundationsViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

extension NavigatorStateExtension on _i97.NavigationService {
  Future<dynamic> navigateToStartupView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.startupView,
      arguments: StartupViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToChatUnavailableView({
    _i87.Key? key,
    required bool offline,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.chatUnavailableView,
      arguments: ChatUnavailableViewArguments(key: key, offline: offline),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToWelcomeView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.welcomeView,
      arguments: WelcomeViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToSignInView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.signInView,
      arguments: SignInViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToSignInCodeView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.signInCodeView,
      arguments: SignInCodeViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToSignInPasswordView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.signInPasswordView,
      arguments: SignInPasswordViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToSignInDevicesView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.signInDevicesView,
      arguments: SignInDevicesViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToLinkWaitingView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.linkWaitingView,
      arguments: LinkWaitingViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToLinkApproveView({
    _i87.Key? key,
    required String id,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.linkApproveView,
      arguments: LinkApproveViewArguments(key: key, id: id),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToSignUpView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.signUpView,
      arguments: SignUpViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToTermsView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.termsView,
      arguments: TermsViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToChatListView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.chatListView,
      arguments: ChatListViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToSearchView({
    _i87.Key? key,
    bool people = false,
    String text = '',
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.searchView,
      arguments: SearchViewArguments(key: key, people: people, text: text),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToConversationView({
    _i87.Key? key,
    required String roomId,
    int? fromMinute,
    String? searchFor,
    String? atMessage,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.conversationView,
      arguments: ConversationViewArguments(
        key: key,
        roomId: roomId,
        fromMinute: fromMinute,
        searchFor: searchFor,
        atMessage: atMessage,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToMessageInfoView({
    _i87.Key? key,
    required String roomId,
    required String messageId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.messageInfoView,
      arguments: MessageInfoViewArguments(
        key: key,
        roomId: roomId,
        messageId: messageId,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToForwardView({
    _i87.Key? key,
    required List<_i88.ApiMessage> messages,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.forwardView,
      arguments: ForwardViewArguments(key: key, messages: messages),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToShareView({
    _i87.Key? key,
    required ({int files, String id, String text}) shared,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.shareView,
      arguments: ShareViewArguments(key: key, shared: shared),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToReportView({
    _i87.Key? key,
    required String roomId,
    required String messageId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.reportView,
      arguments: ReportViewArguments(
        key: key,
        roomId: roomId,
        messageId: messageId,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToCatchUpView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.catchUpView,
      arguments: CatchUpViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToSavedView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.savedView,
      arguments: SavedViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPredictionsView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.predictionsView,
      arguments: PredictionsViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPickTeamsView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.pickTeamsView,
      arguments: PickTeamsViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPermissionView({
    _i87.Key? key,
    required _i89.OcPermission kind,
    bool denied = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.permissionView,
      arguments: PermissionViewArguments(key: key, kind: kind, denied: denied),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToUpdateRequiredView({
    _i87.Key? key,
    required String current,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.updateRequiredView,
      arguments: UpdateRequiredViewArguments(key: key, current: current),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToDataStorageView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.dataStorageView,
      arguments: DataStorageViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToRoomSpaceView({
    _i87.Key? key,
    required String room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.roomSpaceView,
      arguments: RoomSpaceViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToSecurityView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.securityView,
      arguments: SecurityViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToTwoStepView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.twoStepView,
      arguments: TwoStepViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToBackupView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.backupView,
      arguments: BackupViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToBackupPasswordView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.backupPasswordView,
      arguments: BackupPasswordViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToRestoreBackupView({
    _i87.Key? key,
    bool start = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.restoreBackupView,
      arguments: RestoreBackupViewArguments(key: key, start: start),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPollNewView({
    _i87.Key? key,
    required String room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.pollNewView,
      arguments: PollNewViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPollVotesView({
    _i87.Key? key,
    required String messageId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.pollVotesView,
      arguments: PollVotesViewArguments(key: key, messageId: messageId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPlaceSendView({
    _i87.Key? key,
    required String room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.placeSendView,
      arguments: PlaceSendViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPlaceViewView({
    _i87.Key? key,
    required _i90.OcPlace place,
    required String from,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.placeViewView,
      arguments: PlaceViewViewArguments(key: key, place: place, from: from),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToContactPickView({
    _i87.Key? key,
    required String room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.contactPickView,
      arguments: ContactPickViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPhotoEditorView({
    _i87.Key? key,
    required _i91.OcPickedPhoto photo,
    _i92.Image? image,
    String caption = '',
    bool canOnce = false,
    String to = '',
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.photoEditorView,
      arguments: PhotoEditorViewArguments(
        key: key,
        photo: photo,
        image: image,
        caption: caption,
        canOnce: canOnce,
        to: to,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToSendPreviewView({
    _i87.Key? key,
    String? video,
    _i91.OcVideoLook? look,
    _i91.OcPickedDoc? document,
    String caption = '',
    String to = '',
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.sendPreviewView,
      arguments: SendPreviewViewArguments(
        key: key,
        video: video,
        look: look,
        document: document,
        caption: caption,
        to: to,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPhotoCropView({
    _i87.Key? key,
    required _i92.Image image,
    required _i93.OcCrop crop,
    bool square = false,
    _i94.OcEditBoard? board,
    _i92.Rect? room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.photoCropView,
      arguments: PhotoCropViewArguments(
        key: key,
        image: image,
        crop: crop,
        square: square,
        board: board,
        room: room,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToMediaViewerView({
    _i87.Key? key,
    required _i95.OcGallery gallery,
    required String start,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.mediaViewerView,
      arguments: MediaViewerViewArguments(
        key: key,
        gallery: gallery,
        start: start,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToStoryViewerView({
    _i87.Key? key,
    required List<String> people,
    int start = 0,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.storyViewerView,
      arguments: StoryViewerViewArguments(
        key: key,
        people: people,
        start: start,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToStoryPostView({
    _i87.Key? key,
    _i96.OcStoryStart start = _i96.OcStoryStart.text,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.storyPostView,
      arguments: StoryPostViewArguments(key: key, start: start),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToStoryViewersView({
    _i87.Key? key,
    required String storyId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.storyViewersView,
      arguments: StoryViewersViewArguments(key: key, storyId: storyId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToStoryPeopleView({
    _i87.Key? key,
    required String title,
    List<String> selected = const [],
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.storyPeopleView,
      arguments: StoryPeopleViewArguments(
        key: key,
        title: title,
        selected: selected,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToStoryPrivacyView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.storyPrivacyView,
      arguments: StoryPrivacyViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToNewCallView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.newCallView,
      arguments: NewCallViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToCallAddView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.callAddView,
      arguments: CallAddViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToNewChatView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.newChatView,
      arguments: NewChatViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToFindGroupsView({
    _i87.Key? key,
    bool channels = true,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.findGroupsView,
      arguments: FindGroupsViewArguments(key: key, channels: channels),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToGroupCallView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.groupCallView,
      arguments: GroupCallViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToCallView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.callView,
      arguments: CallViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPersonView({
    _i87.Key? key,
    required String uid,
    String? room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.personView,
      arguments: PersonViewArguments(key: key, uid: uid, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToSecurityCodeView({
    _i87.Key? key,
    required String uid,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.securityCodeView,
      arguments: SecurityCodeViewArguments(key: key, uid: uid),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToRequestsView({
    _i87.Key? key,
    bool sent = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.requestsView,
      arguments: RequestsViewArguments(key: key, sent: sent),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToBlockedView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.blockedView,
      arguments: BlockedViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToGroupInfoView({
    _i87.Key? key,
    required String groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.groupInfoView,
      arguments: GroupInfoViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToJoinQuestionsView({
    _i87.Key? key,
    required String groupId,
    bool edit = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.joinQuestionsView,
      arguments: JoinQuestionsViewArguments(
        key: key,
        groupId: groupId,
        edit: edit,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToNewGroupView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.newGroupView,
      arguments: NewGroupViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToGroupFormView({
    _i87.Key? key,
    String? groupId,
    List<String> people = const [],
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.groupFormView,
      arguments: GroupFormViewArguments(
        key: key,
        groupId: groupId,
        people: people,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToChannelFormView({
    _i87.Key? key,
    String? groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.channelFormView,
      arguments: ChannelFormViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToRoomMembersView({
    _i87.Key? key,
    required String groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.roomMembersView,
      arguments: RoomMembersViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToInvitePeopleView({
    _i87.Key? key,
    required String groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.invitePeopleView,
      arguments: InvitePeopleViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToInviteLinkView({
    _i87.Key? key,
    required String groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.inviteLinkView,
      arguments: InviteLinkViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToJoinLinkView({
    _i87.Key? key,
    required String token,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.joinLinkView,
      arguments: JoinLinkViewArguments(key: key, token: token),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToRemoveRoomView({
    _i87.Key? key,
    required String groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.removeRoomView,
      arguments: RemoveRoomViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToAccountView({
    _i87.Key? key,
    bool embedded = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.accountView,
      arguments: AccountViewArguments(key: key, embedded: embedded),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToEditProfileView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.editProfileView,
      arguments: EditProfileViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToWhoCanMessageView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.whoCanMessageView,
      arguments: WhoCanMessageViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToLastSeenView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.lastSeenView,
      arguments: LastSeenViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToTimerView({
    _i87.Key? key,
    required String room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.timerView,
      arguments: TimerViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToOnceViewerView({
    _i87.Key? key,
    required _i88.ApiMessage message,
    required String title,
    required String subtitle,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.onceViewerView,
      arguments: OnceViewerViewArguments(
        key: key,
        message: message,
        title: title,
        subtitle: subtitle,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToAppLockView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.appLockView,
      arguments: AppLockViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToNotificationSettingsView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.notificationSettingsView,
      arguments: NotificationSettingsViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToAppearanceView({
    _i87.Key? key,
    bool chats = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.appearanceView,
      arguments: AppearanceViewArguments(key: key, chats: chats),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToLanguageView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.languageView,
      arguments: LanguageViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToVoiceLangView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.voiceLangView,
      arguments: VoiceLangViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToTranslateLangView({
    _i87.Key? key,
    required String room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.translateLangView,
      arguments: TranslateLangViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToWallpaperView({
    _i87.Key? key,
    String? room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.wallpaperView,
      arguments: WallpaperViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToArchivedView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.archivedView,
      arguments: ArchivedViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToDeleteAccountView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.deleteAccountView,
      arguments: DeleteAccountViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToTakeBreakView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.takeBreakView,
      arguments: TakeBreakViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToMatchStatsView({
    _i87.Key? key,
    required String matchId,
    _i88.ApiMatch? match,
    bool fromRoom = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.matchStatsView,
      arguments: MatchStatsViewArguments(
        key: key,
        matchId: matchId,
        match: match,
        fromRoom: fromRoom,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToFoundationsView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.foundationsView,
      arguments: FoundationsViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithStartupView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.startupView,
      arguments: StartupViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithChatUnavailableView({
    _i87.Key? key,
    required bool offline,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.chatUnavailableView,
      arguments: ChatUnavailableViewArguments(key: key, offline: offline),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithWelcomeView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.welcomeView,
      arguments: WelcomeViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithSignInView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.signInView,
      arguments: SignInViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithSignInCodeView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.signInCodeView,
      arguments: SignInCodeViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithSignInPasswordView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.signInPasswordView,
      arguments: SignInPasswordViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithSignInDevicesView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.signInDevicesView,
      arguments: SignInDevicesViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithLinkWaitingView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.linkWaitingView,
      arguments: LinkWaitingViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithLinkApproveView({
    _i87.Key? key,
    required String id,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.linkApproveView,
      arguments: LinkApproveViewArguments(key: key, id: id),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithSignUpView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.signUpView,
      arguments: SignUpViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithTermsView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.termsView,
      arguments: TermsViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithChatListView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.chatListView,
      arguments: ChatListViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithSearchView({
    _i87.Key? key,
    bool people = false,
    String text = '',
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.searchView,
      arguments: SearchViewArguments(key: key, people: people, text: text),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithConversationView({
    _i87.Key? key,
    required String roomId,
    int? fromMinute,
    String? searchFor,
    String? atMessage,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.conversationView,
      arguments: ConversationViewArguments(
        key: key,
        roomId: roomId,
        fromMinute: fromMinute,
        searchFor: searchFor,
        atMessage: atMessage,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithMessageInfoView({
    _i87.Key? key,
    required String roomId,
    required String messageId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.messageInfoView,
      arguments: MessageInfoViewArguments(
        key: key,
        roomId: roomId,
        messageId: messageId,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithForwardView({
    _i87.Key? key,
    required List<_i88.ApiMessage> messages,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.forwardView,
      arguments: ForwardViewArguments(key: key, messages: messages),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithShareView({
    _i87.Key? key,
    required ({int files, String id, String text}) shared,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.shareView,
      arguments: ShareViewArguments(key: key, shared: shared),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithReportView({
    _i87.Key? key,
    required String roomId,
    required String messageId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.reportView,
      arguments: ReportViewArguments(
        key: key,
        roomId: roomId,
        messageId: messageId,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithCatchUpView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.catchUpView,
      arguments: CatchUpViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithSavedView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.savedView,
      arguments: SavedViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPredictionsView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.predictionsView,
      arguments: PredictionsViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPickTeamsView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.pickTeamsView,
      arguments: PickTeamsViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPermissionView({
    _i87.Key? key,
    required _i89.OcPermission kind,
    bool denied = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.permissionView,
      arguments: PermissionViewArguments(key: key, kind: kind, denied: denied),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithUpdateRequiredView({
    _i87.Key? key,
    required String current,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.updateRequiredView,
      arguments: UpdateRequiredViewArguments(key: key, current: current),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithDataStorageView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.dataStorageView,
      arguments: DataStorageViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithRoomSpaceView({
    _i87.Key? key,
    required String room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.roomSpaceView,
      arguments: RoomSpaceViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithSecurityView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.securityView,
      arguments: SecurityViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithTwoStepView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.twoStepView,
      arguments: TwoStepViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithBackupView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.backupView,
      arguments: BackupViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithBackupPasswordView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.backupPasswordView,
      arguments: BackupPasswordViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithRestoreBackupView({
    _i87.Key? key,
    bool start = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.restoreBackupView,
      arguments: RestoreBackupViewArguments(key: key, start: start),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPollNewView({
    _i87.Key? key,
    required String room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.pollNewView,
      arguments: PollNewViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPollVotesView({
    _i87.Key? key,
    required String messageId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.pollVotesView,
      arguments: PollVotesViewArguments(key: key, messageId: messageId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPlaceSendView({
    _i87.Key? key,
    required String room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.placeSendView,
      arguments: PlaceSendViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPlaceViewView({
    _i87.Key? key,
    required _i90.OcPlace place,
    required String from,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.placeViewView,
      arguments: PlaceViewViewArguments(key: key, place: place, from: from),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithContactPickView({
    _i87.Key? key,
    required String room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.contactPickView,
      arguments: ContactPickViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPhotoEditorView({
    _i87.Key? key,
    required _i91.OcPickedPhoto photo,
    _i92.Image? image,
    String caption = '',
    bool canOnce = false,
    String to = '',
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.photoEditorView,
      arguments: PhotoEditorViewArguments(
        key: key,
        photo: photo,
        image: image,
        caption: caption,
        canOnce: canOnce,
        to: to,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithSendPreviewView({
    _i87.Key? key,
    String? video,
    _i91.OcVideoLook? look,
    _i91.OcPickedDoc? document,
    String caption = '',
    String to = '',
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.sendPreviewView,
      arguments: SendPreviewViewArguments(
        key: key,
        video: video,
        look: look,
        document: document,
        caption: caption,
        to: to,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPhotoCropView({
    _i87.Key? key,
    required _i92.Image image,
    required _i93.OcCrop crop,
    bool square = false,
    _i94.OcEditBoard? board,
    _i92.Rect? room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.photoCropView,
      arguments: PhotoCropViewArguments(
        key: key,
        image: image,
        crop: crop,
        square: square,
        board: board,
        room: room,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithMediaViewerView({
    _i87.Key? key,
    required _i95.OcGallery gallery,
    required String start,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.mediaViewerView,
      arguments: MediaViewerViewArguments(
        key: key,
        gallery: gallery,
        start: start,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithStoryViewerView({
    _i87.Key? key,
    required List<String> people,
    int start = 0,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.storyViewerView,
      arguments: StoryViewerViewArguments(
        key: key,
        people: people,
        start: start,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithStoryPostView({
    _i87.Key? key,
    _i96.OcStoryStart start = _i96.OcStoryStart.text,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.storyPostView,
      arguments: StoryPostViewArguments(key: key, start: start),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithStoryViewersView({
    _i87.Key? key,
    required String storyId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.storyViewersView,
      arguments: StoryViewersViewArguments(key: key, storyId: storyId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithStoryPeopleView({
    _i87.Key? key,
    required String title,
    List<String> selected = const [],
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.storyPeopleView,
      arguments: StoryPeopleViewArguments(
        key: key,
        title: title,
        selected: selected,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithStoryPrivacyView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.storyPrivacyView,
      arguments: StoryPrivacyViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithNewCallView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.newCallView,
      arguments: NewCallViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithCallAddView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.callAddView,
      arguments: CallAddViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithNewChatView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.newChatView,
      arguments: NewChatViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithFindGroupsView({
    _i87.Key? key,
    bool channels = true,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.findGroupsView,
      arguments: FindGroupsViewArguments(key: key, channels: channels),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithGroupCallView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.groupCallView,
      arguments: GroupCallViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithCallView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.callView,
      arguments: CallViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPersonView({
    _i87.Key? key,
    required String uid,
    String? room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.personView,
      arguments: PersonViewArguments(key: key, uid: uid, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithSecurityCodeView({
    _i87.Key? key,
    required String uid,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.securityCodeView,
      arguments: SecurityCodeViewArguments(key: key, uid: uid),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithRequestsView({
    _i87.Key? key,
    bool sent = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.requestsView,
      arguments: RequestsViewArguments(key: key, sent: sent),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithBlockedView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.blockedView,
      arguments: BlockedViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithGroupInfoView({
    _i87.Key? key,
    required String groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.groupInfoView,
      arguments: GroupInfoViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithJoinQuestionsView({
    _i87.Key? key,
    required String groupId,
    bool edit = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.joinQuestionsView,
      arguments: JoinQuestionsViewArguments(
        key: key,
        groupId: groupId,
        edit: edit,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithNewGroupView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.newGroupView,
      arguments: NewGroupViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithGroupFormView({
    _i87.Key? key,
    String? groupId,
    List<String> people = const [],
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.groupFormView,
      arguments: GroupFormViewArguments(
        key: key,
        groupId: groupId,
        people: people,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithChannelFormView({
    _i87.Key? key,
    String? groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.channelFormView,
      arguments: ChannelFormViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithRoomMembersView({
    _i87.Key? key,
    required String groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.roomMembersView,
      arguments: RoomMembersViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithInvitePeopleView({
    _i87.Key? key,
    required String groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.invitePeopleView,
      arguments: InvitePeopleViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithInviteLinkView({
    _i87.Key? key,
    required String groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.inviteLinkView,
      arguments: InviteLinkViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithJoinLinkView({
    _i87.Key? key,
    required String token,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.joinLinkView,
      arguments: JoinLinkViewArguments(key: key, token: token),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithRemoveRoomView({
    _i87.Key? key,
    required String groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.removeRoomView,
      arguments: RemoveRoomViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithAccountView({
    _i87.Key? key,
    bool embedded = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.accountView,
      arguments: AccountViewArguments(key: key, embedded: embedded),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithEditProfileView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.editProfileView,
      arguments: EditProfileViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithWhoCanMessageView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.whoCanMessageView,
      arguments: WhoCanMessageViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithLastSeenView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.lastSeenView,
      arguments: LastSeenViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithTimerView({
    _i87.Key? key,
    required String room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.timerView,
      arguments: TimerViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithOnceViewerView({
    _i87.Key? key,
    required _i88.ApiMessage message,
    required String title,
    required String subtitle,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.onceViewerView,
      arguments: OnceViewerViewArguments(
        key: key,
        message: message,
        title: title,
        subtitle: subtitle,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithAppLockView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.appLockView,
      arguments: AppLockViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithNotificationSettingsView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.notificationSettingsView,
      arguments: NotificationSettingsViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithAppearanceView({
    _i87.Key? key,
    bool chats = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.appearanceView,
      arguments: AppearanceViewArguments(key: key, chats: chats),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithLanguageView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.languageView,
      arguments: LanguageViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithVoiceLangView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.voiceLangView,
      arguments: VoiceLangViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithTranslateLangView({
    _i87.Key? key,
    required String room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.translateLangView,
      arguments: TranslateLangViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithWallpaperView({
    _i87.Key? key,
    String? room,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.wallpaperView,
      arguments: WallpaperViewArguments(key: key, room: room),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithArchivedView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.archivedView,
      arguments: ArchivedViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithDeleteAccountView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.deleteAccountView,
      arguments: DeleteAccountViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithTakeBreakView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.takeBreakView,
      arguments: TakeBreakViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithMatchStatsView({
    _i87.Key? key,
    required String matchId,
    _i88.ApiMatch? match,
    bool fromRoom = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.matchStatsView,
      arguments: MatchStatsViewArguments(
        key: key,
        matchId: matchId,
        match: match,
        fromRoom: fromRoom,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithFoundationsView({
    _i87.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.foundationsView,
      arguments: FoundationsViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }
}
