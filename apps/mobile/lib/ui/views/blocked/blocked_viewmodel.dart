import '../../../services/api/generated/api_models.g.dart';
import '../requests/requests_viewmodel.dart';

/// D3b Blocked people: the requests screen's people helpers, plus Unblock.
class BlockedViewModel extends RequestsViewModel {
  Future<void> unblock(ApiPmRel r) => answer(r.uid, ApiChatRespondInputAction.unblock, t('pm.unblockedMine', {'name': name(r.uid)}));
}
