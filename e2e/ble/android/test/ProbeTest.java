package mochi.probe.android;

import java.util.Arrays;
import java.util.EnumSet;
import mochi.probe.android.AndroidProbe.*;
import static mochi.probe.android.AndroidProbe.Phase.*;
import static mochi.probe.android.AndroidProbe.Service.*;

public final class ProbeTest {
    private static final int HRS = 0x180d;
    private static final int HRM = 0x2a37;
    private static final byte[] BASIC = frame(0, 0x48);
    private static final byte[] WIDE = frame(7, 0x2c, 1);
    private static final byte[] FULL = frame(0x1e, 0x48, 0x34, 0x12, 0, 4, 0x80, 3);

    private static void check(boolean result, String name) {
        if (!result) throw new AssertionError(name);
    }

    private static byte[] frame(int... values) {
        byte[] result = new byte[values.length];
        for (int i = 0; i < values.length; i++) result[i] = (byte) values[i];
        return result;
    }

    private static Subscription start(AndroidProbe probe, long nowMs) {
        Subscription sub = probe.subscribe(EnumSet.allOf(Gate.class), HRS, HRM, nowMs);
        check(sub != null, "foreground start");
        return sub;
    }

    private static void decoder() {
        HeartRateMeasurement measurement = HeartRateMeasurement.decode(frame(0, 255));
        check(measurement.bpm == 255 && measurement.energyKj == null
              && measurement.contact == HeartRateMeasurement.Contact.UNKNOWN, "unsigned 8-bit");
        measurement = HeartRateMeasurement.decode(WIDE);
        check(measurement.bpm == 300 && measurement.contact == HeartRateMeasurement.Contact.DETECTED,
              "little endian 16-bit");
        measurement = HeartRateMeasurement.decode(FULL);
        check(measurement.energyKj == 0x1234 && Arrays.equals(measurement.rrTicks, new int[]{1024, 896}),
              "optional fields");
        byte[][] invalid = {null, frame(), frame(0), frame(1, 1), frame(2, 1), frame(3, 1, 1),
                frame(8, 1, 1), frame(0x10, 1), frame(0x10, 1, 1), frame(0x20, 1),
                frame(0x80, 1), frame(0, 1, 1), frame(0x1f, 1, 0, 0, 1, 0, 0, 1)};
        for (byte[] data : invalid) check(HeartRateMeasurement.decode(data) == null, "bad layout");
        byte[] longFrame = new byte[514];
        longFrame[0] = 0x10;
        check(HeartRateMeasurement.decode(longFrame) == null, "oversized attribute");
        // Every flag combination, including truncated fields and trailing bytes.
        for (int flags = 0; flags < 256; flags++) {
            int base = 2 + (flags & 1) + ((flags & 8) == 0 ? 0 : 2);
            for (int size = 1; size <= 12; size++) {
                byte[] data = new byte[size];
                data[0] = (byte) flags;
                boolean allowed = flags < 32 && (flags & 6) != 2;
                boolean fits = flags < 16 ? size == base : size >= base + 2 && (size - base) % 2 == 0;
                check((HeartRateMeasurement.decode(data) != null) == (allowed && fits), "flag matrix");
            }
        }
    }

    private static void permissions() {
        AndroidProbe probe = new AndroidProbe();
        EnumSet<Gate> all = EnumSet.allOf(Gate.class);
        check(probe.subscribe(null, HRS, HRM, 0) == null, "unknown grants");
        check(probe.subscribe(all, HRS, HRM, -1) == null, "negative clock");
        check(probe.subscribe(all, 0x180f, HRM, 0) == null, "wrong service");
        check(probe.subscribe(all, HRS, 0x2a38, 0) == null, "wrong characteristic");
        for (Gate missing : Gate.values()) {
            EnumSet<Gate> partial = EnumSet.copyOf(all);
            partial.remove(missing);
            Subscription old = start(probe, 0);
            check(probe.subscribe(partial, HRS, HRM, 0) == null, "required gate " + missing);
            check(probe.onNotification(old, BASIC, 1) == null, "denial invalidates old token");
        }
        check(probe.onNotification(null, BASIC, 0) == null, "no default subscription");
        Report none = probe.report(FOREGROUND, false, null);
        check(none.valid == 0 && none.p50Ms == null && none.firstWaitMs == null, "no phantom samples");
    }

    private static void lifecycle() {
        AndroidProbe probe = new AndroidProbe();
        for (Service unavailable : new Service[]{START_DENIED, NOT_RUNNING, KILLED, null}) {
            Subscription sub = start(probe, 0);
            check(!probe.transition(sub, BACKGROUND, unavailable, false, 0), "background denied");
            check(probe.onNotification(sub, BASIC, 1) == null, "no background retention");
        }
        Subscription sub = start(probe, 0);
        Receipt pending = probe.onNotification(sub, BASIC, 2);
        check(probe.transition(sub, LOCKED, CONNECTED_DEVICE_RUNNING, false, 3), "lock");
        check(probe.acknowledge(pending) && !probe.acknowledge(pending), "ACK exactly once");
        check(probe.report(FOREGROUND, false, null).bridged == 1, "ACK original phase");
        check(probe.onNotification(sub, BASIC, 8) != null, "locked frame");
        check(probe.transition(sub, BACKGROUND, CONNECTED_DEVICE_RUNNING, false, 9), "background");
        check(probe.onNotification(sub, BASIC, 10) != null, "background frame");
        check(probe.transition(sub, BACKGROUND, CONNECTED_DEVICE_RUNNING, true, 11), "power saver");
        check(probe.onNotification(sub, BASIC, 9000) != null, "power saver frame");
        check(probe.report(BACKGROUND, false, null).valid == 1, "separate background bucket");
        Report saver = probe.report(BACKGROUND, true, null);
        check(saver.p95Ms == null && saver.firstWaitMs == 8989, "no cross-stage interval");
        check(!probe.transition(sub, LOCKED, KILLED, true, 9010), "OS termination");
        check(probe.onNotification(sub, BASIC, 9020) == null, "no auto recovery");
    }

