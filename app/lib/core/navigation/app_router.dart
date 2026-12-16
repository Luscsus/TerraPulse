import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/garden/garden_screen.dart';
import '../../features/onboarding_wizard/add_plant_wizard_screen.dart';
import '../../features/plants/my_plants_screen.dart';
import '../../features/plants/plant_details_screen.dart';
import '../../features/settings/settings_screen.dart';
import '../widgets/terrapulse_bottom_nav.dart';
import 'app_routes.dart';
import 'botanical_page_transitions.dart';

/// Creates the application [GoRouter] with a persistent bottom navigation shell
/// (`Garden`, `Plants`, `Settings`) and full-screen routes for Plant Details
/// (`/plants/:id`) and the Add Sensor & Plant Wizard (`/add-plant`).
GoRouter createAppRouter({String initialLocation = AppRoutes.garden}) {
  return GoRouter(
    initialLocation: initialLocation,
    routes: [
      GoRoute(path: '/', redirect: (context, state) => AppRoutes.garden),
      StatefulShellRoute.indexedStack(
        builder: (context, state, navigationShell) {
          return _TerraPulseNavigationShell(navigationShell: navigationShell);
        },
        branches: [
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.garden,
                name: 'garden',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: GardenScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.plants,
                name: 'plants',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: MyPlantsScreen()),
              ),
            ],
          ),
          StatefulShellBranch(
            routes: [
              GoRoute(
                path: AppRoutes.settings,
                name: 'settings',
                pageBuilder: (context, state) =>
                    const NoTransitionPage(child: SettingsScreen()),
              ),
            ],
          ),
        ],
      ),
      GoRoute(
        path: AppRoutes.plantDetails,
        name: 'plant-details',
        pageBuilder: (context, state) {
          final id = Uri.decodeComponent(state.pathParameters['id'] ?? '');
          return BotanicalPageTransitions.sharedAxisHorizontal(
            key: state.pageKey,
            name: state.name,
            child: PlantDetailsScreen(plantEntityId: id),
          );
        },
      ),
      GoRoute(
        path: AppRoutes.addPlant,
        name: 'add-plant',
        pageBuilder: (context, state) {
          return BotanicalPageTransitions.modalSlideUp(
            key: state.pageKey,
            name: state.name,
            child: const AddPlantWizardScreen(),
          );
        },
      ),
    ],
  );
}

class _TerraPulseNavigationShell extends StatelessWidget {
  const _TerraPulseNavigationShell({required this.navigationShell});

  final StatefulNavigationShell navigationShell;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: navigationShell,
      bottomNavigationBar: TerraPulseBottomNav(
        currentIndex: navigationShell.currentIndex,
        onSelectTab: (index) {
          navigationShell.goBranch(
            index,
            initialLocation: index == navigationShell.currentIndex,
          );
        },
        onAddPlantTap: () => context.push(AppRoutes.addPlant),
      ),
    );
  }
}
