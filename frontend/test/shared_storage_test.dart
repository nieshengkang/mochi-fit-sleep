import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:mochi_fit_sleep/core/storage/local_kv_store.dart';

void main() {
  late Directory directory;
  setUp(() async {
    directory = await Directory.systemTemp.createTemp('mochi_store_');
  });
  tearDown(() async {
    await directory.delete(recursive: true);
  });

  test('concurrent checkpoints and logout share one file without reviving private data', () async {
    final store = FileKeyValueStore(directory: directory);
    await Future.wait([
      for (var i = 0; i < 8; i++) ...[
        store.writeString('audio', 'pending-$i'),
        store.writeString('workout', 'pending-$i'),
        store.writeString('theme', 'dark'),
      ],
      store.remove('audio'),
      store.remove('workout'),
      store.writeString('theme', 'light'),
    ]);
    final cold = FileKeyValueStore(directory: directory);
    expect(cold.readString('theme'), 'light');
    expect(cold.readString('audio'), isNull);
    expect(cold.readString('workout'), isNull);
    expect(directory.listSync(), hasLength(1));
  });

  test(
    'a failed disk flush reports its error and does not block cleanup',
    () async {
      final store = FileKeyValueStore(directory: directory, fileName: 'prefs');
      final obstruction = Directory('${directory.path}/prefs.tmp');
      await obstruction.create();
      await expectLater(
        store.writeString('queue', 'pending'),
        throwsA(isA<DeviceStoreException>()),
      );
      await obstruction.delete();
      await store.remove('queue');
      await store.writeString('theme', 'dark');
      final cold = FileKeyValueStore(directory: directory, fileName: 'prefs');
      expect(cold.readString('queue'), isNull);
      expect(cold.readString('theme'), 'dark');
    },
  );
}
