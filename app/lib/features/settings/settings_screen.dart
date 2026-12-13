import 'package:material_ui/material_ui.dart';

import '../../core/di/app_dependencies.dart';
import '../../core/theme/botanical_colors.dart';
import '../../core/theme/botanical_tokens.dart';
import '../../core/theme/botanical_typography.dart';
import '../../core/widgets/botanical_card.dart';
import '../../core/widgets/telemetry_status_badge.dart';
import '../../core/widgets/terrapulse_app_bar.dart';
import '../../data/local/notification_preferences_box.dart';
import 'settings_controller.dart';

/// Profile, notifications, and Firebase Auth settings screen (`Settings` tab,
/// Issue #16).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.controller});

  /// Optional pre-built controller (widget tests). By default it is created
  /// from the [AppScope] dependencies.
  final SettingsController? controller;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  SettingsController? _controller;
  bool _ownsController = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_controller != null) {
      return;
    }
    if (widget.controller != null) {
      _controller = widget.controller;
    } else {
      final deps = AppScope.maybeOf(context);
      if (deps != null) {
        _controller = SettingsController(
          authRepository: deps.authRepository,
          plantRepository: deps.plantRepository,
          telemetryRepository: deps.telemetryRepository,
          notificationService: deps.notificationService,
        );
        _ownsController = true;
      }
    }
    _controller?.addListener(_onChanged);
  }

  void _onChanged() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  void dispose() {
    _controller?.removeListener(_onChanged);
    if (_ownsController) {
      _controller?.dispose();
    }
    super.dispose();
  }

  Future<void> _openSignIn() async {
    final controller = _controller;
    if (controller == null) {
      return;
    }
    final signedIn = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SignInSheet(controller: controller),
    );
    if (signedIn == true && mounted) {
      _showMessage('Profile synced with Firebase.');
    }
  }

  Future<void> _signOut() async {
    final ok = await _controller?.signOut() ?? false;
    if (ok && mounted) {
      _showMessage('Logged out. Your garden stays on this device.');
    }
  }

  Future<void> _confirmDelete() async {
    final controller = _controller;
    if (controller == null) {
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete account?'),
        content: Text(
          controller.isSignedIn
              ? 'This permanently deletes your Firebase account and removes '
                    'all plants, readings and settings from this device. '
                    'This cannot be undone.'
              : 'This removes all plants, readings and settings from this '
                    'device and starts a new local profile. This cannot be '
                    'undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            key: const Key('settings_confirm_delete_button'),
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: BotanicalColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) {
      return;
    }
    final ok = await controller.deleteAccount();
    if (ok && mounted) {
      _showMessage('Account deleted. A new local profile was created.');
    }
  }

  Future<void> _toggle(NotificationKind kind, bool enabled) async {
    final ok =
        await _controller?.setNotificationEnabled(kind, enabled) ?? false;
    if (!ok && enabled && mounted) {
      _showMessage('Allow notifications for TerraPulse in Android settings.');
    }
  }

  void _showMessage(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;

    return Scaffold(
      appBar: const TerraPulseAppBar(title: 'Settings'),
      body: ListView(
        padding: const EdgeInsets.all(BotanicalTokens.screenPadding),
        children: [
          _ProfileCard(controller: controller),
          const SizedBox(height: BotanicalTokens.spaceLg),
          const _SectionHeader(
            icon: Icons.cloud_sync_outlined,
            title: 'ACCOUNT & CLOUD BACKUP',
            badge: 'Firebase',
          ),
          const SizedBox(height: 10),
          _buildAccountCard(controller),
          const SizedBox(height: BotanicalTokens.spaceLg),
          const _SectionHeader(
            icon: Icons.notifications_active_outlined,
            title: 'PUSH NOTIFICATIONS',
            caption: 'Real-time alerts',
          ),
          const SizedBox(height: 10),
          _buildNotificationsCard(controller),
          const SizedBox(height: BotanicalTokens.spaceLg),
          Text(
            'TerraPulse IoT • Sensor SOILSENS-V5W\n'
            'Handcrafted for botanical thrive & precision horticulture',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: BotanicalTokens.spaceLg),
        ],
      ),
    );
  }

  Widget _buildAccountCard(SettingsController? controller) {
    final textTheme = Theme.of(context).textTheme;
    final signedIn = controller?.isSignedIn ?? false;
    final busy = controller?.isBusy ?? false;
    final cloudAvailable = controller?.isCloudAuthAvailable ?? false;

    return BotanicalCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BotanicalCard.mint(
            key: const Key('settings_profile_status'),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: const BoxDecoration(
                    color: BotanicalColors.secondaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    signedIn
                        ? Icons.cloud_done_outlined
                        : Icons.check_circle_outline_rounded,
                    size: 20,
                    color: BotanicalColors.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        signedIn
                            ? 'Synced with Firebase'
                            : 'Local Profile Active',
                        style: textTheme.titleSmall,
                      ),
                      Text(
                        signedIn
                            ? 'Signed in as ${controller!.cloudUser!.email ?? 'Firebase user'}'
                            : 'Telemetry cached safely on device',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                Container(
                  width: 8,
                  height: 8,
                  decoration: const BoxDecoration(
                    color: BotanicalColors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
          if (controller?.error != null) ...[
            const SizedBox(height: 12),
            Text(
              controller!.error!,
              key: const Key('settings_error_text'),
              style: textTheme.bodySmall?.copyWith(
                color: BotanicalColors.error,
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (!signedIn)
            FilledButton.tonalIcon(
              key: const Key('settings_sign_in_button'),
              onPressed: cloudAvailable && !busy ? _openSignIn : null,
              icon: const Icon(Icons.local_fire_department_outlined),
              label: Text(
                cloudAvailable
                    ? 'Sign In / Sync with Firebase'
                    : 'Cloud sync unavailable',
              ),
            ),
          if (signedIn)
            TextButton.icon(
              key: const Key('settings_log_out_button'),
              onPressed: busy ? null : _signOut,
              icon: const Icon(Icons.logout_rounded),
              label: const Text('Log Out'),
              style: TextButton.styleFrom(
                foregroundColor: BotanicalColors.onSurface,
              ),
            ),
          const SizedBox(height: 4),
          TextButton.icon(
            key: const Key('settings_delete_account_button'),
            onPressed: controller != null && !busy ? _confirmDelete : null,
            icon: const Icon(Icons.delete_outline_rounded),
            label: const Text('Delete Account'),
            style: TextButton.styleFrom(foregroundColor: BotanicalColors.error),
          ),
          if (busy) ...[
            const SizedBox(height: 8),
            const LinearProgressIndicator(minHeight: 2),
          ],
        ],
      ),
    );
  }

  Widget _buildNotificationsCard(SettingsController? controller) {
    Widget toggle({
      required NotificationKind kind,
      required IconData icon,
      required Color iconBackground,
      required Color iconColor,
      required String title,
      required String subtitle,
    }) {
      final textTheme = Theme.of(context).textTheme;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: iconBackground,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: iconColor, size: 22),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(subtitle, style: textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(
              key: Key('settings_toggle_${kind.name}'),
              value: controller?.isNotificationEnabled(kind) ?? false,
              onChanged: controller == null
                  ? null
                  : (value) => _toggle(kind, value),
            ),
          ],
        ),
      );
    }

    return BotanicalCard(
      child: Column(
        children: [
          toggle(
            kind: NotificationKind.wateringReminders,
            icon: Icons.water_drop_outlined,
            iconBackground: BotanicalColors.secondaryContainer,
            iconColor: BotanicalColors.primary,
            title: 'Watering Reminders',
            subtitle:
                'Instant alerts when soil moisture drops below optimal '
                'threshold',
          ),
          toggle(
            kind: NotificationKind.dailyStreak,
            icon: Icons.local_fire_department_outlined,
            iconBackground: BotanicalColors.tertiaryFixed,
            iconColor: BotanicalColors.tertiary,
            title: 'Daily Streak Notifications',
            subtitle: 'Gentle nudges to check in and maintain your streak',
          ),
          toggle(
            kind: NotificationKind.lowBattery,
            icon: Icons.battery_alert_outlined,
            iconBackground: BotanicalColors.surfaceContainer,
            iconColor: BotanicalColors.onSurfaceVariant,
            title: 'Low Sensor Battery Alerts',
            subtitle: 'Warns when any connected probe battery drops under 15%',
          ),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard({required this.controller});

  final SettingsController? controller;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final profile = controller?.profile;
    final email = controller?.cloudUser?.email;
    final plantCount = controller?.plantCount ?? 0;
    final vigor = controller?.vigorAverage;

    return BotanicalCard(
      key: const Key('settings_profile_card'),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: const BoxDecoration(
                  color: BotanicalColors.primary,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.person_outline_rounded,
                  color: BotanicalColors.onPrimary,
                  size: 30,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      profile?.displayName ?? 'Gardener',
                      style: textTheme.titleLarge,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      email ??
                          (profile != null
                              ? 'Local ID: ${profile.localUserId}'
                              : 'Offline-first local profile'),
                      style: textTheme.bodySmall,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: const BoxDecoration(
                            color: BotanicalColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            plantCount == 1
                                ? '1 Sensor Linked'
                                : '$plantCount Sensors Linked',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.labelMedium?.copyWith(
                              color: BotanicalColors.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          DecoratedBox(
            decoration: const BoxDecoration(
              color: BotanicalColors.surfaceContainerLow,
              borderRadius: BotanicalTokens.borderRadiusMd,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  _Stat(value: '$plantCount', label: 'Plants'),
                  _Stat(
                    value: '${profile?.currentGardenStreak ?? 0}d',
                    label: 'Streak',
                  ),
                  _Stat(
                    value: vigor == null ? '—' : '$vigor%',
                    label: 'Vigor Avg',
                    color: BotanicalColors.tertiary,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label, this.color});

  final String value;
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: BotanicalTypography.tabular(
              textTheme.headlineSmall!.copyWith(
                color: color ?? BotanicalColors.primary,
              ),
            ),
          ),
          Text(label, style: textTheme.labelMedium),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    this.badge,
    this.caption,
  });

  final IconData icon;
  final String title;
  final String? badge;
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Row(
      children: [
        Icon(icon, size: 20, color: BotanicalColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            title,
            style: textTheme.titleSmall?.copyWith(letterSpacing: 0.8),
          ),
        ),
        if (badge != null)
          TelemetryStatusBadge(label: badge!, tone: TelemetryBadgeTone.healthy),
        if (caption != null) Text(caption!, style: textTheme.labelSmall),
      ],
    );
  }
}

class _SignInSheet extends StatefulWidget {
  const _SignInSheet({required this.controller});

  final SettingsController controller;

  @override
  State<_SignInSheet> createState() => _SignInSheetState();
}

class _SignInSheetState extends State<_SignInSheet> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _createAccount = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Enter your email and password.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final ok = await widget.controller.signIn(
      email: email,
      password: password,
      createAccount: _createAccount,
    );
    if (!mounted) {
      return;
    }
    if (ok) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _busy = false;
      _error = widget.controller.error;
    });
    widget.controller.clearError();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        BotanicalTokens.spaceLg,
        0,
        BotanicalTokens.spaceLg,
        MediaQuery.viewInsetsOf(context).bottom + BotanicalTokens.spaceLg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _createAccount ? 'Create Firebase account' : 'Sign in to Firebase',
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Back up your local profile and keep it linked to your account.',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: BotanicalTokens.spaceMd),
          TextField(
            key: const Key('sign_in_email_field'),
            controller: _emailController,
            enabled: !_busy,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.alternate_email_rounded),
              hintText: 'Email',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('sign_in_password_field'),
            controller: _passwordController,
            enabled: !_busy,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.lock_outline_rounded),
              hintText: 'Password',
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(
              _error!,
              key: const Key('sign_in_error_text'),
              style: textTheme.bodySmall?.copyWith(
                color: BotanicalColors.error,
              ),
            ),
          ],
          const SizedBox(height: BotanicalTokens.spaceMd),
          FilledButton(
            key: const Key('sign_in_submit_button'),
            onPressed: _busy ? null : _submit,
            child: Text(_createAccount ? 'Create Account' : 'Sign In'),
          ),
          TextButton(
            key: const Key('sign_in_mode_button'),
            onPressed: _busy
                ? null
                : () => setState(() {
                    _createAccount = !_createAccount;
                    _error = null;
                  }),
            child: Text(
              _createAccount
                  ? 'Already have an account? Sign in'
                  : 'New to TerraPulse? Create an account',
            ),
          ),
        ],
      ),
    );
  }
}
