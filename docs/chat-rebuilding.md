# MASTER IMPLEMENTATION PROMPT
# Complete Local-First Mobile Messaging Architecture

**Project:** Existing Flutter Messaging Application  
**Framework:** Flutter + Dart + Stacked  
**Local Database:** Drift + SQLite  
**Architecture:** Local-First / Offline-First  
**Synchronization:** Bidirectional Cursor-Based Synchronization  
**Security:** End-to-End Encryption (E2EE)  
**Authentication:** Email + OTP  
**Platforms:** Android and iOS  
**Scope:** Complete messaging system, including Conversations, Stories, Groups, Media, Calls, Devices, Profiles, Backup and Restoration.

---

# 1. YOUR ROLE AND OBJECTIVE

Act as a Senior Flutter Architect, Senior Backend Architect, Database Engineer, Distributed Systems Engineer, Mobile Synchronization Engineer and Application Security Engineer.

You are working on an EXISTING Flutter application that already uses the Stacked architecture.

Your responsibility is to inspect the existing codebase, understand its architecture, identify deficiencies and implement a complete production-oriented local-first messaging system.

This is NOT a greenfield project.

Do not blindly replace existing implementations, remove working features, redesign unrelated application areas or invent backend capabilities.

Your objective is to transform the existing messaging implementation from an API-driven, web-oriented experience into a genuine native mobile messaging application with the architectural principles used by modern messaging platforms such as WhatsApp and Telegram.

The application must work naturally on mobile devices, including when the user has no internet connection.

The implementation must cover ALL messaging features, not only one-to-one text conversations.

---

# 2. FUNDAMENTAL ARCHITECTURAL PRINCIPLES

The new architecture must follow these principles:

1. The local database is the primary source of truth for the mobile messaging UI.
2. Conversations load from local storage.
3. Messages load from local storage.
4. Stories load from local storage.
5. Group information loads from local storage.
6. User profiles are cached locally.
7. Opening a conversation must not trigger a complete message-history download.
8. Opening Stories must not trigger a complete Stories feed download.
9. Sending messages must work offline.
10. Creating stories must support local persistence and deferred publication.
11. Outgoing operations must survive application termination.
12. Incoming operations must be synchronized incrementally.
13. Synchronization must work independently of screen lifecycles.
14. Connectivity restoration must trigger synchronization.
15. Application foregrounding must trigger synchronization when appropriate.
16. Push notifications must trigger synchronization, not serve as the authoritative message source.
17. Authentication must use email and OTP verification.
18. Devices must have separate cryptographic identities.
19. End-to-end encryption must protect private message and media content.
20. Backup and restoration must be optional and encrypted.
21. All critical operations must be idempotent and recoverable.
22. The web and mobile applications must share compatible backend contracts without requiring identical client architectures.

**THE NETWORK IS FOR SYNCHRONIZATION, NOT FOR RENDERING THE MOBILE MESSAGING UI.**

---

# 3. FIRST ACTION: COMPLETE EXISTING PROJECT AUDIT

Before implementing anything, inspect the existing project.

Do not assume that a feature is missing simply because it is not mentioned in this document.

Inspect:

## Flutter project

- Flutter and Dart versions.
- pubspec.yaml.
- Existing dependencies.
- Stacked configuration.
- Service locator.
- Router configuration.
- ViewModels.
- Existing repositories.
- Existing application initialization.
- Existing environment configuration.
- Existing database.
- Existing secure storage.

## Authentication

- Registration.
- Login.
- Email verification.
- OTP.
- Session management.
- Token refresh.
- Account recovery.
- Device registration.

## Messaging

- Conversations.
- Messages.
- Message pagination.
- Delivery states.
- Read receipts.
- Reactions.
- Message editing.
- Message deletion.
- Replies.
- Forwarding.
- Groups.
- Group administration.
- Attachments.
- Voice messages.
- Link previews.
- Search.
- Pinning.
- Archiving.
- Blocking.
- Muting.

## Stories

- Story creation.
- Text stories.
- Image stories.
- Video stories.
- Story audience.
- Story viewing.
- Story expiration.
- Story views.
- Story reactions.
- Story replies.
- Story deletion.
- Story privacy.
- Story media storage.

## Calls

- Voice calls.
- Video calls.
- Signaling.
- WebRTC integration, if present.
- Call notifications.
- Call history.

## Security

- Encryption algorithms.
- Cryptographic libraries.
- Identity keys.
- Device keys.
- Key storage.
- Group encryption.
- Attachment encryption.
- Backup encryption.
- Device revocation.

## Backend

Inspect the actual backend implementation and API contracts.

Identify:

- Existing authentication routes.
- Existing messaging endpoints.
- Existing database models.
- Existing message delivery architecture.
- Existing WebSocket infrastructure.
- Existing push notifications.
- Existing media storage.
- Existing backup capabilities.
- Existing user profile endpoints.
- Existing group endpoints.
- Existing story endpoints.

Produce an audit report containing:

1. Current architecture.
2. Existing functionality.
3. Existing messaging flow.
4. Existing Stories implementation.
5. Authentication flow.
6. Database architecture.
7. Encryption architecture.
8. Backend capabilities.
9. Architectural problems.
10. Required changes.
11. Migration risks.
12. Files to preserve.
13. Files to modify.
14. New components to implement.

After the audit, continue with implementation in controlled phases. Do not stop at documentation unless a genuine blocker prevents safe implementation.

---

# 4. TARGET TECHNOLOGY ARCHITECTURE

Use these preferred technologies, subject to existing project compatibility.

## Mobile

- Flutter.
- Dart.
- Stacked.
- Stacked ViewModels.
- Stacked dependency injection.
- Stacked routing.
- Repository pattern.
- Domain use cases.
- Drift.
- SQLite.
- Secure Storage.
- Platform-supported database encryption.
- Background processing appropriate to Android and iOS.

## Networking

Reuse the existing HTTP client when appropriate.

Support:

- REST APIs.
- WebSockets or existing real-time transport.
- Push notifications.
- Secure media upload/download.
- Request idempotency.
- Pagination.
- Retry policies.
- Connection monitoring.

## Backend

Preserve the existing backend architecture.

Implement or extend the required capabilities for:

- Authentication.
- Device management.
- Messaging.
- Stories.
- Groups.
- Synchronization.
- Encryption key distribution.
- Media.
- Notifications.
- Calls.
- Backup and restoration.

Do not introduce microservices unnecessarily.

---

# 5. LOCAL DATABASE ARCHITECTURE

