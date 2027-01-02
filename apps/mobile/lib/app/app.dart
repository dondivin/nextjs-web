import 'package:stacked/stacked_annotations.dart';
import 'package:stacked_services/stacked_services.dart';

import '../services/api_service.dart';
import '../services/chat_service.dart';
import '../services/config_service.dart';
import '../services/live_service.dart';
import '../services/room_service.dart';
import '../services/logger_service.dart';
import '../services/session_service.dart';
import '../services/backup_service.dart';
import '../services/devices_service.dart';
import '../services/break_service.dart';
import '../services/match_service.dart';
import '../services/data_service.dart';
import '../services/space_service.dart';
import '../services/call_service.dart';
import '../services/emoji_service.dart';
import '../services/transfer_service.dart';
import '../services/translate_service.dart';
import '../services/voice_text_service.dart';
import '../services/wallpaper_service.dart';
import '../services/gif_service.dart';
import '../services/group_call_service.dart';
import '../services/notice_service.dart';
import '../services/push_service.dart';
import '../services/place_service.dart';
import '../services/share_service.dart';
import '../ui/views/contact_pick/contact_pick_view.dart';
import '../ui/views/place_send/place_send_view.dart';
import '../ui/views/place_view/place_view_view.dart';
import '../services/story_service.dart';
import '../services/deep_link_service.dart';
import '../services/room_marks_service.dart';
import '../services/saved_service.dart';
import '../services/device_key_service.dart';
import '../services/device_service.dart';
import '../services/e2ee_service.dart';
import '../services/expiry_service.dart';
import '../services/message_files_service.dart';
import '../services/security_service.dart';
import '../services/db/oc_database.dart';
import '../services/sync_service.dart';
import '../services/media_service.dart';
import '../services/menu_service.dart';
import '../services/permission_service.dart';
import '../services/start_service.dart';
import '../services/storage_service.dart';
import '../services/theme_service.dart';
import '../services/page_note_service.dart';
import '../ui/dialogs/name/name_dialog.dart';
import '../ui/dialogs/send_request/send_request_dialog.dart';
import '../ui/dialogs/confirm/confirm_dialog.dart';
import '../ui/views/account/account_view.dart';
import '../ui/views/edit_profile/edit_profile_view.dart';
import '../services/app_lock_service.dart';
import '../services/phone_lock.dart';
import '../services/picture_service.dart';
import '../ui/views/app_lock/app_lock_view.dart';
import '../ui/views/last_seen/last_seen_view.dart';
import '../ui/views/once_viewer/once_viewer_view.dart';
import '../ui/views/timer/timer_view.dart';
import '../ui/views/who_can_message/who_can_message_view.dart';
import '../ui/views/notification_settings/notification_settings_view.dart';
import '../ui/views/appearance/appearance_view.dart';
import '../ui/views/language/language_view.dart';
import '../ui/views/translate_lang/translate_lang_view.dart';
import '../ui/views/voice_lang/voice_lang_view.dart';
import '../ui/views/wallpaper/wallpaper_view.dart';
import '../ui/common/oc_transitions.dart';
import '../ui/views/blocked/blocked_view.dart';
import '../ui/views/chat_list/chat_list_view.dart';
import '../ui/views/chat_unavailable/chat_unavailable_view.dart';
import '../ui/views/conversation/conversation_view.dart';
import '../ui/views/group_info/group_info_view.dart';
import '../ui/views/join_questions/join_questions_view.dart';
import '../ui/views/channel_form/channel_form_view.dart';
import '../ui/views/group_form/group_form_view.dart';
import '../ui/views/new_group/new_group_view.dart';
import '../ui/views/room_members/room_members_view.dart';
import '../ui/views/invite_people/invite_people_view.dart';
import '../ui/views/invite_link/invite_link_view.dart';
import '../ui/views/join_link/join_link_view.dart';
import '../ui/views/remove_room/remove_room_view.dart';
import '../ui/views/foundations/foundations_view.dart';
import '../ui/views/terms/terms_view.dart';
import '../ui/views/message_info/message_info_view.dart';
import '../ui/views/person/person_view.dart';
import '../ui/views/media_viewer/media_viewer_view.dart';
import '../ui/views/story_viewer/story_viewer_view.dart';
import '../ui/views/story_post/story_post_view.dart';
import '../ui/views/story_viewers/story_viewers_view.dart';
import '../ui/views/call_add/call_add_view.dart';
import '../ui/views/new_call/new_call_view.dart';
import '../ui/views/new_chat/new_chat_view.dart';
import '../ui/views/find_groups/find_groups_view.dart';
import '../ui/views/story_people/story_people_view.dart';
import '../ui/views/call/call_view.dart';
import '../ui/views/group_call/group_call_view.dart';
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
import '../ui/views/share/share_view.dart';
import '../ui/views/match_stats/match_stats_view.dart';
import '../ui/views/permission/permission_view.dart';
import '../ui/views/update_required/update_required_view.dart';
import '../ui/views/data_storage/data_storage_view.dart';
import '../ui/views/room_space/room_space_view.dart';
import '../ui/views/security/security_view.dart';
import '../ui/views/sign_in_devices/sign_in_devices_view.dart';
import '../ui/views/link_waiting/link_waiting_view.dart';
import '../ui/views/link_approve/link_approve_view.dart';
import '../ui/views/two_step/two_step_view.dart';
import '../ui/views/backup/backup_view.dart';
import '../ui/views/backup_password/backup_password_view.dart';
import '../ui/views/restore_backup/restore_backup_view.dart';
import '../ui/views/photo_crop/photo_crop_view.dart';
import '../ui/views/send_preview/send_preview_view.dart';
import '../ui/views/photo_editor/photo_editor_view.dart';
import '../ui/views/pick_teams/pick_teams_view.dart';
import '../ui/views/poll_new/poll_new_view.dart';
import '../ui/views/poll_votes/poll_votes_view.dart';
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
    CustomRoute(page: ChatUnavailableView, transitionsBuilder: ocFade, durationInMilliseconds: 300, reverseDurationInMilliseconds: 220),
    CustomRoute(page: WelcomeView, transitionsBuilder: ocFade, durationInMilliseconds: 300, reverseDurationInMilliseconds: 220),
    MaterialRoute(page: SignInView),
    MaterialRoute(page: SignInCodeView),
    MaterialRoute(page: SignInPasswordView),
    MaterialRoute(page: SignInDevicesView),
    MaterialRoute(page: LinkWaitingView),
    MaterialRoute(page: LinkApproveView),
    MaterialRoute(page: SignUpView),
    MaterialRoute(page: TermsView),
    // B. Chat list
    CustomRoute(page: ChatListView, transitionsBuilder: ocFade, durationInMilliseconds: 300, reverseDurationInMilliseconds: 220),
    MaterialRoute(page: SearchView),
    // C. Conversation
    MaterialRoute(page: ConversationView),
    MaterialRoute(page: MessageInfoView),
    MaterialRoute(page: ForwardView),
    MaterialRoute(page: ShareView),
    MaterialRoute(page: ReportView),
    MaterialRoute(page: CatchUpView),
    MaterialRoute(page: SavedView),
    MaterialRoute(page: PredictionsView),
    MaterialRoute(page: PickTeamsView),
    MaterialRoute(page: PermissionView),
    CustomRoute(page: UpdateRequiredView, transitionsBuilder: ocFade, durationInMilliseconds: 300, reverseDurationInMilliseconds: 220),
    MaterialRoute(page: DataStorageView),
    MaterialRoute(page: RoomSpaceView),
    MaterialRoute(page: SecurityView),
    MaterialRoute(page: TwoStepView),
    MaterialRoute(page: BackupView),
    MaterialRoute(page: BackupPasswordView),
    MaterialRoute(page: RestoreBackupView),
    // C7 photo editor, C7c crop
    MaterialRoute(page: PollNewView),
    MaterialRoute(page: PollVotesView),
    MaterialRoute(page: PlaceSendView),
    MaterialRoute(page: PlaceViewView),
    MaterialRoute(page: ContactPickView),
    CustomRoute(page: PhotoEditorView, transitionsBuilder: ocFade, durationInMilliseconds: 300, reverseDurationInMilliseconds: 220),   // (the library slides away over it)
    CustomRoute(page: SendPreviewView, transitionsBuilder: ocFade, durationInMilliseconds: 300, reverseDurationInMilliseconds: 220),
    CustomRoute(page: PhotoCropView, opaque: false, transitionsBuilder: ocOwnMotion, durationInMilliseconds: 320, reverseDurationInMilliseconds: 280),
    CustomRoute(page: MediaViewerView, opaque: false, transitionsBuilder: ocOwnMotion, durationInMilliseconds: 340, reverseDurationInMilliseconds: 300),   // (OcMotion.flyOut, flyBack)
    // stories
    // a sheet over the whole screen: it slides up, and the chats show behind it while it is swiped down
    CustomRoute(page: StoryViewerView, transitionsBuilder: ocSlideUp, durationInMilliseconds: 400, reverseDurationInMilliseconds: 340, opaque: false),
    CustomRoute(page: StoryPostView, opaque: false, transitionsBuilder: ocFade, durationInMilliseconds: 300, reverseDurationInMilliseconds: 220),   // (see-through until something is picked)
    MaterialRoute(page: StoryViewersView),
    MaterialRoute(page: StoryPeopleView),
    MaterialRoute(page: StoryPrivacyView),
    MaterialRoute(page: NewCallView),
    MaterialRoute(page: CallAddView),
    MaterialRoute(page: NewChatView),
    MaterialRoute(page: FindGroupsView),
    CustomRoute(page: GroupCallView, transitionsBuilder: ocSlideUp, durationInMilliseconds: 400, reverseDurationInMilliseconds: 340),
    CustomRoute(page: CallView, transitionsBuilder: ocSlideUp, durationInMilliseconds: 400, reverseDurationInMilliseconds: 340),
    // D. People
    MaterialRoute(page: PersonView),
    MaterialRoute(page: SecurityCodeView),
    MaterialRoute(page: RequestsView),
    MaterialRoute(page: BlockedView),
    // E. Groups & channels
    MaterialRoute(page: GroupInfoView),
    MaterialRoute(page: JoinQuestionsView),
    MaterialRoute(page: NewGroupView),
    MaterialRoute(page: GroupFormView),
    MaterialRoute(page: ChannelFormView),
    MaterialRoute(page: RoomMembersView),
    MaterialRoute(page: InvitePeopleView),
    MaterialRoute(page: InviteLinkView),
    MaterialRoute(page: JoinLinkView),
    MaterialRoute(page: RemoveRoomView),
    // F. Me & settings
    MaterialRoute(page: AccountView),
    MaterialRoute(page: EditProfileView),
    MaterialRoute(page: WhoCanMessageView),
    MaterialRoute(page: LastSeenView),
    MaterialRoute(page: TimerView),
    CustomRoute(page: OnceViewerView, transitionsBuilder: ocFade, durationInMilliseconds: 300, reverseDurationInMilliseconds: 220),
    MaterialRoute(page: AppLockView),
    MaterialRoute(page: NotificationSettingsView),
    MaterialRoute(page: AppearanceView),
    MaterialRoute(page: LanguageView),
    MaterialRoute(page: VoiceLangView),
    MaterialRoute(page: TranslateLangView),
    MaterialRoute(page: WallpaperView),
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
    InitializableSingleton(classType: StorageService),
    LazySingleton(classType: LoggerService),
    LazySingleton(classType: ApiService),
    LazySingleton(classType: OcDatabase),
    LazySingleton(classType: SyncService),
    LazySingleton(classType: DeviceService),
    LazySingleton(classType: DeviceKeyService),
    LazySingleton(classType: SecurityService),
    LazySingleton(classType: E2eeService),
    LazySingleton(classType: RoomMarksService),
    LazySingleton(classType: SavedService),
    InitializableSingleton(classType: WallpaperService),
    LazySingleton(classType: PictureService),
    LazySingleton(classType: ExpiryService),
    LazySingleton(classType: MessageFilesService),
    LazySingleton(classType: DeepLinkService),
    LazySingleton(classType: SessionService),
    LazySingleton(classType: ConfigService),
    LazySingleton(classType: ThemeService),
    LazySingleton(classType: LiveService),
    LazySingleton(classType: PageNoteService),
    LazySingleton(classType: ChatService),
    LazySingleton(classType: RoomService),
    LazySingleton(classType: StartService),
    LazySingleton(classType: MatchService),
    LazySingleton(classType: BreakService),
    LazySingleton(classType: BackupService),
    LazySingleton(classType: DevicesService),
    LazySingleton(classType: MenuService),
    LazySingleton(classType: PermissionService),
    LazySingleton(classType: PermissionFlow),
    LazySingleton(classType: MediaService),
    LazySingleton(classType: DataService),
    LazySingleton(classType: SpaceService),
    LazySingleton(classType: StoryService),
    LazySingleton(classType: CallService),
    LazySingleton(classType: GroupCallService),
    LazySingleton(classType: PushService),
    LazySingleton(classType: NoticeService),
    LazySingleton(classType: ShareService),
    LazySingleton(classType: PlaceService),
    LazySingleton(classType: GifService),
    LazySingleton(classType: EmojiService),
    LazySingleton(classType: VoiceTextService),
    LazySingleton(classType: TransferService),
    LazySingleton(classType: TranslateService),
    LazySingleton(classType: PhoneLockService),
    LazySingleton(classType: AppLockService),
  ],
  dialogs: [StackedDialog(classType: ConfirmDialog), StackedDialog(classType: SendRequestDialog), StackedDialog(classType: NameDialog)],
)
class App {}
