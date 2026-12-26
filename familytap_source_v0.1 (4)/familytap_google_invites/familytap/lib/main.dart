import 'package:flutter/material.dart';

import 'services/firebase_bootstrap.dart';

import 'screens/home_screen.dart';
import 'services/task_store.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseBootstrap.initialize(); // Firebase is optional until project config is added.
  runApp(const FamilyTapApp());
}

class FamilyTapApp extends StatefulWidget {
  const FamilyTapApp({super.key});

  @override
  State<FamilyTapApp> createState() => _FamilyTapAppState();
}

class _FamilyTapAppState extends State<FamilyTapApp> {
  late final TaskStore _taskStore;
  late Future<void> _initialization;

  @override
  void initState() {
    super.initState();
    _taskStore = TaskStore();
    _initialization = _taskStore.initialize();
  }

  @override
  void dispose() {
    _taskStore.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'FamilyTap',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.dark,
        home: FutureBuilder<void>(
          future: _initialization,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return Scaffold(
                body: Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.storage_rounded, size: 42),
                        const SizedBox(height: 12),
                        const Text('Не удалось открыть хранилище задач.'),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => setState(() {
                            _initialization = _taskStore.initialize();
                          }),
                          child: const Text('Повторить'),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }
            if (snapshot.connectionState != ConnectionState.done) {
              return const Scaffold(
                body: Center(child: CircularProgressIndicator()),
              );
            }
            return HomeScreen(store: _taskStore);
          },
        ),
      );
}
