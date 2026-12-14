import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:ztar/core/config/app_config.dart';
import 'package:ztar/core/errors/domain_error.dart';
import 'package:ztar/core/theme/theme_loader.dart';
import 'package:ztar/core/theme/theme_slots.dart';
import 'package:ztar/data/cache/credential_store.dart';
import 'package:ztar/data/db/local_database.dart';
import 'package:ztar/data/network/api_client.dart';
import 'package:ztar/logic/app_controller.dart';
import 'package:ztar/ui/app_shell.dart';
import 'package:ztar/ui/widgets/error_flashcard.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    presentDomainError(
      details.exception,
      genericMessage: 'An unexpected interface error occurred.',
    );
  };

  PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
    presentDomainError(
      error,
      genericMessage: 'Something went wrong. Please try again.',
    );
    return true;
  };

  final ThemeSlots themeSlots = await ThemeSlots.loadFromAsset(
    AppConfig.themeConfigPath,
  );

  if (themeSlots.backgroundSvgPath.isNotEmpty) {
    try {
      await vg.loadPicture(SvgAssetLoader(themeSlots.backgroundSvgPath), null);
    } catch (e) {
      debugPrint('SVG precache skipped $e');
    }
  }

  final apiClient = ApiClient();
  final credentialStore = CredentialStore();
  final localDatabase = LocalDatabase();

  final appController = AppController(
    api: apiClient,
    credentials: credentialStore,
    db: localDatabase,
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
      title: 'Ztar',
      debugShowCheckedModeBanner: false,
      theme: ThemeLoader.buildThemeData(themeSlots),
      builder: (context, child) {
        return ErrorFlashcardHost(
          theme: themeSlots,
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: AppShell(
        theme: themeSlots,
        controller: controller,
      ),
    );
  }
}