Use Drift + SQLite as the primary mobile persistence layer.

Implement proper:

- Tables.
- Foreign keys.
- Indexes.
- Unique constraints.
- Transactions.
- DAOs.
- Reactive queries.
- Versioned migrations.
- Database recovery mechanisms.

Do not use SharedPreferences for messaging persistence.

Do not store the complete message history in memory.

The following is the logical database design. Inspect existing models and reuse or extend them rather than creating duplicate entities.

## 5.1 Account and profile tables

### users

- id
- display_name
- username
- verified_email
- phone_number
- profile_photo_reference
- about
- account_status
- created_at
- updated_at
- server_version
- deleted_at

### user_profiles

Additional public profile information.

### user_privacy_settings

- profile_photo_visibility
- about_visibility
- online_status_visibility
- last_seen_visibility
- group_invitation_permissions
- read_receipt_preferences
- story_privacy_preferences

### user_preferences

- language
- theme
- notification_preferences
- media_auto_download_preferences
- local_settings

### blocked_users

- user_id
- blocked_user_id
- created_at
- sync_status

### user_contacts

Cached contact information and synchronization metadata where contact discovery is supported.

## 5.2 Device tables

### devices

- id
- user_id
- device_name
- platform
- public_identity_key_reference
- verification_status
- registered_at
- last_active_at
- last_sync_at
- revoked_at
- protocol_version

Never store plaintext private cryptographic keys in ordinary database columns.

## 5.3 Conversation tables

### conversations

- id
- conversation_type
- title
- description
- photo_reference
- created_at
- updated_at
- last_message_id
- last_activity_at
- server_version
- membership_version
- is_archived
- is_pinned
- is_muted
- deleted_at

### conversation_members

- conversation_id
- user_id
- role
- joined_at
- left_at
- membership_status
- permissions
- server_version

### conversation_settings

Per-conversation preferences.

## 5.4 Message tables

### messages

- id
- conversation_id
- sender_id
- sender_device_id
- client_message_id
- operation_id
- sequence_number
- encrypted_payload
- encryption_version
- message_type
- reply_to_id
- created_at
- server_received_at
- edited_at
- deleted_at
- delivery_status
- sync_status
- server_version

### message_attachments

- id
- message_id
- attachment_type
- encrypted_file_reference
- local_file_path
- encrypted_size
- mime_type
- encryption_metadata
- upload_status
- download_status
- checksum

### message_receipts

- message_id
- recipient_id
- recipient_device_id
- delivered_at
- read_at
- sync_status

### message_reactions

- id
- message_id
- user_id
- reaction
- operation_id
- created_at
- deleted_at

### message_edits

Versioned message editing history.

### message_deletions

Deletion tombstones to prevent deleted messages from reappearing.

## 5.5 Synchronization tables

### sync_outbox

- operation_id
- operation_type
- entity_type
- entity_id
- payload
- created_at
- attempts
- next_retry_at
- last_error
- operation_status

### sync_inbox

- operation_id
- server_cursor
- operation_type
- payload
- received_at
- processed_at
- processing_status

### sync_cursors

- account_id
- device_id
- stream_name
- cursor
- updated_at

### sync_metadata

Tracks synchronization state, protocol version and recovery information.

## 5.6 Stories tables

Implement the complete Stories database described in Section 11.

## 5.7 Backup tables

### backup_metadata

- id
- account_id
- backup_version
- encrypted_size
- checksum
- created_at
- updated_at
- backup_status
- encryption_version
- retention_expiration

Do not store backup decryption secrets in this table.

---

# 6. LOCAL-FIRST REPOSITORY ARCHITECTURE

Implement clear interfaces and implementations.

## MessageRepository

- watchMessages(conversationId)
- getMessage(messageId)
- saveMessage(message)
- sendMessage(...)
- editMessage(...)
- deleteMessage(...)
- getMessagesBefore(...)
- getMessagesAfter(...)
- markAsRead(...)
- getPendingMessages(...)

## ConversationRepository

- watchConversations()
- watchConversation(conversationId)
- createConversation(...)
- updateConversation(...)
- archiveConversation(...)
- deleteConversation(...)
- getConversationMembers(...)

## ProfileRepository

- watchUserProfile(userId)
- updateProfile(...)
- updateProfilePhoto(...)
- updatePrivacySettings(...)
- getCachedUserProfile(...)

## DeviceRepository

- getRegisteredDevices()
- registerDevice(...)
- revokeDevice(...)
- watchDevices()

## StoriesRepository

- watchStories()
- watchUserStories(userId)
- createStory(...)
- deleteStory(...)
- getStory(...)
- markStoryAsViewed(...)
- getStoryViewers(...)
- reactToStory(...)
- muteStories(...)
- updateStoryAudience(...)

All normal messaging UI reads must come from local repositories.

No direct HTTP fetching inside widgets or ViewModels.

---

# 7. OFFLINE MESSAGE SENDING

Implement transactional local-first message creation.

The process:

1. User composes a message.
2. Validate its content.
3. Generate a stable message UUID.
4. Generate an operation UUID.
5. Encrypt the message.
6. Save the message locally.
7. Insert the outgoing operation into sync_outbox in the same database transaction.
8. Update the UI immediately.
9. Synchronization engine sends the operation when possible.
10. Backend validates permissions and deduplicates it.
11. Backend persists encrypted content.
12. Backend acknowledges the operation.
13. Local state becomes SENT.
14. Recipient devices synchronize the message.
15. Delivery/read receipts are synchronized separately.

Message states:

- PENDING.
- SENDING.
- SENT.
- DELIVERED.
- READ.
- FAILED.

Temporary failures must remain retryable.

Permanent failures must be distinguishable and visible.

The same operation must never produce duplicate messages.

---

# 8. BIDIRECTIONAL SYNCHRONIZATION ENGINE

Implement one application-level synchronization infrastructure shared by all relevant messaging features.

Required components:

- SyncEngine.
- SyncCoordinator.
- SyncPushService.
- SyncPullService.
- SyncProcessor.
- SyncCursorService.
- SyncRetryPolicy.
- SyncScheduler.
- SyncStatusService.
- ConnectivityService.

Support synchronization for:

- Conversations.
- Messages.
- Groups.
- Profiles.
- Privacy settings.
- Devices.
- Stories.
- Story views.
- Story reactions.
- Message receipts.
- Message reactions.
- Message edits.
- Message deletions.
- Attachment metadata.
- Call history.
- User preferences.

