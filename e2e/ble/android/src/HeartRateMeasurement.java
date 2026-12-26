package mochi.probe.android;

/** Strict synthetic Heart Rate Measurement decoder. Values never enter the report. */
final class HeartRateMeasurement {
    enum Contact { UNKNOWN, ABSENT, DETECTED }

    final int bpm;
    final Contact contact;
    final Integer energyKj;
    final int[] rrTicks; // 1/1024 second units

    private HeartRateMeasurement(int bpm, Contact contact, Integer energyKj, int[] rrTicks) {
        this.bpm = bpm;
        this.contact = contact;
        this.energyKj = energyKj;
        this.rrTicks = rrTicks;
    }

    private static int littleEndian(byte[] data, int at) {
        return (data[at] & 0xff) | ((data[at + 1] & 0xff) << 8);
    }

    static HeartRateMeasurement decode(byte[] data) {
        if (data == null || data.length < 2 || data.length > 512) return null;
        int flags = data[0] & 0xff;
        // Reserved bits, or contact detected without contact support.
        if ((flags & 0xe0) != 0 || (flags & 6) == 2) return null;
        boolean wide = (flags & 1) != 0;
        boolean energy = (flags & 8) != 0;
        boolean rr = (flags & 16) != 0;
        int afterBpm = wide ? 3 : 2;
        int rrStart = afterBpm + (energy ? 2 : 0);
        int remaining = data.length - rrStart;
        if (rr ? remaining < 2 || remaining % 2 != 0 : remaining != 0) return null;

        int bpm = wide ? littleEndian(data, 1) : data[1] & 0xff;
        Contact contact = (flags & 4) == 0 ? Contact.UNKNOWN
                : (flags & 2) == 0 ? Contact.ABSENT : Contact.DETECTED;
        Integer energyKj = energy ? littleEndian(data, afterBpm) : null;
        int[] ticks = new int[remaining / 2];
        for (int i = 0; i < ticks.length; i++) {
            ticks[i] = littleEndian(data, rrStart + 2 * i);
        }
        return new HeartRateMeasurement(bpm, contact, energyKj, ticks);
    }
}
