import 'package:stacked/stacked.dart' show TransitionsBuilders;
import 'package:stacked/stacked_annotations.dart';
import 'package:stacked_services/stacked_services.dart';

import '../services/api_service.dart';
import '../services/chat_service.dart';
import '../services/config_service.dart';
import '../services/live_service.dart';
import '../services/room_service.dart';
import '../services/logger_service.dart';
import '../services/session_service.dart';
import '../services/break_service.dart';
import '../services/match_service.dart';
import '../services/data_service.dart';
import '../services/call_service.dart';
import '../services/push_service.dart';
import '../services/story_service.dart';
import '../services/deep_link_service.dart';
import '../services/device_key_service.dart';
import '../services/device_service.dart';
import '../services/e2ee_service.dart';
import '../services/security_service.dart';
import '../services/db/oc_database.dart';
import '../services/sync_service.dart';
import '../services/media_service.dart';
import '../services/menu_service.dart';
import '../services/permission_service.dart';
import '../services/start_service.dart';
import '../services/storage_service.dart';
import '../services/theme_service.dart';
import '../services/toast_service.dart';
import '../ui/dialogs/name/name_dialog.dart';
import '../ui/dialogs/send_request/send_request_dialog.dart';
import '../ui/dialogs/confirm/confirm_dialog.dart';
import '../ui/views/account/account_view.dart';
import '../ui/views/edit_profile/edit_profile_view.dart';
import '../ui/views/who_can_message/who_can_message_view.dart';
import '../ui/views/notification_settings/notification_settings_view.dart';
import '../ui/views/appearance/appearance_view.dart';
import '../ui/views/language/language_view.dart';
import '../ui/views/blocked/blocked_view.dart';
import '../ui/views/chat_list/chat_list_view.dart';
import '../ui/views/chat_unavailable/chat_unavailable_view.dart';
import '../ui/views/conversation/conversation_view.dart';
import '../ui/views/group_info/group_info_view.dart';
import '../ui/views/join_questions/join_questions_view.dart';
import '../ui/views/room_form/room_form_view.dart';
import '../ui/views/room_members/room_members_view.dart';
import '../ui/views/invite_people/invite_people_view.dart';
import '../ui/views/invite_link/invite_link_view.dart';
import '../ui/views/join_link/join_link_view.dart';
import '../ui/views/remove_room/remove_room_view.dart';
import '../ui/views/foundations/foundations_view.dart';
import '../ui/views/terms/terms_view.dart';
import '../ui/views/message_info/message_info_view.dart';
import '../ui/views/person/person_view.dart';
import '../ui/views/picture_viewer/picture_viewer_view.dart';
import '../ui/views/video_player/video_player_view.dart';
import '../ui/views/story_viewer/story_viewer_view.dart';
import '../ui/views/story_post/story_post_view.dart';
import '../ui/views/story_viewers/story_viewers_view.dart';
import '../ui/views/new_call/new_call_view.dart';
import '../ui/views/new_chat/new_chat_view.dart';
import '../ui/views/find_groups/find_groups_view.dart';
import '../ui/views/story_people/story_people_view.dart';
import '../ui/views/call/call_view.dart';
import '../ui/views/story_privacy/story_privacy_view.dart';
import '../ui/views/security_code/security_code_view.dart';
import '../ui/views/requests/requests_view.dart';
import '../ui/views/search/search_view.dart';
import '../ui/views/sign_in/sign_in_view.dart';
import '../ui/views/sign_in_code/sign_in_code_view.dart';
import '../ui/views/sign_in_password/sign_in_password_view.dart';
import '../ui/views/sign_up/sign_up_view.dart';
import '../ui/views/startup/startup_view.dart';
import '../ui/views/archived/archived_view.dart';
import '../ui/views/catch_up/catch_up_view.dart';
import '../ui/views/delete_account/delete_account_view.dart';
import '../ui/views/forward/forward_view.dart';
import '../ui/views/match_stats/match_stats_view.dart';
import '../ui/views/permission/permission_view.dart';
import '../ui/views/update_required/update_required_view.dart';
import '../ui/views/data_storage/data_storage_view.dart';
import '../ui/views/security/security_view.dart';
import '../ui/views/two_step/two_step_view.dart';
import '../ui/views/photo_crop/photo_crop_view.dart';
import '../ui/views/photo_editor/photo_editor_view.dart';
import '../ui/views/pick_teams/pick_teams_view.dart';
import '../ui/views/predictions/predictions_view.dart';
import '../ui/views/report/report_view.dart';
import '../ui/views/saved/saved_view.dart';
import '../ui/views/take_break/take_break_view.dart';
import '../ui/views/welcome/welcome_view.dart';

