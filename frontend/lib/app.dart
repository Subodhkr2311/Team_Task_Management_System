import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'providers/auth_provider.dart';
import 'providers/dashboard_provider.dart';
import 'providers/my_tasks_provider.dart';
import 'providers/projects_provider.dart';
import 'providers/tasks_provider.dart';
import 'screens/auth_screen.dart';
import 'screens/home_shell.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/invite_handler.dart';
import 'theme/app_theme.dart';

class TaskManagerApp extends StatelessWidget {
  const TaskManagerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final api = ApiClient();
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider(create: (_) => AuthProvider(AuthService())),
        ChangeNotifierProvider(create: (_) => ProjectsProvider(api)),
        ChangeNotifierProvider(create: (_) => TasksProvider(api)),
        ChangeNotifierProvider(create: (_) => DashboardProvider(api)),
        ChangeNotifierProvider(create: (_) => MyTasksProvider(api)),
      ],
      child: MaterialApp(
        title: 'Tasklane — Team Task Manager',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        scaffoldMessengerKey: rootMessenger,
        home: const _RootGate(),
      ),
    );
  }
}

class _RootGate extends StatefulWidget {
  const _RootGate();

  @override
  State<_RootGate> createState() => _RootGateState();
}

class _RootGateState extends State<_RootGate> {
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (!auth.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        InviteHandler.handle(
          authService: context.read<AuthProvider>().service,
          api: context.read<ApiClient>(),
          projects: context.read<ProjectsProvider>(),
        );
      });
    }

    if (auth.isLoading) {
      return const Scaffold(
        backgroundColor: AppColors.background,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 250),
      transitionBuilder: (child, anim) =>
          FadeTransition(opacity: anim, child: child),
      child: auth.isAuthenticated
          ? const HomeShell(key: ValueKey('home'))
          : const AuthScreen(key: ValueKey('auth')),
    );
  }
}
