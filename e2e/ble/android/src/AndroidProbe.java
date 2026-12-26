package mochi.probe.android;

import java.util.ArrayList;
import java.util.Collections;
import java.util.EnumMap;
import java.util.EnumSet;
import java.util.List;

/**
 * Offline only. Every permission, service observation and timestamp is synthetic.
 * There is no Bluetooth, network, persistent storage or runtime permission API.
 */
final class AndroidProbe {
    enum Gate {
        USER_SELECTED, CONNECT_CONSENT, READ_CONSENT, OS_PERMISSION, BLUETOOTH_ON,
        FOREGROUND_START, NOTIFICATIONS_ENABLED
    }
    enum Phase { FOREGROUND, LOCKED, BACKGROUND }
    enum Service { CONNECTED_DEVICE_RUNNING, NOT_RUNNING, START_DENIED, KILLED }

    /** Object identity avoids reusing a stale generation after process recreation. */
    static final class Subscription {
        private Subscription() {}
    }

    /** No measurement payload passes through this simulated asynchronous bridge. */
    static final class Receipt {
        private final Subscription subscription;
        private final Counters origin;
        private boolean consumed;

        private Receipt(Subscription subscription, Counters origin) {
            this.subscription = subscription;
            this.origin = origin;
        }
    }

    private static final class Counters {
        final List<Long> intervals = new ArrayList<>();
        Long firstWaitMs, lastSegmentWaitMs;
        int valid, bridged, malformed, noContact, zeroReading, energyFields;

        boolean accept(byte[] frame, long nowMs, long startMs, long lastValidMs) {
            HeartRateMeasurement value = HeartRateMeasurement.decode(frame);
            if (value == null) {
                malformed++;
                return false;
            }
            if (value.energyKj != null) energyFields++;
            if (value.contact == HeartRateMeasurement.Contact.ABSENT) {
                noContact++;
                return false;
            }
            if (value.bpm == 0) {
                zeroReading++;
                return false;
            }
            if (lastValidMs < 0) {
                lastSegmentWaitMs = nowMs - startMs;
                if (firstWaitMs == null) firstWaitMs = lastSegmentWaitMs;
            } else {
                intervals.add(nowMs - lastValidMs);
            }
            valid++;
            return true;
        }
    }

    /** Only aggregate data leaves the probe. Null means no sample or no approved limit. */
    static final class Report {
        final int valid, bridged, malformed, noContact, zeroReading, energyFields;
        final Long firstWaitMs, lastSegmentWaitMs, p50Ms, p95Ms, maxMs;
        final Integer gapCount;

        private Report(Counters segment, Long gapLimitMs) {
            valid = segment.valid;
            bridged = segment.bridged;
            malformed = segment.malformed;
            noContact = segment.noContact;
            zeroReading = segment.zeroReading;
            energyFields = segment.energyFields;
            firstWaitMs = segment.firstWaitMs;
            lastSegmentWaitMs = segment.lastSegmentWaitMs;
            List<Long> sorted = new ArrayList<>(segment.intervals);
            Collections.sort(sorted);
            p50Ms = nearestRank(sorted, 50);
            p95Ms = nearestRank(sorted, 95);
            maxMs = nearestRank(sorted, 100);
            if (gapLimitMs == null) {
                gapCount = null;
            } else {
                int count = 0;
                for (long interval : sorted) if (interval > gapLimitMs) count++;
                gapCount = count;
            }
        }

        private static Long nearestRank(List<Long> sorted, int percentile) {
            if (sorted.isEmpty()) return null;
            int index = (int) ((sorted.size() * (long) percentile - 1) / 100);
            return sorted.get(index);
        }
    }

    private final EnumMap<Phase, Counters> regular = new EnumMap<>(Phase.class);
    private final EnumMap<Phase, Counters> saving = new EnumMap<>(Phase.class);
    private Subscription active;
    private Phase currentPhase;
    private boolean savingPower;
    private Counters current;
    private long startMs, lastValidMs;
    private long lastEventMs = -1;

    synchronized Subscription subscribe(EnumSet<Gate> gates, int service, int characteristic,
                                        long nowMs) {
        // Reconnect always requires a fresh explicit foreground request.
        active = null;
        if (gates == null || !gates.containsAll(EnumSet.allOf(Gate.class))
                || service != 0x180d || characteristic != 0x2a37 || nowMs < 0
                || nowMs < lastEventMs) return null;
        active = new Subscription();
        startSegment(Phase.FOREGROUND, false, nowMs);
        return active;
    }

    private void startSegment(Phase phase, boolean powerSaver, long nowMs) {
        currentPhase = phase;
        savingPower = powerSaver;
        EnumMap<Phase, Counters> phases = powerSaver ? saving : regular;
        current = phases.get(phase);
        if (current == null) {
            current = new Counters();
            phases.put(phase, current);
        }
        startMs = nowMs;
        lastValidMs = -1;
        lastEventMs = nowMs;
    }

    synchronized boolean transition(Subscription token, Phase phase, Service service,
                                    boolean powerSaver, long nowMs) {
        if (active == null || token != active) return false;
        // Conservative probe policy: never assume background service eligibility.
        if (phase == null || service == null || service == Service.KILLED
                || service == Service.START_DENIED
                || (phase != Phase.FOREGROUND && service != Service.CONNECTED_DEVICE_RUNNING)) {
            active = null;
            return false;
        }
        if (nowMs < lastEventMs) return false;
        if (phase != currentPhase || powerSaver != savingPower) {
            startSegment(phase, powerSaver, nowMs);
        }
        lastEventMs = nowMs;
        return true;
    }

    synchronized Receipt onNotification(Subscription token, byte[] frame, long nowMs) {
        if (active == null || token != active || nowMs < lastEventMs) return null;
        lastEventMs = nowMs;
        if (!current.accept(frame, nowMs, startMs, lastValidMs)) return null;
        lastValidMs = nowMs;
        return new Receipt(active, current);
    }

    synchronized boolean acknowledge(Receipt receipt) {
        if (active == null || receipt == null || receipt.subscription != active
                || receipt.consumed) return false;
        receipt.consumed = true;
        receipt.origin.bridged++;
        return true;
    }

    // Revoke, disconnect, Bluetooth off, account switch and process death invalidate callbacks.
    synchronized void stop(Subscription token) {
        if (active != null && token == active) active = null;
    }

    synchronized Report report(Phase phase, boolean powerSaver, Long gapLimitMs) {
        if (gapLimitMs != null && gapLimitMs <= 0) {
            throw new IllegalArgumentException("Expected a positive gap limit");
        }
        Counters segment = (powerSaver ? saving : regular).get(phase);
        return new Report(segment == null ? new Counters() : segment, gapLimitMs);
    }
}