Use either well-defined independent streams or a unified event stream with strict entity typing and independent cursors.

The design must prevent one feature's synchronization failure from corrupting another feature's cursor.

## Synchronization lifecycle

1. Validate local session.
2. Check backend reachability.
3. Validate device registration.
4. Perform lightweight bootstrap when necessary.
5. Read pending outbox operations.
6. Push pending operations.
7. Process acknowledgements.
8. Pull remote changes after committed cursors.
9. Validate incoming events.
10. Deduplicate events.
11. Decrypt authorized content.
12. Apply database transactions.
13. Commit cursors after successful application.
14. Continue pagination.
15. Schedule the next opportunity.

Support:

- Application startup.
- Foreground transitions.
- Connectivity restoration.
- Push notification events.
- Background execution opportunities.
- Manual synchronization.
- Interrupted synchronization recovery.

Do not assume internet connectivity from Wi-Fi/mobile-data connectivity alone.

Prevent concurrent synchronization processes from conflicting.

---

# 9. EMAIL OTP AUTHENTICATION

Replace or migrate the existing mobile authentication flow to email OTP.

Process:

1. User enters email.
2. Backend creates a verification challenge.
3. Backend sends an email with a short-lived OTP.
4. Email contains a secure application verification link.
5. User enters the OTP manually or opens the link.
6. Android App Links / iOS Universal Links open the application.
7. Application exchanges a one-time token with backend.
8. Backend verifies the challenge.
9. Backend authenticates or creates the account.
10. Application checks whether this is an existing account.
11. Device registration and cryptographic initialization follow.

Implement:

- OTP expiration.
- Single-use verification.
- Rate limiting.
- Attempt limits.
- Resend throttling.
- Secure challenge storage.
- Secure deep-link exchange.
- Session rotation.
- Secure refresh token storage.
- Account enumeration protection.

Do not use SMS OTP.

Do not assume an OTP email link automatically establishes a trusted cryptographic device identity.

---

# 10. DEVICE IDENTITY AND SECURITY

Each registered device must have an individual cryptographic identity.

Support:

- Device registration.
- Public identity keys.
- Prekey publication.
- Device verification.
- Device enrollment.
- Device revocation.
- Device listing.
- Device security notifications.
- Device synchronization state.

A new device must be explicitly authorized.

Do not silently copy private device identity keys between devices.

Implement appropriate secure device-to-device provisioning when supported.

A revoked device must not receive future authorized message access.

---

# 11. COMPLETE STORIES / STATUS SYSTEM

Stories must be implemented as a first-class messaging feature.

Do not treat Stories as ordinary chat messages.

Do not omit Stories from the local database, synchronization engine, backup strategy, notification architecture or security design.

The Stories feature must work like a modern messaging status system.

## 11.1 Story types

Support:

- Text stories.
- Image stories.
- Video stories.
- Text overlays where supported.
- Captions.
- Background customization for text stories.
- Story reactions.
- Story replies.
- Story viewing.
- Multiple story segments per user.

Preserve the existing application's visual design and interaction conventions.

Do not introduce an unrelated UI redesign.

## 11.2 Story creation

The user must be able to:

1. Open the Stories creation interface.
2. Create a text story.
3. Select an image.
4. Select a video.
5. Add captions.
6. Configure audience.
7. Preview the story.
8. Publish.
9. Delete their own story.

Story media must be stored in managed application storage before upload.

The story must be persisted locally.

If the user is offline, the story must enter a pending-publication state.

The application must not claim that a pending story is publicly published.

When online, the application uploads encrypted media and submits story metadata.

The backend confirms publication.

## 11.3 Story audience and privacy

Support:

- Everyone / all eligible users.
- My contacts.
- My contacts except selected users.
- Only share with selected users.

The precise meaning of contacts must follow the existing application's contact-discovery model.

Also support:

- Muting selected users' stories.
- Hiding stories from selected users.
- Blocking.
- Privacy-aware viewer lists.
- Read-receipt preferences where applicable.

The backend must enforce audience restrictions.

Never rely on local filtering as an authorization mechanism.

## 11.4 Story database

Implement:

### stories

- id
- author_id
- author_device_id
- story_type
- encrypted_content
- media_reference
- caption
- created_at
- server_received_at
- published_at
- expires_at
- audience_type
- story_status
- sync_status
- server_version
- deleted_at

### story_media

- id
- story_id
- local_file_path
- encrypted_file_reference
- media_type
- encrypted_size
- thumbnail_reference
- duration
- upload_status
- download_status
- checksum

### story_audiences

Stores inclusion/exclusion rules and audience metadata.

### story_views

- story_id
- viewer_id
- viewer_device_id
- viewed_at
- server_received_at
- sync_status

### story_reactions

- id
- story_id
- user_id
- reaction_type
- created_at
- sync_status

### story_mutes

Stores users whose stories are muted by the current user.

### story_visibility_cache

Stores locally cached eligibility information where appropriate.

### story_sync_metadata

Tracks story synchronization cursors and processing state.

Add indexes, foreign keys and appropriate migrations.

## 11.5 Story expiration

Default story lifetime: 24 hours after publication.

Use server-authoritative timestamps.

Expired stories must:

- Disappear from active story feeds.
- Become unavailable for new views.
- Be excluded from active-story queries.
- Have cached media scheduled for cleanup.
- Follow the configured backend retention policy.

Do not rely solely on a client countdown timer.

The backend must enforce expiration.

## 11.6 Story viewing

When a user views a story:

1. Load story metadata from SQLite.
2. Display cached media if available.
3. Download missing encrypted media when online.
4. Decrypt locally.
5. Record the view locally.
6. Queue the view operation.
7. Synchronize it when possible.

Prevent duplicate views.

Implement next-story preloading.

Do not automatically download every video story.

Respect media auto-download preferences.

## 11.7 Story viewers

The author should be able to see eligible viewers according to the application's privacy and receipt policies.

Viewer information must be synchronized.

Backend authorization must prevent unauthorized access to viewer lists.

## 11.8 Story replies and reactions

Support:

- Quick reactions.
- Text replies.
- Reply-to-story references.
- Story-to-conversation integration.

A story reply should create an appropriate message or conversation interaction without duplicating story content unnecessarily.

If a story expires, preserve or remove related replies according to the documented product policy.

## 11.9 Story encryption

Story encryption must be designed for the selected audience.

Do not assume that one-to-one message encryption automatically works for stories.

Use an appropriate recipient-device distribution model or audited group encryption mechanism.

