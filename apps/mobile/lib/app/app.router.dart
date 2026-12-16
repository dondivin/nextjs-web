// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format width=80

// **************************************************************************
// StackedNavigatorGenerator
// **************************************************************************

// ignore_for_file: no_leading_underscores_for_library_prefixes

import 'dart:ui' as _i57;

import 'package:flutter/material.dart' as _i52;
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart' as _i53;
import 'package:oddsclub/models/photo_edit.dart' as _i58;
import 'package:oddsclub/services/api/generated/api_models.g.dart' as _i54;
import 'package:oddsclub/services/media_service.dart' as _i56;
import 'package:oddsclub/services/permission_service.dart' as _i55;
import 'package:oddsclub/ui/views/account/account_view.dart' as _i41;
import 'package:oddsclub/ui/views/appearance/appearance_view.dart' as _i45;
import 'package:oddsclub/ui/views/archived/archived_view.dart' as _i47;
import 'package:oddsclub/ui/views/blocked/blocked_view.dart' as _i32;
import 'package:oddsclub/ui/views/catch_up/catch_up_view.dart' as _i16;
import 'package:oddsclub/ui/views/chat_list/chat_list_view.dart' as _i10;
import 'package:oddsclub/ui/views/chat_unavailable/chat_unavailable_view.dart'
    as _i3;
import 'package:oddsclub/ui/views/conversation/conversation_view.dart' as _i12;
import 'package:oddsclub/ui/views/data_storage/data_storage_view.dart' as _i22;
import 'package:oddsclub/ui/views/delete_account/delete_account_view.dart'
    as _i48;
import 'package:oddsclub/ui/views/edit_profile/edit_profile_view.dart' as _i42;
import 'package:oddsclub/ui/views/forward/forward_view.dart' as _i14;
import 'package:oddsclub/ui/views/foundations/foundations_view.dart' as _i51;
import 'package:oddsclub/ui/views/group_info/group_info_view.dart' as _i33;
import 'package:oddsclub/ui/views/house_rules/house_rules_view.dart' as _i9;
import 'package:oddsclub/ui/views/invite_link/invite_link_view.dart' as _i38;
import 'package:oddsclub/ui/views/invite_people/invite_people_view.dart'
    as _i37;
import 'package:oddsclub/ui/views/join_link/join_link_view.dart' as _i39;
import 'package:oddsclub/ui/views/join_questions/join_questions_view.dart'
    as _i34;
import 'package:oddsclub/ui/views/language/language_view.dart' as _i46;
import 'package:oddsclub/ui/views/match_stats/match_stats_view.dart' as _i50;
import 'package:oddsclub/ui/views/message_info/message_info_view.dart' as _i13;
import 'package:oddsclub/ui/views/notification_settings/notification_settings_view.dart'
    as _i44;
import 'package:oddsclub/ui/views/permission/permission_view.dart' as _i20;
import 'package:oddsclub/ui/views/person/person_view.dart' as _i29;
import 'package:oddsclub/ui/views/photo_crop/photo_crop_view.dart' as _i26;
import 'package:oddsclub/ui/views/photo_editor/photo_editor_view.dart' as _i25;
import 'package:oddsclub/ui/views/pick_teams/pick_teams_view.dart' as _i19;
import 'package:oddsclub/ui/views/picture_viewer/picture_viewer_view.dart'
    as _i27;
import 'package:oddsclub/ui/views/predictions/predictions_view.dart' as _i18;
import 'package:oddsclub/ui/views/remove_room/remove_room_view.dart' as _i40;
import 'package:oddsclub/ui/views/report/report_view.dart' as _i15;
import 'package:oddsclub/ui/views/requests/requests_view.dart' as _i31;
import 'package:oddsclub/ui/views/room_form/room_form_view.dart' as _i35;
import 'package:oddsclub/ui/views/room_members/room_members_view.dart' as _i36;
import 'package:oddsclub/ui/views/saved/saved_view.dart' as _i17;
import 'package:oddsclub/ui/views/search/search_view.dart' as _i11;
import 'package:oddsclub/ui/views/security/security_view.dart' as _i23;
import 'package:oddsclub/ui/views/security_code/security_code_view.dart'
    as _i30;
import 'package:oddsclub/ui/views/sign_in/sign_in_view.dart' as _i5;
import 'package:oddsclub/ui/views/sign_in_code/sign_in_code_view.dart' as _i6;
import 'package:oddsclub/ui/views/sign_in_password/sign_in_password_view.dart'
    as _i7;
import 'package:oddsclub/ui/views/sign_up/sign_up_view.dart' as _i8;
import 'package:oddsclub/ui/views/startup/startup_view.dart' as _i2;
import 'package:oddsclub/ui/views/take_break/take_break_view.dart' as _i49;
import 'package:oddsclub/ui/views/two_step/two_step_view.dart' as _i24;
import 'package:oddsclub/ui/views/update_required/update_required_view.dart'
    as _i21;
