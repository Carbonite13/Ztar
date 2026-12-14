import 'package:flutter/material.dart';
import 'package:ztar/core/theme/theme_loader.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/data/cache/credential_store.dart';
import 'package:ztar/data/cache/local_cache.dart';
import 'package:ztar/data/network/api_client.dart';
import 'package:ztar/logic/app_controller.dart';
import 'package:ztar/ui/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. Load external monotonic dark theme configuration
  final ThemeSlots themeSlots = await ThemeSlots.loadFromAsset(
    'assets/theme/dark_monochrome.json',
  );

  // 2. Wire decoupled data and workflow modules
  final apiClient = ApiClient();
  final credentialStore = CredentialStore();
  final localCache = LocalCache();

  final appController = AppController(
    api: apiClient,
    credentials: credentialStore,
    cache: localCache,
  );

  await appController.initialize();

  runApp(
    LedgerRootApp(
      themeSlots: themeSlots,
      controller: appController,
    ),
  );
}

class LedgerRootApp extends StatelessWidget {
  final ThemeSlots themeSlots;
  final AppController controller;

  const LedgerRootApp({
    super.key,
    required this.themeSlots,
    required this.controller,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Ledger',
      debugShowCheckedModeBanner: false,
      theme: ThemeLoader.buildThemeData(themeSlots),
      home: AppShell(
        theme: themeSlots,
        controller: controller,
      ),
    );
  }
}
