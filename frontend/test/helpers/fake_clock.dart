import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';
import 'package:mochi_fit_sleep/core/time/beijing_clock.dart';

/// Deterministic Beijing/UTC clock and monotonic stopwatch for tests.
class FakeAppClock implements AppClock {
  FakeAppClock({
    DateTime? initialUtc,
    Duration initialMonotonic = Duration.zero,
  })  : _nowUtc = (initialUtc ?? DateTime.utc(2026, 12, 18, 0, 0, 0)).toUtc(),
        _monotonic = initialMonotonic;

  factory FakeAppClock.fromBeijing(
    int year,
    int month,
    int day, [
    int hour = 0,
    int minute = 0,
    int second = 0,
  ]) {
    return FakeAppClock(
      initialUtc: BeijingDateTime.fromDate(year, month, day, hour, minute, second).toUtc(),
    );
  }

  DateTime _nowUtc;
  Duration _monotonic;

  @override
  DateTime nowUtc() => _nowUtc;

  @override
  Duration monotonicElapsed() => _monotonic;

  void advance(Duration delta) {
    _nowUtc = _nowUtc.add(delta);
    _monotonic += delta;
  }

  void setBeijingTime(
    int year,
    int month,
    int day, [
    int hour = 0,
    int minute = 0,
    int second = 0,
  ]) {
    _nowUtc = BeijingDateTime.fromDate(year, month, day, hour, minute, second).toUtc();
  }

  /// Simulates monotonic clock jitter backwards (or pause without wall advance).
  void setMonotonic(Duration nextMonotonic) {
    _monotonic = nextMonotonic;
  }
}

/// Key-value store whose writes always fail with [DeviceStoreException].
class FailingWriteKeyValueStore extends InMemoryKeyValueStore {
  FailingWriteKeyValueStore([super.initialValues]);

  @override
  Future<void> writeString(String key, String value) async {
    throw const DeviceStoreException('Simulated device write failure');
  }
}