import 'package:oddsclub/ui/views/video_player/video_player_view.dart' as _i28;
import 'package:oddsclub/ui/views/welcome/welcome_view.dart' as _i4;
import 'package:oddsclub/ui/views/who_can_message/who_can_message_view.dart'
    as _i43;
import 'package:stacked/stacked.dart' as _i1;
import 'package:stacked_services/stacked_services.dart' as _i59;

class Routes {
  static const startupView = '/';

  static const chatUnavailableView = '/chat-unavailable-view';

  static const welcomeView = '/welcome-view';

  static const signInView = '/sign-in-view';

  static const signInCodeView = '/sign-in-code-view';

  static const signInPasswordView = '/sign-in-password-view';

  static const signUpView = '/sign-up-view';

  static const houseRulesView = '/house-rules-view';

  static const chatListView = '/chat-list-view';

  static const searchView = '/search-view';

  static const conversationView = '/conversation-view';

  static const messageInfoView = '/message-info-view';

  static const forwardView = '/forward-view';

  static const reportView = '/report-view';

  static const catchUpView = '/catch-up-view';

  static const savedView = '/saved-view';

  static const predictionsView = '/predictions-view';

  static const pickTeamsView = '/pick-teams-view';

  static const permissionView = '/permission-view';

  static const updateRequiredView = '/update-required-view';

  static const dataStorageView = '/data-storage-view';

  static const securityView = '/security-view';

  static const twoStepView = '/two-step-view';

  static const photoEditorView = '/photo-editor-view';

  static const photoCropView = '/photo-crop-view';

  static const pictureViewerView = '/picture-viewer-view';

  static const videoPlayerView = '/video-player-view';

  static const personView = '/person-view';

  static const securityCodeView = '/security-code-view';

  static const requestsView = '/requests-view';

  static const blockedView = '/blocked-view';

  static const groupInfoView = '/group-info-view';

  static const joinQuestionsView = '/join-questions-view';

  static const roomFormView = '/room-form-view';

  static const roomMembersView = '/room-members-view';

  static const invitePeopleView = '/invite-people-view';

  static const inviteLinkView = '/invite-link-view';

  static const joinLinkView = '/join-link-view';

  static const removeRoomView = '/remove-room-view';

  static const accountView = '/account-view';

  static const editProfileView = '/edit-profile-view';

  static const whoCanMessageView = '/who-can-message-view';

  static const notificationSettingsView = '/notification-settings-view';

  static const appearanceView = '/appearance-view';

