import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:rakatain/app/providers.dart';
import 'package:rakatain/app/router.dart';
import 'package:rakatain/core/ui/ui.dart';

class RakatainApp extends ConsumerWidget {
  const RakatainApp({required this.startLocation, super.key});

  final String startLocation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(displayPrefsProvider).value ?? const DisplayPrefs();
    final router = ref.watch(routerProvider(startLocation));
    Future.microtask(() {
      if (ref.read(startLocationProvider) != startLocation)
        ref.read(startLocationProvider.notifier).state = startLocation;
    });
    return MaterialApp.router(
      onGenerateTitle: (context) => context.l.appName,
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: prefs.themeMode,
      routerConfig: router,
      builder: (context, child) {
        UiScale.update(MediaQuery.sizeOf(context));
        final media = MediaQuery.of(context);
        final system = media.textScaler.scale(1).clamp(1.0, 1.3);
        return MediaQuery(
          data: media.copyWith(textScaler: TextScaler.linear(system * prefs.fontScale)),
          child: child!,
        );
      },
    );
  }
}

class DisplayPrefs {
  const DisplayPrefs({this.themeMode = ThemeMode.light, this.fontScale = 1});
  final ThemeMode themeMode;
  final double fontScale;
}

final displayPrefsProvider = storeQuery<DisplayPrefs>((store, _) async {
  final theme = await store.setting('theme');
  final scale = double.tryParse(await store.setting('font_scale') ?? '');
  return DisplayPrefs(
    themeMode: switch (theme) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    },
    fontScale: scale ?? 1,
  );
});