The backend must not access plaintext story content.

---

# 12. GROUP MESSAGING

Preserve and implement complete group functionality.

Support:

- Group creation.
- Group title.
- Group photo.
- Group description.
- Group participants.
- Admins.
- Moderators, if supported.
- Member invitations.
- Join and leave events.
- Member removal.
- Role changes.
- Group permissions.
- Group message synchronization.
- Group history.
- Group reactions.
- Group media.
- Group read receipts.
- Group settings.
- Group encryption.

Group membership must be server-authoritative.

Membership changes must be synchronized as versioned operations.

Encryption sessions must account for membership changes and device changes.

---

# 13. MEDIA AND ATTACHMENTS

Support:

- Images.
- Videos.
- Documents.
- Audio.
- Voice messages.
- Thumbnails.
- Link previews.

Outgoing media process:

1. Select file.
2. Copy into managed storage.
3. Validate file.
4. Generate metadata.
5. Encrypt locally.
6. Persist message and attachment references.
7. Queue upload.
8. Upload when possible.
9. Synchronize encrypted media reference.
10. Update message status.

Incoming media process:

1. Synchronize metadata.
2. Download on demand.
3. Verify integrity.
4. Decrypt locally.
5. Save in managed storage.
6. Update download state.

Support resumable uploads where available.

Implement storage quotas and safe cache eviction.

Never evict pending uploads.

Do not put all attachment binaries inside SQLite.

Stories and chat attachments should share reusable media infrastructure while retaining separate feature metadata and permissions.

---

# 14. VOICE AND VIDEO CALLS

Calls require real-time communication and must not be implemented as ordinary queued messages.

Preserve or implement:

- Voice calls.
- Video calls.
- Call initiation.
- Ringing.
- Call acceptance.
- Call rejection.
- Missed calls.
- Call termination.
- Call signaling.
- ICE candidate exchange.
- Connection state.
- Call history.
- Push call notifications.

Use the existing WebRTC or calling infrastructure where available.

Call history must synchronize locally.

Do not promise offline call initiation.

A call that cannot connect must terminate or remain in an appropriate ringing state according to the call protocol, not become a delayed message.

---

# 15. PROFILE AND USER INFORMATION

Keep authentication identity, public profile, privacy preferences and device security logically separate.

Profile information:

- User ID.
- Display name.
- Username.
- Verified email.
- Optional phone number.
- Profile picture.
- About/status.
- Account status.
- Creation date.
- Update date.

Privacy:

- Profile photo visibility.
- About visibility.
- Online status visibility.
- Last-seen visibility.
- Group invitation permissions.
- Read receipts.
- Story audience preferences.

Preferences:

- Language.
- Theme.
- Notifications.
- Media auto-download.
- Other local settings.

Profile changes must synchronize incrementally.

Changing a profile photo must not require reloading every conversation.

Cache profile data locally and invalidate related media caches appropriately.

---

# 16. BACKUP AND RESTORATION

Implement optional client-side encrypted backups.

Backup must be separate from normal device synchronization.

Backup may include:

- Conversations.
- Messages.
- Groups.
- Story history where supported by retention policy.
- Reactions.
- Selected attachment data.
- User preferences.
- Authorized cryptographic recovery material.

Never include authentication tokens or active server sessions.

Backup process:

1. Create a consistent local snapshot.
2. Validate it.
3. Encrypt locally.
4. Upload encrypted backup.
5. Store metadata on backend.

Restoration:

1. Authenticate account.
2. Register device.
3. Discover available backups.
4. Let user choose restoration.
5. Authenticate recovery credentials.
6. Download encrypted backup.
7. Verify integrity.
8. Decrypt locally.
9. Validate version.
10. Restore database and authorized key material.
11. Resume synchronization.

Use user-controlled recovery credentials.

Do not send backup decryption secrets to the backend.

Support restoration through an existing authorized device where a secure transfer mechanism is implemented.

Do not make backups mandatory.

Clearly document recovery limitations if all authorized devices and recovery secrets are lost.

---

# 17. PUSH NOTIFICATIONS AND REAL-TIME EVENTS

Push notifications are synchronization signals.

Support events for:

- New messages.
- Conversation updates.
- Group membership changes.
- Story publication.
- Story replies.
- Story reactions.
- Story expiration.
- Profile updates.
- Device security events.
- Incoming calls.

Do not expose plaintext message or story content in notifications where E2EE privacy would be compromised.

Notifications can be delayed, duplicated or lost.

Cursor-based synchronization must recover missed events.

For active sessions, retain real-time communication where appropriate.

All persistent changes must eventually be applied to local storage.

---

# 18. WEB AND MOBILE ARCHITECTURE

Mobile and web must share compatible backend contracts but can use different persistence implementations.

## Flutter mobile

- SQLite/Drift.
- Persistent local outbox.
- Reactive local database.
- Platform-managed background opportunities.
- Local media cache.
- Device-backed encryption.

## Web

- IndexedDB.
- Persistent browser outbox.
- Browser-compatible encryption.
- WebSocket/foreground synchronization.
- Browser-managed media cache.

Both clients must use compatible:

- Message identifiers.
- Operation identifiers.
- Synchronization cursors.
- Server ordering.
- Protocol versions.
- Encryption metadata.
- Error semantics.
- API contracts.

Do not force the web application to use Flutter's implementation.

Do not break existing web clients during migration.

---

# 19. STACKED PROJECT STRUCTURE

Adapt the following structure to the existing application:

lib/
  app/
    app.dart
    app.locator.dart
    app.router.dart
    app.logger.dart
    app.initializer.dart

  core/
    database/
      app_database.dart
      migrations/
      tables/
      daos/

    network/
      api_client.dart
      connectivity_service.dart
      network_monitor.dart

    security/
      secure_storage_service.dart
      database_encryption.dart
      cryptography/
      device_identity_service.dart

    background/
      background_task_service.dart
      notification_service.dart

  services/
    authentication/
    messaging/
    synchronization/
    stories/
    groups/
    media/
    calls/
    backup/
    devices/

  data/
    local/
    remote/
    repositories/

  domain/
    entities/
    models/
    repositories/
    use_cases/
    enums/

  ui/
    views/
      authentication/
      onboarding/
      conversations/
      chat/
      stories/
      story_viewer/
      create_story/
      groups/
      profiles/
      devices/
      backup/

    common/
      widgets/
      components/

Use Stacked dependency injection.

Long-lived services must be application-level singletons or appropriately scoped services.

