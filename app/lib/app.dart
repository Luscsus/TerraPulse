import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'core/di/app_dependencies.dart';
import 'core/navigation/app_router.dart';
import 'core/navigation/app_routes.dart';
import 'core/theme/botanical_theme.dart';

/// Root widget configuring the Botanical Precision theme, [AppScope], and
/// [GoRouter] navigation shell.
class TerraPulseApp extends StatefulWidget {
  const TerraPulseApp({
    super.key,
    this.dependencies,
    this.router,
    this.initialLocation = AppRoutes.garden,
  });

  final AppDependencies? dependencies;
  final GoRouter? router;
  final String initialLocation;

  @override
  State<TerraPulseApp> createState() => _TerraPulseAppState();
}

class _TerraPulseAppState extends State<TerraPulseApp> {
  late final GoRouter _router;
  late final bool _ownsRouter;

  @override
  void initState() {
    super.initState();
    _ownsRouter = widget.router == null;
    _router =
        widget.router ??
        createAppRouter(initialLocation: widget.initialLocation);
  }

  @override
  void dispose() {
    if (_ownsRouter) {
      _router.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      dependencies: widget.dependencies,
      child: MaterialApp.router(
        title: 'TerraPulse',
        debugShowCheckedModeBanner: false,
        theme: BotanicalTheme.light,
        routerConfig: _router,
      ),
    );
  }
}
