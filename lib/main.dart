import 'package:flutter/material.dart';
import 'package:projeto_01/models/user_profile.dart';
import 'package:projeto_01/routes/app_router.dart';
import 'package:projeto_01/routes/app_routes.dart';
import 'package:projeto_01/theme/app_colors.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await UserSession.restoreSession();
  runApp(const MyApp());
}

class _NoFlashPageTransitionsBuilder extends PageTransitionsBuilder {
  const _NoFlashPageTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeInCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: child,
    );
  }
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Folks RH',
      color: AppColors.bgMain,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        useMaterial3: true,
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: _NoFlashPageTransitionsBuilder(),
            TargetPlatform.iOS: _NoFlashPageTransitionsBuilder(),
            TargetPlatform.windows: _NoFlashPageTransitionsBuilder(),
            TargetPlatform.linux: _NoFlashPageTransitionsBuilder(),
            TargetPlatform.macOS: _NoFlashPageTransitionsBuilder(),
          },
        ),
      ),
      initialRoute: UserSession.isLoggedIn
          ? AppRoute.dashboard.path
          : AppRoute.home.path,
      onGenerateRoute: const AppRouter().generateRoute,
      onUnknownRoute: const AppRouter().generateUnknownRoute,
    );
  }
}
