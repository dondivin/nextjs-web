import 'package:stacked/stacked.dart';

import '../../../app/app.locator.dart';
import '../../../services/call_service.dart';
import '../../common/oc_contacts.dart';
import '../../common/oc_form_model.dart';

/// New call (WhatsApp's "New call"): my contacts, each with a voice and a video button.
class NewCallViewModel extends ReactiveViewModel with OcTexts, OcContacts {
  final _calls = locator<CallService>();

  void voice(String uid) => _calls.start(uid);
  void video(String uid) => _calls.start(uid, video: true);
}