Never create a separate synchronization engine for every ViewModel.

Keep ViewModels focused on presentation and user interactions.

---

# 20. APPLICATION STARTUP

For returning users:

1. Initialize Flutter.
2. Initialize secure storage.
3. Load local session.
4. Unlock local database.
5. Load device identity.
6. Initialize repositories.
7. Render cached conversations and Stories.
8. Start synchronization coordinator.
9. Validate server session.
10. Perform lightweight bootstrap when necessary.
11. Push pending operations.
12. Pull remote changes.
13. Apply transactions locally.
14. Continue synchronization.

For new users:

1. Email entry.
2. OTP verification.
3. Account discovery or creation.
4. Device registration.
5. Cryptographic identity initialization.
6. Database initialization.
7. Backup discovery.
8. Optional restoration.
9. Initial synchronization.
10. Enter messaging application.

Never block local data rendering while waiting for network bootstrap.

---

# 21. MIGRATION STRATEGY

This is an existing application.

Do not delete existing functionality before the replacement is verified.

Implement a controlled migration:

1. Audit existing data models.
2. Map existing conversations.
3. Map existing messages.
4. Map groups.
5. Map Stories if already implemented.
6. Preserve IDs wherever possible.
7. Preserve timestamps.
8. Preserve attachments.
9. Preserve read/delivery states.
10. Preserve cryptographic compatibility.
11. Create database migrations.
12. Perform initial synchronization.
13. Switch screens to local database streams.
14. Introduce persistent outbox.
15. Introduce incremental synchronization.
16. Remove obsolete repeated-fetch behavior after verification.

Never accidentally duplicate historical messages.

Never silently discard pending outgoing operations.

Do not assume legacy encryption is compatible with the new implementation.

---

# 22. PERFORMANCE AND STORAGE

Optimize for:

- Large conversation lists.
- Large message histories.
- Large story feeds.
- Multiple story segments.
- Large media files.
- Pagination.
- Reactive database queries.
- Efficient indexing.
- Bounded synchronization batches.
- Attachment caching.
- Memory efficiency.
- Database transaction performance.

Use local pagination for historical messages.

Use lazy media downloading.

Use efficient story preloading.

Do not load all stories and all messages into memory.

Do not block the Flutter UI isolate with expensive operations.

Profile real Android and iOS devices.

---

# 23. ERROR HANDLING AND RECOVERY

Handle:

- Offline.
- Backend unavailable.
- Expired authentication.
- Revoked device.
- Database locked.
- Database corruption.
- Encryption failure.
- Invalid cryptographic session.
- Synchronization conflicts.
- Upload failure.
- Download failure.
- Story expiration.
- Unauthorized story access.
- Backup corruption.
- Unsupported protocol version.
- Permanent operation rejection.

Temporary failures must not cause data loss.

Provide retry and recovery mechanisms.

Never log:

- Plaintext messages.
- Plaintext story content.
- Private cryptographic keys.
- OTP codes.
- Authentication tokens.
- Backup recovery secrets.

---

# 24. AUTOMATED TESTING

Implement meaningful tests for every major subsystem.

## Database

- Message persistence.
- Conversation persistence.
- Story persistence.
- Story expiration.
- Group relationships.
- Database migrations.
- Transaction rollback.
- Outbox atomicity.
- Cursor persistence.

## Messaging

- Offline sending.
- Message editing.
- Deletion.
- Reactions.
- Replies.
- Delivery receipts.
- Duplicate prevention.

## Stories

- Story creation.
- Text stories.
- Image stories.
- Video stories.
- Audience restrictions.
- Offline publication queue.
- Story synchronization.
- Story viewing.
- Duplicate view prevention.
- Story expiration.
- Story deletion.
- Story reactions.
- Story replies.
- Viewer privacy.
- Media download behavior.

## Synchronization

- Initial synchronization.
- Incremental synchronization.
- Offline queueing.
- Reconnection.
- Duplicate operations.
- Idempotency.
- Interrupted push.
- Interrupted pull.
- Pagination.
- Cursor recovery.
- Concurrent synchronization.
- Conflict resolution.

## Authentication

- OTP request.
- Invalid OTP.
- Expired OTP.
- Reused OTP.
- Deep-link verification.
- New account.
- Existing account.
- Expired session.
- Device revocation.

## Security

- Unauthorized device.
- Invalid encrypted payload.
- Key rotation.
- Revoked device.
- Backup integrity.
- Invalid recovery credentials.
- Attachment encryption.
- Story encryption.
- Audience authorization.

## Integration

Test the following complete scenarios:

### Scenario A: Offline messaging

1. Disable internet.
2. Open application.
3. Open existing conversation.
4. Send message.
5. Kill application.
6. Reopen application.
7. Confirm message remains.
8. Restore internet.
9. Confirm synchronization.
10. Confirm no duplicates.

### Scenario B: Stories

1. Disable internet.
2. Create a text story.
3. Create an image story.
4. Confirm both are locally persisted.
5. Confirm they show pending publication.
6. Restore internet.
7. Confirm media upload.
8. Confirm publication.
9. Synchronize to another authorized user.
10. View the story.
11. Confirm view synchronization.
12. Verify audience restrictions.
13. Verify expiration behavior.

### Scenario C: Multi-device

1. Authenticate on device A.
2. Authenticate and authorize device B.
3. Verify device identity.
4. Send messages from A.
5. Synchronize B.
6. Verify delivery.
7. Revoke B.
8. Confirm revoked access is denied.

### Scenario D: Backup

1. Enable backup.
2. Create messages and stories.
3. Create encrypted backup.
4. Install on a new device.
5. Authenticate.
6. Discover backup.
7. Restore.
8. Verify supported historical content.
9. Resume synchronization.

---

# 25. BACKEND IMPLEMENTATION REQUIREMENTS

Inspect actual backend code before modifying anything.

The backend must support the mobile synchronization architecture.

Required capabilities:

## Authentication

- Email OTP.
- Verification challenges.
- Deep-link token exchange.
- Session management.
- Refresh tokens.

## Devices

- Device registration.
- Device revocation.
- Public key publication.
- Device authorization.

## Messaging

- Encrypted message persistence.
- Message routing.
- Operation deduplication.
- Delivery tracking.
- Read receipts.
- Group messaging.

## Stories

- Story publication.
- Story media authorization.
- Audience validation.
- Story synchronization.
- Story views.
- Story reactions.
- Expiration enforcement.
- Story deletion.

## Synchronization