    private static void reconnectAndRevoke() {
        AndroidProbe probe = new AndroidProbe();
        Subscription old = start(probe, 0);
        Receipt pending = probe.onNotification(old, BASIC, 100);
        probe.stop(old);
        check(!probe.acknowledge(pending), "withdrawal drops pending ACK");
        check(probe.onNotification(old, BASIC, 500) == null, "no frames after disconnect");
        Subscription current = start(probe, 30100);
        probe.stop(old);
        check(probe.onNotification(old, BASIC, 31000) == null, "late pre-reconnect event");
        check(!probe.acknowledge(pending), "stale ACK after reconnect");
        check(probe.onNotification(current, BASIC, 30400) != null, "explicit reconnect");
        check(probe.onNotification(current, BASIC, 30300) == null, "monotonic clock");
        Report report = probe.report(FOREGROUND, false, null);
        check(report.valid == 2 && report.maxMs == null && report.lastSegmentWaitMs == 300,
              "disconnect excluded from intervals");
        AndroidProbe recreated = new AndroidProbe();
        Subscription fresh = start(recreated, 0);
        check(!recreated.acknowledge(pending) && recreated.onNotification(current, BASIC, 999) == null,
              "separate account/process");
        check(recreated.onNotification(fresh, frame(0, 0), 1) == null, "zero excluded");
        check(recreated.onNotification(fresh, frame(0x0c, 1, 1, 0), 2) == null, "no contact");
        Report invalid = recreated.report(FOREGROUND, false, null);
        check(invalid.noContact == 1 && invalid.zeroReading == 1 && invalid.energyFields == 1
                && invalid.valid == 0, "energy presence is not an activity sample");
    }

    private static void repeatedWindows() {
        AndroidProbe probe = new AndroidProbe();
        long now = 0;
        for (int round = 0; round < 3; round++) {
            Subscription sub = start(probe, now);
            for (Phase phase : new Phase[]{FOREGROUND, LOCKED}) {
                check(probe.transition(sub, phase, CONNECTED_DEVICE_RUNNING, false, now),
                      "continuous window");
                for (int i = 0; i <= 300; i++) {
                    // 285 shorter intervals and 15 longer ones span exactly five virtual minutes.
                    if (i != 0) now += i <= 285 ? 990 : 1190;
                    check(probe.acknowledge(probe.onNotification(sub, BASIC, now)), "window ACK");
                }
            }
            probe.stop(sub);
            now += 30000;
        }
        for (Phase phase : new Phase[]{FOREGROUND, LOCKED}) {
            Report report = probe.report(phase, false, 990L);
            check(report.valid == 903 && report.bridged == report.valid, "window count parity");
            check(report.p50Ms == 990 && report.p95Ms == 990 && report.maxMs == 1190
                    && report.gapCount == 45, "nearest rank excludes other phases and stops");
        }
    }

    private static Report sharedReplay() {
        AndroidProbe probe = new AndroidProbe();
        Subscription sub = start(probe, 0);
        check(probe.acknowledge(probe.onNotification(sub, BASIC, 100)), "first ACK");
        check(probe.acknowledge(probe.onNotification(sub, WIDE, 250)), "second ACK");
        check(probe.onNotification(sub, frame(4, 0), 500) == null, "no contact");
        check(probe.onNotification(sub, frame(2, 0x48), 600) == null, "contradictory flags");
        check(probe.acknowledge(probe.onNotification(sub, FULL, 1000)), "third ACK");
        check(probe.onNotification(sub, BASIC, 1300) != null, "intentionally unacknowledged");
        Report report = probe.report(FOREGROUND, false, null);
        check(report.valid == 4 && report.bridged == 3 && report.malformed == 1
                && report.noContact == 1 && report.energyFields == 1, "anonymous counts");
        check(report.firstWaitMs == 100 && report.p50Ms == 300 && report.p95Ms == 750
                && report.maxMs == 750 && report.gapCount == null, "nearest rank and no default");
        check(probe.report(FOREGROUND, false, 300L).gapCount == 1, "explicit test-only gap limit");
        return report;
    }

    public static void main(String[] args) {
        decoder();
        permissions();
        lifecycle();
        reconnectAndRevoke();
        repeatedWindows();
        Report r = sharedReplay();
        System.out.println("{\"deviceTest\":\"NOT_RUN\",\"foreground\":{\"bridge\":" + r.bridged
                + ",\"energyPresent\":" + r.energyFields + ",\"firstWaitMS\":" + r.firstWaitMs
                + ",\"invalid\":" + r.malformed + ",\"lastSegmentWaitMS\":" + r.lastSegmentWaitMs
                + ",\"maxMS\":" + r.maxMs + ",\"native\":" + r.valid
                + ",\"noContact\":" + r.noContact + ",\"noReading\":" + r.zeroReading
                + ",\"p50MS\":" + r.p50Ms + ",\"p95MS\":" + r.p95Ms
                + ",\"unacknowledged\":" + (r.valid - r.bridged) + "},\"source\":\"SYNTHETIC_ONLY\"}");
    }
}
