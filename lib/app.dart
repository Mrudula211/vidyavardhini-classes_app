import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/providers/locale_provider.dart';
import 'core/router/app_router.dart';
import 'l10n/app_localizations.dart';
import 'core/theme/app_theme.dart';
import 'shared/widgets/offline_banner.dart';

class VidyavardhiniApp extends ConsumerWidget {
  const VidyavardhiniApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    final locale = ref.watch(localeProvider);

    return MaterialApp.router(
      title: 'Vidyavardhini Classes',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      // One light theme for every role; the phone's dark mode is ignored.
      themeMode: ThemeMode.light,
      locale: locale,
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      routerConfig: router,
      builder: (context, child) {
        // Respect the phone's font size, but cap it so cards and forms keep
        // their layout (tested at 1.8x: dashboard tiles overflowed).
        final capped = MediaQuery.of(context).copyWith(
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(minScaleFactor: 0.9, maxScaleFactor: 1.3),
        );
        // Light theme: dark status-bar icons (maroon screens override this).
        return MediaQuery(
          data: capped,
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: const SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: Brightness.dark,
              statusBarBrightness: Brightness.light,
            ),
            child: Column(
              children: [
                const OfflineBanner(),
                // Android 15+ draws apps under the system navigation bar
                // (a tall taskbar on tablets). Keep every screen's bottom
                // content, such as the chat box and Save buttons, above it.
                Expanded(
                  child: ColoredBox(
                    color: Theme.of(context).scaffoldBackgroundColor,
                    child: SafeArea(
                      top: false,
                      child: child ?? const SizedBox.shrink(),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
