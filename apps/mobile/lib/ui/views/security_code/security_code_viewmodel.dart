import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../services/chat_service.dart';
import '../../../services/e2ee_service.dart';
import '../../common/oc_form_model.dart';

/// Shows the 60-digit security code for a private chat and lets the member mark it verified.
class SecurityCodeViewModel extends ReactiveViewModel with OcTexts {
  SecurityCodeViewModel({required this.uid});

  final String uid;
  final _e2ee = locator<E2eeService>();
  final _chat = locator<ChatService>();
  final _nav = locator<NavigationService>();

  String? code;
  bool loading = true;

  String get name => _chat.nameOf(uid);
  bool get verified => _e2ee.verified(uid);

  Future<void> init() async {
    await _e2ee.seenCode(uid);
    code = await _e2ee.securityCode(uid);
    loading = false;
    rebuildUi();
  }

  /// 12 groups of 5 digits
  List<String> get groups {
    final raw = (code ?? '').replaceAll(RegExp(r'\s+'), '');
    if (raw.isEmpty) return const [];
    return [for (var i = 0; i < raw.length; i += 5) raw.substring(i, (i + 5).clamp(0, raw.length))];
  }

  Future<void> toggleVerified() async {
    await _e2ee.setVerified(uid, !verified);
    rebuildUi();
  }

  void close() => _nav.back();
}