/// The app's routes, services and dialogs (no bottom sheets: pop-up menus and dialogs, owner's choice). After changing this file run
/// `dart run build_runner build --delete-conflicting-outputs` (writes app.locator / app.router / app.dialogs
/// .dart, which are committed: CI checks they are current).
@StackedApp(
  routes: [
    // A. Start & account
    MaterialRoute(page: StartupView, initial: true),
    MaterialRoute(page: ChatUnavailableView),
    MaterialRoute(page: WelcomeView),
    MaterialRoute(page: SignInView),
    MaterialRoute(page: SignInCodeView),
    MaterialRoute(page: SignInPasswordView),
    MaterialRoute(page: SignUpView),
    MaterialRoute(page: TermsView),
    // B. Chat list
    MaterialRoute(page: ChatListView),
    MaterialRoute(page: SearchView),
    // C. Conversation
    MaterialRoute(page: ConversationView),
    MaterialRoute(page: MessageInfoView),
    MaterialRoute(page: ForwardView),
    MaterialRoute(page: ReportView),
    MaterialRoute(page: CatchUpView),
    MaterialRoute(page: SavedView),
    MaterialRoute(page: PredictionsView),
    MaterialRoute(page: PickTeamsView),
    MaterialRoute(page: PermissionView),
    MaterialRoute(page: UpdateRequiredView),
    MaterialRoute(page: DataStorageView),
    MaterialRoute(page: SecurityView),
    MaterialRoute(page: TwoStepView),
    // C7 photo editor, C7c crop
    CustomRoute(page: PhotoEditorView, transitionsBuilder: TransitionsBuilders.slideBottom),
    MaterialRoute(page: PhotoCropView),
    CustomRoute(page: PictureViewerView, opaque: false, transitionsBuilder: TransitionsBuilders.fadeIn),
    CustomRoute(page: VideoPlayerView, transitionsBuilder: TransitionsBuilders.fadeIn),
    // stories
    // a sheet over the whole screen: it slides up, and the chats show behind it while it is swiped down
    CustomRoute(page: StoryViewerView, transitionsBuilder: TransitionsBuilders.slideBottom, durationInMilliseconds: 320, reverseDurationInMilliseconds: 260, opaque: false),
    CustomRoute(page: StoryPostView, transitionsBuilder: TransitionsBuilders.slideBottom),
    MaterialRoute(page: StoryViewersView),
    MaterialRoute(page: StoryPeopleView),
    MaterialRoute(page: StoryPrivacyView),
    MaterialRoute(page: NewCallView),
    MaterialRoute(page: NewChatView),
    MaterialRoute(page: FindGroupsView),
    CustomRoute(page: CallView, transitionsBuilder: TransitionsBuilders.slideBottom, durationInMilliseconds: 300, reverseDurationInMilliseconds: 240),
    // D. People
    MaterialRoute(page: PersonView),
    MaterialRoute(page: SecurityCodeView),
    MaterialRoute(page: RequestsView),
    MaterialRoute(page: BlockedView),
    // E. Groups & channels
    MaterialRoute(page: GroupInfoView),
    MaterialRoute(page: JoinQuestionsView),
    MaterialRoute(page: RoomFormView),
    MaterialRoute(page: RoomMembersView),
    MaterialRoute(page: InvitePeopleView),
    MaterialRoute(page: InviteLinkView),
    MaterialRoute(page: JoinLinkView),
    MaterialRoute(page: RemoveRoomView),
    // F. Me & settings
    MaterialRoute(page: AccountView),
    MaterialRoute(page: EditProfileView),
    MaterialRoute(page: WhoCanMessageView),
    MaterialRoute(page: NotificationSettingsView),
    MaterialRoute(page: AppearanceView),
    MaterialRoute(page: LanguageView),
    // H. Team
    // B6 archive, J5 delete account
    MaterialRoute(page: ArchivedView),
    MaterialRoute(page: DeleteAccountView),
    // I7 Take a break
    MaterialRoute(page: TakeBreakView),
    // C12 Match stats
    MaterialRoute(page: MatchStatsView),
    // developers
    MaterialRoute(page: FoundationsView),
  ],
  dependencies: [
    LazySingleton(classType: NavigationService),
    LazySingleton(classType: DialogService),
    LazySingleton(classType: SnackbarService),
    InitializableSingleton(classType: StorageService),
    LazySingleton(classType: LoggerService),
    LazySingleton(classType: ApiService),
    LazySingleton(classType: OcDatabase),
    LazySingleton(classType: SyncService),
    LazySingleton(classType: DeviceService),
    LazySingleton(classType: DeviceKeyService),
    LazySingleton(classType: SecurityService),
    LazySingleton(classType: E2eeService),
    LazySingleton(classType: DeepLinkService),
    LazySingleton(classType: SessionService),
    LazySingleton(classType: ConfigService),
    LazySingleton(classType: ThemeService),
    LazySingleton(classType: LiveService),
    LazySingleton(classType: ToastService),
    LazySingleton(classType: ChatService),
    LazySingleton(classType: RoomService),
    LazySingleton(classType: StartService),
    LazySingleton(classType: MatchService),
    LazySingleton(classType: BreakService),
    LazySingleton(classType: MenuService),
    LazySingleton(classType: PermissionService),
    LazySingleton(classType: PermissionFlow),
    LazySingleton(classType: MediaService),
    LazySingleton(classType: DataService),
    LazySingleton(classType: StoryService),
    LazySingleton(classType: CallService),
    LazySingleton(classType: PushService),
  ],
  dialogs: [StackedDialog(classType: ConfirmDialog), StackedDialog(classType: SendRequestDialog), StackedDialog(classType: NameDialog)],
)
class App {}
