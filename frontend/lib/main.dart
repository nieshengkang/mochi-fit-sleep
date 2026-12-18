import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const MochiFitSleepApp());
}

/// Minimal dual-platform application shell for APP-01.
class MochiFitSleepApp extends StatelessWidget {
  const MochiFitSleepApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '煤球运动睡眠助手',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFFF59E0B),
          surface: const Color(0xFFF6F7F9),
        ),
        useMaterial3: true,
      ),
      home: const _ScaffoldPlaceholderPage(),
    );
  }
}

class _ScaffoldPlaceholderPage extends StatelessWidget {
  const _ScaffoldPlaceholderPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '煤球运动睡眠助手',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 12),
                Text(
                  '双端最小工程占位',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 15),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
