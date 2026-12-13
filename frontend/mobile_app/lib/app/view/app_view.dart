import 'package:app_ui/app_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_instagram_clone/app/app.dart';
import 'package:flutter_instagram_clone/l10n/l10n.dart';
import 'package:flutter_instagram_clone/selector/selector.dart';
import 'package:shared/shared.dart';

class AppView extends StatefulWidget {
  const AppView({super.key});

  @override
  State<AppView> createState() => _AppViewState();
}

class _AppViewState extends State<AppView> {
  late final _routerConfig = AppRouter(context.read<AppBloc>()).router;

  @override
  Widget build(BuildContext context) {
    final routerConfig = _routerConfig;

    return BlocBuilder<LocaleBloc, Locale>(
      builder: (context, locale) {
        return BlocBuilder<ThemeModeBloc, ThemeMode>(
          builder: (context, themeMode) {
            return AnimatedSwitcher(
              duration: 350.ms,
              child: MaterialApp.router(
                debugShowCheckedModeBanner: false,
                title: 'Instagram',
                routerConfig: routerConfig,
                builder: (context, child) {
                  WidgetsBinding.instance.addPostFrameCallback(
                    (_) => initUtilities(context, locale),
                  );

                  return MediaQuery(
                    data: MediaQuery.of(
                      context,
                    ).copyWith(textScaler: TextScaler.noScaling),
                    child: Stack(
                      children: [
                        child!,
                        AppSnackbar(key: snackbarKey),
                        AppLoadingIndeterminate(key: loadingIndeterminateKey),
                      ],
                    ),
                  );
                },
                themeMode: themeMode,
                theme: const AppTheme().theme,
                darkTheme: const AppDarkTheme().theme,
                locale: locale,
                localizationsDelegates: AppLocalizations.localizationsDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
              ),
            );
          },
        );
      },
    );
  }
}