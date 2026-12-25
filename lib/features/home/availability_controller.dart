import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/providers.dart';

class AvailabilityController extends StateNotifier<bool> {
  AvailabilityController(this._ref) : super(false);
  final Ref _ref;
  bool _busy = false;
  Future<void> ensureOnline() async {
    if (_busy) return;
    _busy = true;
    try {
      await _ref.read(orderRepositoryProvider).setAvailability(true);
      if (mounted) state = true;
    } catch (_) {
      if (mounted) state = false;
    } finally {
      _busy = false;
    }
  }
}

final availabilityControllerProvider =
    StateNotifierProvider<AvailabilityController, bool>(
      (ref) => AvailabilityController(ref),
    );
