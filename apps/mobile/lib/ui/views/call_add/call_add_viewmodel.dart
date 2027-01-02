import 'dart:async';

import 'package:stacked/stacked.dart';
import 'package:stacked_services/stacked_services.dart';

import '../../../app/app.locator.dart';
import '../../../services/call_service.dart';
import '../../../services/group_call_service.dart';
import '../../common/oc_contacts.dart';
import '../../common/oc_form_model.dart';

/// Who to add to the call on this phone: my contacts who aren't in it. The call goes on meanwhile; when it is over, this
/// page closes by itself.
class CallAddViewModel extends ReactiveViewModel with OcTexts, OcContacts {
  final _calls = locator<CallService>();
  final _nav = locator<NavigationService>();

  @override
  List<ListenableServiceMixin> get listenableServices => [chat, _calls, locator<GroupCallService>()];

  /// in the order they were chosen
  final chosen = <String>[];
  bool _closed = false;

  @override
  bool leavesOut(String uid) => _calls.inCall.contains(uid);

  /// how many more fit in (I take a place too)
  int get left => GroupCallService.maxPeople - 1 - _calls.inCall.length - chosen.length;
  bool get full => left <= 0;
  String get fullLine => t('gcall.err.full', {'n': GroupCallService.maxPeople});

  void toggle(String uid) {
    if (!chosen.remove(uid) && !full) chosen.add(uid);
    rebuildUi();
  }

  void add() {
    if (_closed || chosen.isEmpty) return;
    _closed = true;
    _nav.back();
    unawaited(_calls.addPeople([...chosen]));
  }

  @override
  void notifyListeners() {
    chosen.removeWhere(leavesOut);   // (somebody else added them meanwhile)
    if (!_calls.busy && !_closed) {
      _closed = true;
      scheduleMicrotask(_nav.back);
    }
    super.notifyListeners();
  }
}
