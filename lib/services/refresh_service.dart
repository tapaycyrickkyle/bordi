import 'package:flutter/foundation.dart';

enum RefreshTarget { rooms }

class RefreshService {
  RefreshService._();

  static final ValueNotifier<int> activeTabNotifier = ValueNotifier<int>(0);
  static final Set<RefreshTarget> _staleTargets = <RefreshTarget>{};

  static void setActiveTab(int index) {
    activeTabNotifier.value = index;
  }

  static void markStale(RefreshTarget target) {
    _staleTargets.add(target);
  }

  static void markMany(Iterable<RefreshTarget> targets) {
    _staleTargets.addAll(targets);
  }

  static bool consume(RefreshTarget target) {
    return _staleTargets.remove(target);
  }
}
