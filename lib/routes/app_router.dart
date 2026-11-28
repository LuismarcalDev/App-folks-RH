import 'package:flutter/material.dart';
import '../models/user_profile.dart';
import '../screens/screens.dart';
import 'app_routes.dart';

class AppRouter {
  const AppRouter();

  Route<dynamic> generateRoute(RouteSettings settings) {
    final route = _routeFromPath(settings.name) ?? AppRoute.notFound;

    // Redireciona para o login caso tente acessar rotas internas sem autenticação
    final rotasPublicas = [
      AppRoute.home,
      AppRoute.welcome,
      AppRoute.login,
      AppRoute.cadastro,
    ];

    if (!rotasPublicas.contains(route) && !UserSession.isLoggedIn) {
      return _pageRoute(const LoginScreen(), settings);
    }

    switch (route) {
      case AppRoute.home:
        return _pageRoute(const StarterScreen(), settings);
      case AppRoute.welcome:
        return PageRouteBuilder<void>(
          settings: settings,
          pageBuilder: (context, animation, secondaryAnimation) {
            return const WelcomeScreen();
          },
          transitionDuration: Duration.zero,
          reverseTransitionDuration: Duration.zero,
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            return child;
          },);
      case AppRoute.login:
        return _pageRoute(const LoginScreen(), settings);
      case AppRoute.cadastro:
        return _pageRoute(const CadastroScreen(), settings);
      case AppRoute.inicio:
      case AppRoute.dashboard:
        return _pageRoute(const InicioScreen(), settings);
      case AppRoute.funcionarios:
        return _pageRoute(const FuncionariosScreen(), settings);
      case AppRoute.clientes:
        return _pageRoute(const ClientesScreen(), settings);
      case AppRoute.tarefas:
        return _pageRoute(const TarefasScreen(), settings);
      case AppRoute.desempenho:
        return _pageRoute(const DesempenhoScreen(), settings);
      case AppRoute.notificacoes:
        return _pageRoute(const NotificacaoScreen(), settings);
      case AppRoute.perfil:
        return _pageRoute(const PerfilScreen(), settings);
      case AppRoute.notFound:
        return _pageRoute(const _NotFoundPage(), settings);
    }
  }

  Route<dynamic> generateUnknownRoute(RouteSettings settings) {
    return _pageRoute(const _NotFoundPage(), settings);
  }

  AppRoute? _routeFromPath(String? path) {
    for (final route in AppRoute.values) {
      if (route.path == path) return route;
    }
    return null;
  }

  PageRoute<T> _pageRoute<T>(Widget page, RouteSettings settings) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 180),
      reverseTransitionDuration: const Duration(milliseconds: 150),
      pageBuilder: (context, animation, secondaryAnimation) => page,
      transitionsBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: child,
        );
      },
    );
  }
}

class _NotFoundPage extends StatelessWidget {
  const _NotFoundPage();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Color(0xFF18181C),
      body: Center(
        child: Text(
          'Página não encontrada',
          style: TextStyle(color: Colors.white, fontSize: 16),
        ),
      ),
    );
  }
}