- Push operations.
- Pull operations.
- Server cursors.
- Pagination.
- Idempotency.
- Durable acknowledgements.
- Change logs.

## Media

- Secure upload sessions.
- Secure download sessions.
- Encrypted storage.
- Integrity validation.
- Access authorization.

## Backup

- Encrypted backup storage.
- Backup metadata.
- Backup discovery.
- Restore authorization.
- Backup deletion and retention.

## Notifications

- Push notifications.
- Synchronization signals.
- Story notifications.
- Call notifications.
- Device security notifications.

All backend contracts must be documented with exact request/response schemas, authentication, authorization, errors, idempotency and pagination.

---

# 26. IMPLEMENTATION ROADMAP

Implement in controlled phases.

## Phase 0 — Existing architecture audit

Inspect Flutter, Stacked, backend, database, messaging, Stories, security and authentication.

Produce the migration plan.

## Phase 1 — Local database foundation

Implement Drift, tables, DAOs, migrations and repositories.

Move conversation, message and Stories rendering to local data.

## Phase 2 — Offline messaging

Implement transactional outbox, local message creation, delivery states and offline attachments.

## Phase 3 — Synchronization infrastructure

Implement cursor-based push/pull, idempotency, retry, inbox processing, connectivity and recovery.

## Phase 4 — Authentication and device management

Implement email OTP, deep links, device registration, device identities and revocation.

## Phase 5 — End-to-end encryption

Integrate audited encryption implementations, per-device sessions, group encryption and encrypted media.

## Phase 6 — Stories

Implement story creation, audience management, publication, viewing, reactions, replies, viewers, expiration and synchronization.

Integrate Stories into the same local-first architecture.

## Phase 7 — Groups and advanced messaging

Complete group administration, edits, reactions, replies, forwarding, receipts and advanced message features.

## Phase 8 — Media and calls

Complete media synchronization, voice messages, WebRTC signaling and call history.

## Phase 9 — Backup and restoration

Implement optional encrypted backups and recovery.

## Phase 10 — Production hardening

Complete security testing, performance optimization, migrations, lifecycle testing, monitoring and release validation.

---

# 27. DEVELOPMENT RULES

Follow these rules throughout implementation.

1. Inspect before modifying.
2. Preserve existing Stacked architecture.
3. Do not replace the entire application.
4. Do not redesign unrelated UI.
5. Do not create fake synchronization.
6. Do not create mock encryption and call it secure.
7. Do not create undocumented backend assumptions.
8. Do not perform full message-history fetching when opening conversations.
9. Do not perform full story-feed fetching when opening Stories.
10. Do not put synchronization logic inside ViewModels.
11. Do not create one sync engine per screen.
12. Do not introduce custom cryptographic protocols.
13. Do not destroy existing user data.
14. Do not break web clients unnecessarily.
15. Do not leave empty scaffolding and call it complete.
16. Do not silently skip Stories.
17. Do not silently skip groups or attachments.
18. Do not remove existing working features.
19. Do not log sensitive information.
20. Do not introduce unnecessary dependencies.

After each phase:

- Run dart format.
- Run flutter analyze.
- Run relevant automated tests.
- Verify Stacked dependency injection.
- Verify routing.
- Verify database migrations.
- Verify application startup.
- Fix introduced errors.

If a backend capability is missing, document the exact requirement and implement the client-side foundation safely without pretending the integration works.

---

# 28. REQUIRED DELIVERABLES

Deliver actual code changes, not only architectural documentation.

Required outputs:

1. Existing architecture audit.
2. Updated architecture documentation.
3. Drift database schema.
4. Database migrations.
5. DAO implementations.
6. Repository interfaces.
7. Repository implementations.
8. Domain entities and use cases.
9. Local-first conversation implementation.
10. Local-first chat implementation.
11. Offline messaging implementation.
12. Persistent outbox.
13. Persistent inbox.
14. Bidirectional synchronization engine.
15. Cursor management.
16. Retry and recovery policies.
17. Email OTP integration.
18. Deep-link configuration.
19. Device registration.
20. Device security foundation.
21. E2EE integration.
22. Group messaging integration.
23. Complete Stories implementation.
24. Story audience and privacy.
25. Story viewing and reactions.
26. Story expiration.
27. Media synchronization.
28. Push notification integration.
29. Call signaling integration.
30. Profile synchronization.
31. Backup and restoration foundation.
32. Stacked service registrations.
33. Application startup changes.
34. Backend API contracts.
35. Migration documentation.
36. Automated tests.
37. Manual test instructions.
38. Updated README and developer documentation.

---

# 29. DEFINITION OF DONE

The architecture is not complete until:

- Existing users can open the application offline.
- Cached conversations display immediately.
- Cached messages display immediately.
- Cached Stories display immediately.
- Opening a conversation does not fetch its entire history.
- Opening Stories does not fetch the entire feed.
- Messages can be sent offline.
- Stories can be created offline and published later.
- Outgoing operations survive application termination.
- Synchronization resumes after connectivity restoration.
- Incoming messages and Stories are persisted locally.
- Duplicate operations are prevented.
- Cursors are reliable.
- Authentication uses email OTP.
- Deep links work on Android and iOS.
- Devices have individual cryptographic identities.
- Unauthorized devices cannot access protected content.
- End-to-end encryption works with authorized devices.
- Groups synchronize correctly.
- Story audience restrictions are enforced by the backend.
- Story views and reactions synchronize correctly.
- Story expiration is enforced by the backend.
- Media synchronization is reliable.
- Optional encrypted backup works.
- Restoration works with the appropriate recovery credentials.
- Existing features remain functional.
- Web clients remain compatible with shared backend contracts.
- Automated tests pass.
- Flutter application builds successfully.
- Documentation is updated.

---

# 30. FIRST EXECUTION INSTRUCTION

Start immediately by auditing the existing repository.

Identify the actual implementation of every feature covered in this specification, especially:

- Authentication.
- Conversations.
- Messages.
- Stories.
- Groups.
- Media.
- Calls.
- Profiles.
- Devices.
- Encryption.
- Synchronization.
- Backup.

Produce the audit report and a migration plan based on the actual project.

Then begin Phase 1.

Do not start by redesigning the UI.

Do not rebuild working modules without justification.

Do not stop after producing an architecture document.

Implement the system incrementally, verify every phase and maintain a runnable application.

If the backend repository is available, inspect and modify it alongside the Flutter application. If it is not available, produce precise backend contracts and explicitly identify the backend work required.

