import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive_ce.dart';
import 'package:material_ui/material_ui.dart';
import 'package:terrapulse_app/core/network/cloud_auth_service.dart';
import 'package:terrapulse_app/core/network/open_plantbook_client.dart';
import 'package:terrapulse_app/core/network/terrapulse_api_client.dart';
import 'package:terrapulse_app/core/notifications/notification_service.dart';
import 'package:terrapulse_app/core/theme/botanical_theme.dart';
import 'package:terrapulse_app/data/local/cached_plant_state_box.dart';
import 'package:terrapulse_app/data/local/hive_storage.dart';
import 'package:terrapulse_app/data/local/notification_preferences_box.dart';
import 'package:terrapulse_app/data/repositories/auth_repository.dart';
import 'package:terrapulse_app/data/repositories/plant_repository.dart';
import 'package:terrapulse_app/data/repositories/telemetry_repository.dart';
import 'package:terrapulse_app/features/settings/settings_controller.dart';
import 'package:terrapulse_app/features/settings/settings_screen.dart';

import '../../support/fakes.dart';

void main() {
  late Directory tempDir;
  late FakeCloudAuthService cloud;
  late RecordingNotifier notifier;
  late AuthRepository auth;
  late PlantRepository plants;

  SettingsController buildController({bool withCloud = true}) {
    final repo = withCloud
        ? auth
        : AuthRepository(profileBox: HiveStorage.localUserProfileBox);
    return SettingsController(
      authRepository: repo,
      plantRepository: plants,
      telemetryRepository: TelemetryRepository(
        apiClient: TerraPulseApiClient(),
        stateBox: HiveStorage.cachedPlantStateBox,
      ),
      notificationService: NotificationService(
        preferences: HiveStorage.notificationPreferencesBox,
        authRepository: repo,
        plantRepository: plants,
        stateBox: HiveStorage.cachedPlantStateBox,
        notifier: notifier,
      ),
    );
  }

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('terrapulse_settings_');
    Hive.init(tempDir.path);
    await HiveStorage.openBoxes();
    cloud = FakeCloudAuthService();
    notifier = RecordingNotifier();
    auth = AuthRepository(
      profileBox: HiveStorage.localUserProfileBox,
      cloudAuth: cloud,
    );
    await auth.ensureLocalProfile();
    await auth.updateGardenStreak(
      currentStreak: 14,
      evaluatedAt: DateTime(2026, 12, 13),
    );
    plants = PlantRepository(
      plantBox: HiveStorage.plantProfileBox,
      stateBox: HiveStorage.cachedPlantStateBox,
      openPlantbookClient: OpenPlantbookClient(),
    );
    await plants.savePlantProfile(testPlant());
    await plants.savePlantProfile(testPlant(id: 'usr_1a2b3c4d_s02'));
    await HiveStorage.cachedPlantStateBox.put(
      CachedPlantState(
        plantEntityId: 'usr_1a2b3c4d_s01',
        lastUpdated: DateTime.utc(2026, 12, 13),
        plantState: 'ok',
        soilMoisture: 50,
        temperature: 22,
        airHumidity: 55,
        illuminance: 800,
        dli: 11,
        vpd: 1.1,
        battery: 90,
        healthScorePercent: 96,
      ),
    );
  });

  tearDown(() async {
    await HiveStorage.close();
    await tempDir.delete(recursive: true);
  });

  group('AuthRepository cloud account', () {
    test('Google sign in links and syncs the local profile', () async {
      final localId = auth.currentProfile!.localUserId;

      cloud.cancelNextSignIn = true;
      expect(await auth.signInWithGoogleAndSync(), isNull);
      expect(auth.currentProfile!.firebaseUid, isNull);

      cloud.failNextSignIn = true;
      await expectLater(
        auth.signInWithGoogleAndSync(),
        throwsA(isA<CloudAuthException>()),
      );

      final profile = (await auth.signInWithGoogleAndSync())!;
      expect(profile.firebaseUid, 'uid_123');
      expect(profile.isCloudSynced, isTrue);
      expect(profile.displayName, 'Matija Gusel');
      expect(profile.localUserId, localId);

      final loggedOut = await auth.signOut();
      expect(loggedOut.firebaseUid, isNull);
      expect(loggedOut.isCloudSynced, isFalse);
      expect(cloud.currentUser, isNull);
    });

    test(
      'delete account removes the cloud user and resets the profile',
      () async {
        await auth.signInWithGoogleAndSync();
        final oldId = auth.currentProfile!.localUserId;

        final profile = await auth.deleteAccount();

        expect(cloud.deleted, 1);
        expect(profile.localUserId, isNot(oldId));
        expect(profile.firebaseUid, isNull);
        expect(profile.currentGardenStreak, 0);
      },
    );

    test('cloud actions fail clearly without Firebase', () async {
      final localOnly = AuthRepository(
        profileBox: HiveStorage.localUserProfileBox,
      );
      expect(localOnly.isCloudAuthAvailable, isFalse);
      await expectLater(
        localOnly.signInWithGoogleAndSync(),
        throwsA(isA<CloudAuthException>()),
      );
    });
  });

  group('SettingsController', () {
    test('computes garden statistics', () {
      final controller = buildController();
      expect(controller.plantCount, 2);
      expect(controller.profile!.currentGardenStreak, 14);
      expect(controller.vigorAverage, 96);
      expect(controller.isSignedIn, isFalse);
    });

    test('delete account wipes plants, telemetry and switches', () async {
      final controller = buildController();
      await controller.setNotificationEnabled(
        NotificationKind.lowBattery,
        false,
      );

      expect(await controller.deleteAccount(), isTrue);

      expect(controller.plantCount, 0);
      expect(controller.vigorAverage, isNull);
      expect(HiveStorage.cachedPlantStateBox.getAll(), isEmpty);
      expect(
        controller.isNotificationEnabled(NotificationKind.lowBattery),
        isTrue,
      );
    });

    test('failed delete keeps local data and shows the reason', () async {
      final controller = buildController();
      await controller.signInWithGoogle();
      cloud.requireRecentLogin = true;

      expect(await controller.deleteAccount(), isFalse);
      expect(controller.error, contains('Confirm your Google account'));
      expect(controller.plantCount, 2);
    });
  });

  group('SettingsScreen', () {
    Widget wrap(SettingsController controller) => MaterialApp(
      theme: BotanicalTheme.light,
      home: SettingsScreen(controller: controller),
    );

    void phoneSurface(WidgetTester tester) {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
    }

    testWidgets('shows profile stats, local profile status and switches', (
      tester,
    ) async {
      phoneSurface(tester);
      await tester.pumpWidget(wrap(buildController()));

      expect(find.text('2'), findsOneWidget);
      expect(find.text('14d'), findsOneWidget);
      expect(find.text('96%'), findsOneWidget);
      expect(find.text('Local Profile Active'), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('Log Out'), findsNothing);

      final toggle = find.byKey(const Key('settings_toggle_lowBattery'));
      await tester.ensureVisible(toggle);
      await tester.pump();
      expect(tester.widget<Switch>(toggle).value, isTrue);
      await tester.runAsync(() async {
        await tester.tap(toggle);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
      expect(tester.widget<Switch>(toggle).value, isFalse);
    });

    testWidgets('signs in with Google and can log out', (tester) async {
      phoneSurface(tester);
      final controller = buildController();
      await tester.pumpWidget(wrap(controller));

      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('settings_sign_in_button')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      expect(find.text('Synced with Google'), findsOneWidget);
      expect(find.text('Signed in as matija@example.com'), findsOneWidget);
      expect(find.text('Matija Gusel'), findsOneWidget);

      final logOut = find.byKey(const Key('settings_log_out_button'));
      await tester.ensureVisible(logOut);
      await tester.pump();
      await tester.runAsync(() async {
        await tester.tap(logOut);
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();
      expect(find.text('Local Profile Active'), findsOneWidget);
    });

    testWidgets('sign in button is disabled without Firebase', (tester) async {
      phoneSurface(tester);
      await tester.pumpWidget(wrap(buildController(withCloud: false)));

      expect(find.text('Cloud sync unavailable'), findsOneWidget);
    });

    testWidgets('notifications app bar button is clickable in Settings (#30)', (
      tester,
    ) async {
      phoneSurface(tester);
      await tester.pumpWidget(wrap(buildController()));

      final notifButton = find.byKey(const Key('appbar_notifications_button'));
      expect(tester.widget<IconButton>(notifButton).onPressed, isNotNull);

      await tester.tap(notifButton);
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsOneWidget);
    });

    testWidgets('edits user nickname and persists it in profile (#33)', (
      tester,
    ) async {
      phoneSurface(tester);
      final controller = buildController();
      await tester.pumpWidget(wrap(controller));

      await tester.runAsync(
        () => tester.tap(find.byKey(const Key('settings_edit_nickname_button'))),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('settings_nickname_field')),
        'Luka',
      );
      await tester.runAsync(() async {
        await tester.tap(find.byKey(const Key('settings_save_nickname_button')));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pumpAndSettle();

      expect(find.text('Luka'), findsOneWidget);
      expect(auth.currentProfile?.displayName, 'Luka');
    });
  });
}
