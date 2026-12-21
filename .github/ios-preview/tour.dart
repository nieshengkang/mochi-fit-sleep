// Copied into the disposable CI checkout only after packaging the interactive app.
import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';

import 'core/widgets/mochi_floating_tabbar.dart';
import 'preview_original.dart' as app;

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
  await Future<void>.delayed(const Duration(seconds: 5));
  // The iOS Simulator shares the runner's loopback interface.
  final host = await Socket.connect(InternetAddress.loopbackIPv4, 49327);
  final replies = StreamIterator<List<int>>(host);
  for (var index = 0; index < 4; index++) {
    if (index > 0) dock().onSelect(index);
    await Future<void>.delayed(const Duration(seconds: 3));
    await WidgetsBinding.instance.endOfFrame;
    if (dock().selectedIndex != index) throw StateError('Tab $index not active');
    host.add([index]);
    await host.flush();
    if (!await replies.moveNext() || replies.current.single != index) {
      throw StateError('Missing acknowledgement for tab $index');
    }
  }
  await replies.cancel();
  host.destroy();
}