**FINAL OBJECTIVE: BUILD A COMPLETE NATIVE MOBILE MESSAGING SYSTEM USING FLUTTER + STACKED, WITH LOCAL-FIRST PERSISTENCE, OFFLINE-FIRST MESSAGING, STORIES, GROUPS, MEDIA, CALLS, EMAIL OTP AUTHENTICATION, DEVICE-LEVEL SECURITY, END-TO-END ENCRYPTION, BIDIRECTIONAL SYNCHRONIZATION AND OPTIONAL ENCRYPTED BACKUP.**

This must be a real, reliable mobile messaging architecture, not a web application experience wrapped inside Flutter.
---

# 31. ADDITIONS FOR ODDSCLUB (what this prompt does not cover)

Added on 2026-12-14 (updated the same day: no guests in the mobile app) after comparing this prompt with the real project (`apps/api`, `apps/web`, `apps/mobile`). Sections
1–30 are generic; this section lists what they miss or contradict for TalkBie. Where it conflicts with them, it needs
the owner's decision before implementation (31.1).

## 31.1 Decisions the owner must take first

1. **Which conversations are end-to-end encrypted.** TalkBie is mostly public: the lounge and the match rooms are
   open to every member (and, on the website, to guests), the team moderates every room, the server checks every message
   (links, promo codes, scams, banned words, caps, slow mode), reports keep a copy of the reported text for the team,
   the website shows the same chats, and notifications show a preview. None of this can work on content the server
   cannot read. Proposal: E2EE only for **private member-to-member chats** (and later, optionally, private groups that
   opt in); public rooms, channels, match rooms, the lounge and the help chat with the team stay server-readable and
   moderated. Decide this before any encryption work.
2. **Sign-in.** Today: email + password, team accounts through the back office, password resets approved by the team.
   Choose: OTP only, or OTP added next to passwords (recommended: add it, keep passwords during the migration). Team
   (staff) sign-in stays as it is.
3. **Email provider.** The server sends no email today (no email adapter configured). OTP needs one (e.g. Resend,
   Postmark, Amazon SES, or SMTP), a sending domain with SPF / DKIM / DMARC on Cloudflare DNS, and its cost.
4. **Scope order.** This prompt asks for everything at once (local database, sync, OTP, devices, E2EE, stories, calls,
   backup). Agree the order and what ships first (31.12).
5. **What "contacts" means for story audiences.** TalkBie has no phone contacts. Proposal: contacts = members I have
   an accepted private chat with; "everyone" = all signed-in members; plus "selected members".

## 31.2 What already exists and must be kept (not listed in this prompt)

The rebuild must keep, store locally and synchronise these working features:

- **Rooms:** the lounge (with "team only" posting), match rooms (one per match on the board; they appear and disappear
  with the board; goal / card rows posted by the football sync), groups and channels (join modes, join questions and
  answers, requests, invitations, invite links, co-admins, blocked words, read-before-joining, forwarding rule, media
  rule: who may see pictures / voice and whether they may be saved), the help chat with the team, private chats with
  requests (ask first / anyone / nobody) and blocking.
- **No guests in the mobile app (owner, 2026-12-14):** the app requires an account. The welcome screen's "continue
  without an account", the guest chat list (guest card, guest menu), guest gates and "sign in to see this" media locks
  are removed from the app. The **website keeps guests** (reading the lounge and match rooms), so the server keeps
  supporting signed-out readers; only the app drops them.
- **The team:** help-chat inbox, report counts, mute / unmute members, delete any message, remove from groups.
- **Message features:** replies, reactions (one per person), forwarding (≤ 5 chats), editing (48 h), deleting, reports
  with a reason, pinned / archived chats, folders, saved messages (on the phone), mentions, stickers (team and own,
  in photos and as messages), photos with editor and albums, voice messages, media retention (expired files),
  slow mode, house rules acceptance, read / delivered receipts, typing and presence.
- **Match features:** match stats, line-ups, timeline, odds, predictions and points, my teams, travel through the
  match, goal moment, catch-up, spoiler shield.
- **Account:** profile, privacy, notification settings, appearance, language (en / fr; texts come from the server),
  take a break, data and storage, update required, delete account.

The local database (section 5) needs tables for these too: groups' questions / answers / requests / invitations,
chat requests, folders, pins, archive, predictions cache, match cache, saved messages, recent stickers, drafts.

## 31.3 The real transport and the real backend

- The backend is **Payload CMS 3 on Next.js with MongoDB**, one long-running API process (live connections are held
  in memory; several processes need `REDIS_URL`, `docs/SCALING.md`). Real time is **Server-Sent Events**
  (`/chat-api/stream`: `hello` then events) plus JSON actions (`POST /chat-api/<action>`), not WebSockets. The sync
  design must extend this (or add a WebSocket deliberately), and keep the website working on it.
- **There is no server change log or cursor today.** Messages are ordered by time and paged with `history` (before a
  timestamp). Cursor-based sync needs, on the server: a per-conversation (or global) monotonic **sequence number**
  given by a counter document (ObjectId / clock order is not safe across processes), a change log for edits,
  deletions, reactions, membership and settings, and `pull?since=<cursor>` per stream. This is new backend work.
- **Idempotency today:** only `clientId` echo on sends. Operation ids must become a server-side unique key for every
  mutating action.
- **Encryption at rest** (`docs/ENCRYPTION.md`: per-conversation keys under `CHAT_MASTER_KEY`) protects stored text on
  the server. Keep it for server-readable rooms; it is not end-to-end and must not be described as such.
- **Media:** files are on Cloudflare R2; the server turns photos into WebP and makes thumbnails, checks voice files
  and sizes, and applies the room's media rule. With E2EE media (private chats only) the server can do none of that:
  the client must make thumbnails, and size limits must be checked on the encrypted size.

## 31.4 Public rooms and local-first

- Do not sync the full history of big public rooms. Keep a bounded cache per room (e.g. the last 200–500 messages)
  and page older ones on demand; match rooms can be dropped from the cache some days after the match.
- Every app user is signed in, so every app has an account, a device and a local database from the first screen:
  no guest cache or read-only mode to design. Signed-out reading stays a website-only path on the server.
- Permissions are server-authoritative and change at any time (mute, ban, role changes, group rules, slow mode,
  "team only" lounge). Local data must be re-validated by the server on every queued operation; rejected queued
  operations show as failed with the server's reason (as today).

## 31.5 Push notifications in detail

