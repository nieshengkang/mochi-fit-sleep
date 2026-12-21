// Copied into the disposable CI checkout only after packaging the interactive app.
import 'dart:io';

import 'package:flutter/widgets.dart';

import 'core/widgets/mochi_floating_tabbar.dart';
import 'main.dart' as app;

MochiFloatingTabbar dock() {
  MochiFloatingTabbar? result;
  void visit(Element element) {
    final widget = element.widget;
    if (widget is MochiFloatingTabbar) {
      result = widget;
    } else if (result == null) {
      element.visitChildren(visit);
    }
  }

  visit(WidgetsBinding.instance.rootElement!);
  if (result == null) throw StateError('Missing navigation bar');
  return result!;
}

Future<void> main() async {
  app.main();
  final binding = WidgetsBinding.instance;
  await binding.waitUntilFirstFrameRasterized;
  final directory = Directory('${Platform.environment['HOME']}/Documents');
  for (var index = 0; index < 4; index++) {
    if (index > 0) dock().onSelect(index);
    await binding.endOfFrame;
    await Future<void>.delayed(const Duration(seconds: 2));
    if (dock().selectedIndex != index) throw StateError('Tab $index not active');
    // Wait for the host to save this exact frame before navigating again.
    final ready = File('${directory.path}/tab-$index.ready');
    await ready.writeAsString('ready');
    while (await ready.exists()) {
      await Future<void>.delayed(const Duration(milliseconds: 150));
    }
  }
}