  static const languageView = '/language-view';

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
    signUpView,
    houseRulesView,
    chatListView,
    searchView,
    conversationView,
    messageInfoView,
    forwardView,
    reportView,
    catchUpView,
    savedView,
    predictionsView,
    pickTeamsView,
    permissionView,
    updateRequiredView,
    dataStorageView,
    securityView,
    twoStepView,
    photoEditorView,
    photoCropView,
    pictureViewerView,
    videoPlayerView,
    personView,
    securityCodeView,
    requestsView,
    blockedView,
    groupInfoView,
    joinQuestionsView,
    roomFormView,
    roomMembersView,
    invitePeopleView,
    inviteLinkView,
    joinLinkView,
    removeRoomView,
    accountView,
    editProfileView,
    whoCanMessageView,
    notificationSettingsView,
    appearanceView,
    languageView,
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
    _i1.RouteDef(Routes.signUpView, page: _i8.SignUpView),
    _i1.RouteDef(Routes.houseRulesView, page: _i9.HouseRulesView),
    _i1.RouteDef(Routes.chatListView, page: _i10.ChatListView),
    _i1.RouteDef(Routes.searchView, page: _i11.SearchView),
    _i1.RouteDef(Routes.conversationView, page: _i12.ConversationView),
    _i1.RouteDef(Routes.messageInfoView, page: _i13.MessageInfoView),
    _i1.RouteDef(Routes.forwardView, page: _i14.ForwardView),
    _i1.RouteDef(Routes.reportView, page: _i15.ReportView),
    _i1.RouteDef(Routes.catchUpView, page: _i16.CatchUpView),
    _i1.RouteDef(Routes.savedView, page: _i17.SavedView),
    _i1.RouteDef(Routes.predictionsView, page: _i18.PredictionsView),
    _i1.RouteDef(Routes.pickTeamsView, page: _i19.PickTeamsView),
    _i1.RouteDef(Routes.permissionView, page: _i20.PermissionView),
    _i1.RouteDef(Routes.updateRequiredView, page: _i21.UpdateRequiredView),
    _i1.RouteDef(Routes.dataStorageView, page: _i22.DataStorageView),
    _i1.RouteDef(Routes.securityView, page: _i23.SecurityView),
    _i1.RouteDef(Routes.twoStepView, page: _i24.TwoStepView),
    _i1.RouteDef(Routes.photoEditorView, page: _i25.PhotoEditorView),
    _i1.RouteDef(Routes.photoCropView, page: _i26.PhotoCropView),
    _i1.RouteDef(Routes.pictureViewerView, page: _i27.PictureViewerView),
    _i1.RouteDef(Routes.videoPlayerView, page: _i28.VideoPlayerView),
    _i1.RouteDef(Routes.personView, page: _i29.PersonView),
    _i1.RouteDef(Routes.securityCodeView, page: _i30.SecurityCodeView),
    _i1.RouteDef(Routes.requestsView, page: _i31.RequestsView),
    _i1.RouteDef(Routes.blockedView, page: _i32.BlockedView),
    _i1.RouteDef(Routes.groupInfoView, page: _i33.GroupInfoView),
    _i1.RouteDef(Routes.joinQuestionsView, page: _i34.JoinQuestionsView),
    _i1.RouteDef(Routes.roomFormView, page: _i35.RoomFormView),
    _i1.RouteDef(Routes.roomMembersView, page: _i36.RoomMembersView),
    _i1.RouteDef(Routes.invitePeopleView, page: _i37.InvitePeopleView),
    _i1.RouteDef(Routes.inviteLinkView, page: _i38.InviteLinkView),
    _i1.RouteDef(Routes.joinLinkView, page: _i39.JoinLinkView),
    _i1.RouteDef(Routes.removeRoomView, page: _i40.RemoveRoomView),
    _i1.RouteDef(Routes.accountView, page: _i41.AccountView),
    _i1.RouteDef(Routes.editProfileView, page: _i42.EditProfileView),
    _i1.RouteDef(Routes.whoCanMessageView, page: _i43.WhoCanMessageView),
    _i1.RouteDef(
      Routes.notificationSettingsView,
      page: _i44.NotificationSettingsView,
    ),
    _i1.RouteDef(Routes.appearanceView, page: _i45.AppearanceView),
    _i1.RouteDef(Routes.languageView, page: _i46.LanguageView),
    _i1.RouteDef(Routes.archivedView, page: _i47.ArchivedView),
    _i1.RouteDef(Routes.deleteAccountView, page: _i48.DeleteAccountView),
    _i1.RouteDef(Routes.takeBreakView, page: _i49.TakeBreakView),
    _i1.RouteDef(Routes.matchStatsView, page: _i50.MatchStatsView),
    _i1.RouteDef(Routes.foundationsView, page: _i51.FoundationsView),
  ];

  final _pagesMap = <Type, _i1.StackedRouteFactory>{
    _i2.StartupView: (data) {
      final args = data.getArgs<StartupViewArguments>(
        orElse: () => const StartupViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i2.StartupView(key: args.key),
        settings: data,
      );
    },
    _i3.ChatUnavailableView: (data) {
      final args = data.getArgs<ChatUnavailableViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i3.ChatUnavailableView(key: args.key, offline: args.offline),
        settings: data,
      );
    },
    _i4.WelcomeView: (data) {
      final args = data.getArgs<WelcomeViewArguments>(
        orElse: () => const WelcomeViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i4.WelcomeView(key: args.key),
        settings: data,
      );
    },
    _i5.SignInView: (data) {
      final args = data.getArgs<SignInViewArguments>(
        orElse: () => const SignInViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i5.SignInView(key: args.key),
        settings: data,
      );
    },
    _i6.SignInCodeView: (data) {
      final args = data.getArgs<SignInCodeViewArguments>(
        orElse: () => const SignInCodeViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i6.SignInCodeView(key: args.key),
        settings: data,
      );
    },
    _i7.SignInPasswordView: (data) {
      final args = data.getArgs<SignInPasswordViewArguments>(
        orElse: () => const SignInPasswordViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i7.SignInPasswordView(key: args.key),
        settings: data,
      );
    },
    _i8.SignUpView: (data) {
      final args = data.getArgs<SignUpViewArguments>(
        orElse: () => const SignUpViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i8.SignUpView(key: args.key),
        settings: data,
      );
    },
    _i9.HouseRulesView: (data) {
      final args = data.getArgs<HouseRulesViewArguments>(
        orElse: () => const HouseRulesViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i9.HouseRulesView(key: args.key, accept: args.accept),
        settings: data,
      );
    },
    _i10.ChatListView: (data) {
      final args = data.getArgs<ChatListViewArguments>(
        orElse: () => const ChatListViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i10.ChatListView(key: args.key),
        settings: data,
      );
    },
    _i11.SearchView: (data) {
      final args = data.getArgs<SearchViewArguments>(
        orElse: () => const SearchViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i11.SearchView(key: args.key),
        settings: data,
      );
    },
    _i12.ConversationView: (data) {
      final args = data.getArgs<ConversationViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i12.ConversationView(
          key: args.key,
          roomId: args.roomId,
          fromMinute: args.fromMinute,
        ),
        settings: data,
      );
    },
    _i13.MessageInfoView: (data) {
      final args = data.getArgs<MessageInfoViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i13.MessageInfoView(
          key: args.key,
          roomId: args.roomId,
          messageId: args.messageId,
        ),
        settings: data,
      );
    },
    _i14.ForwardView: (data) {
      final args = data.getArgs<ForwardViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i14.ForwardView(key: args.key, message: args.message),
        settings: data,
      );
    },
    _i15.ReportView: (data) {
      final args = data.getArgs<ReportViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i15.ReportView(
          key: args.key,
          roomId: args.roomId,
          messageId: args.messageId,
        ),
        settings: data,
      );
    },
    _i16.CatchUpView: (data) {
      final args = data.getArgs<CatchUpViewArguments>(
        orElse: () => const CatchUpViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i16.CatchUpView(key: args.key),
        settings: data,
      );
    },
    _i17.SavedView: (data) {
      final args = data.getArgs<SavedViewArguments>(
        orElse: () => const SavedViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i17.SavedView(key: args.key),
        settings: data,
      );
    },
    _i18.PredictionsView: (data) {
      final args = data.getArgs<PredictionsViewArguments>(
        orElse: () => const PredictionsViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i18.PredictionsView(key: args.key),
        settings: data,
      );
    },
    _i19.PickTeamsView: (data) {
      final args = data.getArgs<PickTeamsViewArguments>(
        orElse: () => const PickTeamsViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i19.PickTeamsView(key: args.key),
        settings: data,
      );
    },
    _i20.PermissionView: (data) {
      final args = data.getArgs<PermissionViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i20.PermissionView(
          key: args.key,
          kind: args.kind,
          denied: args.denied,
        ),
        settings: data,
      );
    },
    _i21.UpdateRequiredView: (data) {
      final args = data.getArgs<UpdateRequiredViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i21.UpdateRequiredView(key: args.key, current: args.current),
        settings: data,
      );
    },
    _i22.DataStorageView: (data) {
      final args = data.getArgs<DataStorageViewArguments>(
        orElse: () => const DataStorageViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i22.DataStorageView(key: args.key),
        settings: data,
      );
    },
    _i23.SecurityView: (data) {
      final args = data.getArgs<SecurityViewArguments>(
        orElse: () => const SecurityViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i23.SecurityView(key: args.key),
        settings: data,
      );
    },
    _i24.TwoStepView: (data) {
      final args = data.getArgs<TwoStepViewArguments>(
        orElse: () => const TwoStepViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i24.TwoStepView(key: args.key),
        settings: data,
      );
    },
    _i25.PhotoEditorView: (data) {
      final args = data.getArgs<PhotoEditorViewArguments>(nullOk: false);
      return _i52.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i25.PhotoEditorView(
              key: args.key,
              photo: args.photo,
              caption: args.caption,
            ),
        settings: data,
        transitionsBuilder:
            data.transition ?? _i1.TransitionsBuilders.slideBottom,
      );
    },
    _i26.PhotoCropView: (data) {
      final args = data.getArgs<PhotoCropViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i26.PhotoCropView(
          key: args.key,
          image: args.image,
          crop: args.crop,
        ),
        settings: data,
      );
    },
    _i27.PictureViewerView: (data) {
      final args = data.getArgs<PictureViewerViewArguments>(nullOk: false);
      return _i52.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i27.PictureViewerView(
              key: args.key,
              url: args.url,
              thumb: args.thumb,
              title: args.title,
              subtitle: args.subtitle,
              caption: args.caption,
              heroTag: args.heroTag,
              saveLabel: args.saveLabel,
              savedLabel: args.savedLabel,
              saveFailedLabel: args.saveFailedLabel,
            ),
        settings: data,
        opaque: false,
        transitionsBuilder: data.transition ?? _i1.TransitionsBuilders.fadeIn,
      );
    },
    _i28.VideoPlayerView: (data) {
      final args = data.getArgs<VideoPlayerViewArguments>(nullOk: false);
      return _i52.PageRouteBuilder<dynamic>(
        pageBuilder: (context, animation, secondaryAnimation) =>
            _i28.VideoPlayerView(
              key: args.key,
              path: args.path,
              title: args.title,
              subtitle: args.subtitle,
              saveLabel: args.saveLabel,
              savedLabel: args.savedLabel,
              saveFailedLabel: args.saveFailedLabel,
            ),
        settings: data,
        transitionsBuilder: data.transition ?? _i1.TransitionsBuilders.fadeIn,
      );
    },
    _i29.PersonView: (data) {
      final args = data.getArgs<PersonViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i29.PersonView(key: args.key, uid: args.uid),
        settings: data,
      );
    },
    _i30.SecurityCodeView: (data) {
      final args = data.getArgs<SecurityCodeViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i30.SecurityCodeView(key: args.key, uid: args.uid),
        settings: data,
      );
    },
    _i31.RequestsView: (data) {
      final args = data.getArgs<RequestsViewArguments>(
        orElse: () => const RequestsViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i31.RequestsView(key: args.key, sent: args.sent),
        settings: data,
      );
    },
    _i32.BlockedView: (data) {
      final args = data.getArgs<BlockedViewArguments>(
        orElse: () => const BlockedViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i32.BlockedView(key: args.key),
        settings: data,
      );
    },
    _i33.GroupInfoView: (data) {
      final args = data.getArgs<GroupInfoViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i33.GroupInfoView(key: args.key, groupId: args.groupId),
        settings: data,
      );
    },
    _i34.JoinQuestionsView: (data) {
      final args = data.getArgs<JoinQuestionsViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i34.JoinQuestionsView(
          key: args.key,
          groupId: args.groupId,
          edit: args.edit,
        ),
        settings: data,
      );
    },
    _i35.RoomFormView: (data) {
      final args = data.getArgs<RoomFormViewArguments>(
        orElse: () => const RoomFormViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i35.RoomFormView(key: args.key, groupId: args.groupId),
        settings: data,
      );
    },
    _i36.RoomMembersView: (data) {
      final args = data.getArgs<RoomMembersViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i36.RoomMembersView(key: args.key, groupId: args.groupId),
        settings: data,
      );
    },
    _i37.InvitePeopleView: (data) {
      final args = data.getArgs<InvitePeopleViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i37.InvitePeopleView(key: args.key, groupId: args.groupId),
        settings: data,
      );
    },
    _i38.InviteLinkView: (data) {
      final args = data.getArgs<InviteLinkViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i38.InviteLinkView(key: args.key, groupId: args.groupId),
        settings: data,
      );
    },
    _i39.JoinLinkView: (data) {
      final args = data.getArgs<JoinLinkViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i39.JoinLinkView(key: args.key, token: args.token),
        settings: data,
      );
    },
    _i40.RemoveRoomView: (data) {
      final args = data.getArgs<RemoveRoomViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i40.RemoveRoomView(key: args.key, groupId: args.groupId),
        settings: data,
      );
    },
    _i41.AccountView: (data) {
      final args = data.getArgs<AccountViewArguments>(
        orElse: () => const AccountViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i41.AccountView(key: args.key),
        settings: data,
      );
    },
    _i42.EditProfileView: (data) {
      final args = data.getArgs<EditProfileViewArguments>(
        orElse: () => const EditProfileViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i42.EditProfileView(key: args.key),
        settings: data,
      );
    },
    _i43.WhoCanMessageView: (data) {
      final args = data.getArgs<WhoCanMessageViewArguments>(
        orElse: () => const WhoCanMessageViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i43.WhoCanMessageView(key: args.key),
        settings: data,
      );
    },
    _i44.NotificationSettingsView: (data) {
      final args = data.getArgs<NotificationSettingsViewArguments>(
        orElse: () => const NotificationSettingsViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i44.NotificationSettingsView(key: args.key),
        settings: data,
      );
    },
    _i45.AppearanceView: (data) {
      final args = data.getArgs<AppearanceViewArguments>(
        orElse: () => const AppearanceViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) =>
            _i45.AppearanceView(key: args.key, step: args.step),
        settings: data,
      );
    },
    _i46.LanguageView: (data) {
      final args = data.getArgs<LanguageViewArguments>(
        orElse: () => const LanguageViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i46.LanguageView(key: args.key),
        settings: data,
      );
    },
    _i47.ArchivedView: (data) {
      final args = data.getArgs<ArchivedViewArguments>(
        orElse: () => const ArchivedViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i47.ArchivedView(key: args.key),
        settings: data,
      );
    },
    _i48.DeleteAccountView: (data) {
      final args = data.getArgs<DeleteAccountViewArguments>(
        orElse: () => const DeleteAccountViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i48.DeleteAccountView(key: args.key),
        settings: data,
      );
    },
    _i49.TakeBreakView: (data) {
      final args = data.getArgs<TakeBreakViewArguments>(
        orElse: () => const TakeBreakViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i49.TakeBreakView(key: args.key),
        settings: data,
      );
    },
    _i50.MatchStatsView: (data) {
      final args = data.getArgs<MatchStatsViewArguments>(nullOk: false);
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i50.MatchStatsView(
          key: args.key,
          matchId: args.matchId,
          match: args.match,
          fromRoom: args.fromRoom,
        ),
        settings: data,
      );
    },
    _i51.FoundationsView: (data) {
      final args = data.getArgs<FoundationsViewArguments>(
        orElse: () => const FoundationsViewArguments(),
      );
      return _i52.MaterialPageRoute<dynamic>(
        builder: (context) => _i51.FoundationsView(key: args.key),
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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

class SignUpViewArguments {
  const SignUpViewArguments({this.key});

  final _i53.Key? key;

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

class HouseRulesViewArguments {
  const HouseRulesViewArguments({this.key, this.accept = false});

  final _i53.Key? key;

  final bool accept;

  @override
  String toString() {
    return '{"key": "$key", "accept": "$accept"}';
  }

  @override
  bool operator ==(covariant HouseRulesViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.accept == accept;
  }

  @override
  int get hashCode {
    return key.hashCode ^ accept.hashCode;
  }
}

class ChatListViewArguments {
  const ChatListViewArguments({this.key});

  final _i53.Key? key;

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
  const SearchViewArguments({this.key});

  final _i53.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant SearchViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class ConversationViewArguments {
  const ConversationViewArguments({
    this.key,
    required this.roomId,
    this.fromMinute,
  });

  final _i53.Key? key;

  final String roomId;

  final int? fromMinute;

  @override
  String toString() {
    return '{"key": "$key", "roomId": "$roomId", "fromMinute": "$fromMinute"}';
  }

  @override
  bool operator ==(covariant ConversationViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.roomId == roomId &&
        other.fromMinute == fromMinute;
  }

  @override
  int get hashCode {
    return key.hashCode ^ roomId.hashCode ^ fromMinute.hashCode;
  }
}

class MessageInfoViewArguments {
  const MessageInfoViewArguments({
    this.key,
    required this.roomId,
    required this.messageId,
  });

  final _i53.Key? key;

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
  const ForwardViewArguments({this.key, required this.message});

  final _i53.Key? key;

  final _i54.ApiMessage message;

  @override
  String toString() {
    return '{"key": "$key", "message": "$message"}';
  }

  @override
  bool operator ==(covariant ForwardViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.message == message;
  }

  @override
  int get hashCode {
    return key.hashCode ^ message.hashCode;
  }
}

class ReportViewArguments {
  const ReportViewArguments({
    this.key,
    required this.roomId,
    required this.messageId,
  });

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

  final _i55.OcPermission kind;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

class SecurityViewArguments {
  const SecurityViewArguments({this.key});

  final _i53.Key? key;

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

  final _i53.Key? key;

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

class PhotoEditorViewArguments {
  const PhotoEditorViewArguments({
    this.key,
    required this.photo,
    this.caption = '',
  });

  final _i53.Key? key;

  final _i56.OcPickedPhoto photo;

  final String caption;

  @override
  String toString() {
    return '{"key": "$key", "photo": "$photo", "caption": "$caption"}';
  }

  @override
  bool operator ==(covariant PhotoEditorViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.photo == photo && other.caption == caption;
  }

  @override
  int get hashCode {
    return key.hashCode ^ photo.hashCode ^ caption.hashCode;
  }
}

class PhotoCropViewArguments {
  const PhotoCropViewArguments({
    this.key,
    required this.image,
    required this.crop,
  });

  final _i53.Key? key;

  final _i57.Image image;

  final _i58.OcCrop crop;

  @override
  String toString() {
    return '{"key": "$key", "image": "$image", "crop": "$crop"}';
  }

  @override
  bool operator ==(covariant PhotoCropViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.image == image && other.crop == crop;
  }

  @override
  int get hashCode {
    return key.hashCode ^ image.hashCode ^ crop.hashCode;
  }
}

class PictureViewerViewArguments {
  const PictureViewerViewArguments({
    this.key,
    required this.url,
    this.thumb,
    this.title,
    this.subtitle,
    this.caption,
    this.heroTag,
    this.saveLabel,
    this.savedLabel,
    this.saveFailedLabel,
  });

  final _i53.Key? key;

  final String url;

  final String? thumb;

  final String? title;

  final String? subtitle;

  final String? caption;

  final String? heroTag;

  final String? saveLabel;

  final String? savedLabel;

  final String? saveFailedLabel;

  @override
  String toString() {
    return '{"key": "$key", "url": "$url", "thumb": "$thumb", "title": "$title", "subtitle": "$subtitle", "caption": "$caption", "heroTag": "$heroTag", "saveLabel": "$saveLabel", "savedLabel": "$savedLabel", "saveFailedLabel": "$saveFailedLabel"}';
  }

  @override
  bool operator ==(covariant PictureViewerViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.url == url &&
        other.thumb == thumb &&
        other.title == title &&
        other.subtitle == subtitle &&
        other.caption == caption &&
        other.heroTag == heroTag &&
        other.saveLabel == saveLabel &&
        other.savedLabel == savedLabel &&
        other.saveFailedLabel == saveFailedLabel;
  }

  @override
  int get hashCode {
    return key.hashCode ^
        url.hashCode ^
        thumb.hashCode ^
        title.hashCode ^
        subtitle.hashCode ^
        caption.hashCode ^
        heroTag.hashCode ^
        saveLabel.hashCode ^
        savedLabel.hashCode ^
        saveFailedLabel.hashCode;
  }
}

class VideoPlayerViewArguments {
  const VideoPlayerViewArguments({
    this.key,
    required this.path,
    this.title,
    this.subtitle,
    this.saveLabel,
    this.savedLabel,
    this.saveFailedLabel,
  });

  final _i53.Key? key;

  final String path;

  final String? title;

  final String? subtitle;

  final String? saveLabel;

  final String? savedLabel;

  final String? saveFailedLabel;

  @override
  String toString() {
    return '{"key": "$key", "path": "$path", "title": "$title", "subtitle": "$subtitle", "saveLabel": "$saveLabel", "savedLabel": "$savedLabel", "saveFailedLabel": "$saveFailedLabel"}';
  }

  @override
  bool operator ==(covariant VideoPlayerViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key &&
        other.path == path &&
        other.title == title &&
        other.subtitle == subtitle &&
        other.saveLabel == saveLabel &&
        other.savedLabel == savedLabel &&
        other.saveFailedLabel == saveFailedLabel;
  }

  @override
  int get hashCode {
    return key.hashCode ^
        path.hashCode ^
        title.hashCode ^
        subtitle.hashCode ^
        saveLabel.hashCode ^
        savedLabel.hashCode ^
        saveFailedLabel.hashCode;
  }
}

class PersonViewArguments {
  const PersonViewArguments({this.key, required this.uid});

  final _i53.Key? key;

  final String uid;

  @override
  String toString() {
    return '{"key": "$key", "uid": "$uid"}';
  }

  @override
  bool operator ==(covariant PersonViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.uid == uid;
  }

  @override
  int get hashCode {
    return key.hashCode ^ uid.hashCode;
  }
}

class SecurityCodeViewArguments {
  const SecurityCodeViewArguments({this.key, required this.uid});

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

class RoomFormViewArguments {
  const RoomFormViewArguments({this.key, this.groupId});

  final _i53.Key? key;

  final String? groupId;

  @override
  String toString() {
    return '{"key": "$key", "groupId": "$groupId"}';
  }

  @override
  bool operator ==(covariant RoomFormViewArguments other) {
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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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
  const AccountViewArguments({this.key});

  final _i53.Key? key;

  @override
  String toString() {
    return '{"key": "$key"}';
  }

  @override
  bool operator ==(covariant AccountViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key;
  }

  @override
  int get hashCode {
    return key.hashCode;
  }
}

class EditProfileViewArguments {
  const EditProfileViewArguments({this.key});

  final _i53.Key? key;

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

  final _i53.Key? key;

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

class NotificationSettingsViewArguments {
  const NotificationSettingsViewArguments({this.key});

  final _i53.Key? key;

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
  const AppearanceViewArguments({this.key, this.step = 1});

  final _i53.Key? key;

  final int step;

  @override
  String toString() {
    return '{"key": "$key", "step": "$step"}';
  }

  @override
  bool operator ==(covariant AppearanceViewArguments other) {
    if (identical(this, other)) return true;
    return other.key == key && other.step == step;
  }

  @override
  int get hashCode {
    return key.hashCode ^ step.hashCode;
  }
}

class LanguageViewArguments {
  const LanguageViewArguments({this.key});

  final _i53.Key? key;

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

class ArchivedViewArguments {
  const ArchivedViewArguments({this.key});

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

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

  final _i53.Key? key;

  final String matchId;

  final _i54.ApiMatch? match;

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

  final _i53.Key? key;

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

extension NavigatorStateExtension on _i59.NavigationService {
  Future<dynamic> navigateToStartupView({
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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

  Future<dynamic> navigateToSignUpView({
    _i53.Key? key,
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

  Future<dynamic> navigateToHouseRulesView({
    _i53.Key? key,
    bool accept = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.houseRulesView,
      arguments: HouseRulesViewArguments(key: key, accept: accept),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToChatListView({
    _i53.Key? key,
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
    _i53.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.searchView,
      arguments: SearchViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToConversationView({
    _i53.Key? key,
    required String roomId,
    int? fromMinute,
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
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToMessageInfoView({
    _i53.Key? key,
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
    _i53.Key? key,
    required _i54.ApiMessage message,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.forwardView,
      arguments: ForwardViewArguments(key: key, message: message),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToReportView({
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
    required _i55.OcPermission kind,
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
    _i53.Key? key,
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
    _i53.Key? key,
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

  Future<dynamic> navigateToSecurityView({
    _i53.Key? key,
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
    _i53.Key? key,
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

  Future<dynamic> navigateToPhotoEditorView({
    _i53.Key? key,
    required _i56.OcPickedPhoto photo,
    String caption = '',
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
        caption: caption,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPhotoCropView({
    _i53.Key? key,
    required _i57.Image image,
    required _i58.OcCrop crop,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.photoCropView,
      arguments: PhotoCropViewArguments(key: key, image: image, crop: crop),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPictureViewerView({
    _i53.Key? key,
    required String url,
    String? thumb,
    String? title,
    String? subtitle,
    String? caption,
    String? heroTag,
    String? saveLabel,
    String? savedLabel,
    String? saveFailedLabel,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.pictureViewerView,
      arguments: PictureViewerViewArguments(
        key: key,
        url: url,
        thumb: thumb,
        title: title,
        subtitle: subtitle,
        caption: caption,
        heroTag: heroTag,
        saveLabel: saveLabel,
        savedLabel: savedLabel,
        saveFailedLabel: saveFailedLabel,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToVideoPlayerView({
    _i53.Key? key,
    required String path,
    String? title,
    String? subtitle,
    String? saveLabel,
    String? savedLabel,
    String? saveFailedLabel,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.videoPlayerView,
      arguments: VideoPlayerViewArguments(
        key: key,
        path: path,
        title: title,
        subtitle: subtitle,
        saveLabel: saveLabel,
        savedLabel: savedLabel,
        saveFailedLabel: saveFailedLabel,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToPersonView({
    _i53.Key? key,
    required String uid,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.personView,
      arguments: PersonViewArguments(key: key, uid: uid),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToSecurityCodeView({
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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

  Future<dynamic> navigateToRoomFormView({
    _i53.Key? key,
    String? groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.roomFormView,
      arguments: RoomFormViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToRoomMembersView({
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.accountView,
      arguments: AccountViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToEditProfileView({
    _i53.Key? key,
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
    _i53.Key? key,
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

  Future<dynamic> navigateToNotificationSettingsView({
    _i53.Key? key,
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
    _i53.Key? key,
    int step = 1,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return navigateTo<dynamic>(
      Routes.appearanceView,
      arguments: AppearanceViewArguments(key: key, step: step),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> navigateToLanguageView({
    _i53.Key? key,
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

  Future<dynamic> navigateToArchivedView({
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
    required String matchId,
    _i54.ApiMatch? match,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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

  Future<dynamic> replaceWithSignUpView({
    _i53.Key? key,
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

  Future<dynamic> replaceWithHouseRulesView({
    _i53.Key? key,
    bool accept = false,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.houseRulesView,
      arguments: HouseRulesViewArguments(key: key, accept: accept),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithChatListView({
    _i53.Key? key,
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
    _i53.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.searchView,
      arguments: SearchViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithConversationView({
    _i53.Key? key,
    required String roomId,
    int? fromMinute,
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
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithMessageInfoView({
    _i53.Key? key,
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
    _i53.Key? key,
    required _i54.ApiMessage message,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.forwardView,
      arguments: ForwardViewArguments(key: key, message: message),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithReportView({
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
    required _i55.OcPermission kind,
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
    _i53.Key? key,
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
    _i53.Key? key,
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

  Future<dynamic> replaceWithSecurityView({
    _i53.Key? key,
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
    _i53.Key? key,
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

  Future<dynamic> replaceWithPhotoEditorView({
    _i53.Key? key,
    required _i56.OcPickedPhoto photo,
    String caption = '',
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
        caption: caption,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPhotoCropView({
    _i53.Key? key,
    required _i57.Image image,
    required _i58.OcCrop crop,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.photoCropView,
      arguments: PhotoCropViewArguments(key: key, image: image, crop: crop),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPictureViewerView({
    _i53.Key? key,
    required String url,
    String? thumb,
    String? title,
    String? subtitle,
    String? caption,
    String? heroTag,
    String? saveLabel,
    String? savedLabel,
    String? saveFailedLabel,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.pictureViewerView,
      arguments: PictureViewerViewArguments(
        key: key,
        url: url,
        thumb: thumb,
        title: title,
        subtitle: subtitle,
        caption: caption,
        heroTag: heroTag,
        saveLabel: saveLabel,
        savedLabel: savedLabel,
        saveFailedLabel: saveFailedLabel,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithVideoPlayerView({
    _i53.Key? key,
    required String path,
    String? title,
    String? subtitle,
    String? saveLabel,
    String? savedLabel,
    String? saveFailedLabel,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.videoPlayerView,
      arguments: VideoPlayerViewArguments(
        key: key,
        path: path,
        title: title,
        subtitle: subtitle,
        saveLabel: saveLabel,
        savedLabel: savedLabel,
        saveFailedLabel: saveFailedLabel,
      ),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithPersonView({
    _i53.Key? key,
    required String uid,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.personView,
      arguments: PersonViewArguments(key: key, uid: uid),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithSecurityCodeView({
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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

  Future<dynamic> replaceWithRoomFormView({
    _i53.Key? key,
    String? groupId,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.roomFormView,
      arguments: RoomFormViewArguments(key: key, groupId: groupId),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithRoomMembersView({
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.accountView,
      arguments: AccountViewArguments(key: key),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithEditProfileView({
    _i53.Key? key,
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
    _i53.Key? key,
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

  Future<dynamic> replaceWithNotificationSettingsView({
    _i53.Key? key,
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
    _i53.Key? key,
    int step = 1,
    int? routerId,
    bool preventDuplicates = true,
    Map<String, String>? parameters,
    Widget Function(BuildContext, Animation<double>, Animation<double>, Widget)?
    transition,
  }) async {
    return replaceWith<dynamic>(
      Routes.appearanceView,
      arguments: AppearanceViewArguments(key: key, step: step),
      id: routerId,
      preventDuplicates: preventDuplicates,
      parameters: parameters,
      transition: transition,
    );
  }

  Future<dynamic> replaceWithLanguageView({
    _i53.Key? key,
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

  Future<dynamic> replaceWithArchivedView({
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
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
    _i53.Key? key,
    required String matchId,
    _i54.ApiMatch? match,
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
    _i53.Key? key,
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