- Existing: web push (VAPID) works; FCM / APNs channels exist on the server but the app is not connected (needs the
  owner's Firebase project and Apple push key).
- E2EE previews need an **iOS Notification Service Extension** (and Android data messages) to decrypt on the device;
  otherwise E2EE chats can only say "New message".
- Calls need **VoIP push (PushKit)** with **CallKit** on iOS and a full-screen intent / ConnectionService on Android.

## 31.6 Calls: the infrastructure behind them

WebRTC needs **TURN servers** (e.g. coturn or a provider) for most mobile networks, and group / video calls need an
**SFU** (e.g. LiveKit). These are separate servers with running costs; the API process does not do media. Also a
"who can call me" setting (designed, not built) and call history.

## 31.7 Video (stories, messages)

Video needs new packages (picking, compression, playback), upload size limits, transcoding or a max length, and more
R2 storage. Decide limits (e.g. 30 s stories, 2 min messages, 720p) before building.

## 31.8 Web client

The website's chat (`apps/web`, `engine.ts`) is a large hand-written client on SSE. Every protocol change (cursors,
operation ids, new message kinds, E2EE for private chats) must ship there too, or be versioned so it keeps working.
E2EE on the web also means key storage in the browser (IndexedDB, non-extractable keys) and a way to link a browser
as a device.

## 31.9 Store, legal and moderation

- **Gambling content:** the app shows odds and partner bookmakers. Apple (guideline 5.3) and Google Play have rules
  for gambling-related apps (age rating 18+, licences, country availability). Check them before submitting.
- **Encryption export:** shipping E2EE means declaring encryption on App Store Connect
  (`ITSAppUsesNonExemptEncryption`) and possibly US export classification.
- **Privacy labels / data safety forms**, a privacy policy page, in-app account deletion (done), data export
  ("Download my data", designed, not built).
- **Moderation with E2EE:** a report from an E2EE chat must send the reported messages' decrypted text from the
  reporter's device, or the team cannot act on it.

## 31.10 Rollout, versions and operations

- Keep the current app version working while the new protocol rolls out: version the API, use the existing minimum
  app version (back office → Chat settings → Mobile app) only when the old protocol is switched off.
- Migration of existing data: messages are stored server-side (with at-rest encryption), so the first sync of the new
  app downloads a bounded recent window per conversation, not the full history.
- Monitoring and crash reporting (e.g. Sentry / Crashlytics), sync error metrics, and an admin view of failed
  operations.
- Device tests: the simulator end-to-end tests froze several times; real Android and iOS devices (and CI) are needed
  for this scope.

## 31.11 Known build issue (2026-12-14)

The Android build fails in `permission_handler_android` 14.1.1 (`build.gradle.kts`: `kotlin { compilerOptions … }`
not resolved) with the project's current Gradle / Kotlin setup. iOS builds. Fix before any device testing.

## 31.12 Proposed order for TalkBie

1. Fix the Android build; remove guest mode from the app (31.2); deploy what is built; test on real phones.
2. Server foundations: sequence numbers, change log, operation ids, `pull` per stream (keeping SSE and the website).
3. Mobile local database (Drift) for rooms, messages, profiles and the existing features; screens read from it;
   persistent outbox (today's send queue moves into it).
4. Push (FCM / APNs) as sync signals.
5. Email OTP next to passwords (needs the email provider).
6. Stories (needs video decisions).
7. Devices and E2EE for private chats only (after 31.1-1 is decided).
8. Calls (needs TURN / SFU).
9. Encrypted backup.

Progress (2026-12-14): step 1 done in code (Android build fixed by the owner's `permission_handler ^11.3.1`; guest mode
removed from the app); the full Android build and phone tests wait for the deploy. Step 2 done on the server (one
global `pull` per account, `sync`, rather than one per stream; see docs/CHAT-MOBILE-API.md §8.10); not deployed.
Server side of steps 4–9 also done (owner's choices: code sign-in with one device per account and an optional two-step
password; SMTP; E2EE for private chats and private groups; 1-to-1 voice + video calls): sign-in by code and devices,
E2EE keys / sealed messages / encrypted files / sender-key boxes, stories, calls (signalling, history, TURN), encrypted
backup; push for calls. See CHAT-MOBILE-API §8.11–8.16. The apps (step 3 onward) still have to use them.
Progress (2026-12-15): the remaining server items are done too: the sign-in link of the email (§9, with the website's
App Links / Universal Links files), story privacy (except, hide, mute), story notifications, encrypted stories for
contacts / chosen people, video and document messages, link previews, SHA-256 checks on encrypted files and backups,
and message edit history (CHAT-MOBILE-API §8.11–8.17). Not deployed. Next: step 3 on the phone.
Progress (2026-12-15, later): step 3 started on the phone. A Drift database (messages, profiles, send queue, sync
position) and the sync engine (`SyncService`): what I send is written to the queue first (with its photo or recording)
and sent with an opId, waits while offline and goes by itself (start-up, back online, app resumed, a new `hello`); the
server's changes come from `sync` and are saved with the cursor in one transaction; `reset` asks a new `hello`. The
chat list and conversations still read ChatService, which now fills itself from the database too (offline start,
older messages offline). Then: the kept `hello` (the list: rooms, groups, requests, me) moved from preferences into
the database, updated by each `sync` page in the same transaction; reactions, edits and deletions go through the
queue with opIds too (shown at once, kept across a restart, undone when refused). Decision: screens keep reading
ChatService (one reactive state filled from the database and the stream) rather than database streams directly, so
no state is built twice (owner-approved). Copies of a message are reconciled by id (clientId for mine on their way)
and the server's change stamp `up`: an older copy never replaces a newer one, on screen or in the database; my
queued changes are applied again on top. Delete for everyone is not queued: it waits for the server's answer;
delete for me is on this phone only, at once (database version 2). Settings changes (profile, chat-prefs, folders, my-teams, pm-policy) go through the queue too
(done). Step 3 is done; the stories / calls / E2EE / backup tables come with those screens.
Progress (2026-12-15, sign-in): code sign-in on the phone (email → code by email or on the account's other device →
two-step password if set, or the name of a new account), the sign-in link of the email opens the app (App Links /
Associated Domains set up; the site host is a build setting), a code asked elsewhere can be refused, being signed in
on another device signs this phone out. Owner's choice: the member password screens (sign in with password, create
account, forgot / reset) are gone from the app; back-office accounts keep a small "Team sign-in" (email + password).
Then the Security screen (J10): two-step on / change / off, stop a pending removal, this phone and the earlier devices.
Next: E2EE (step 7).
