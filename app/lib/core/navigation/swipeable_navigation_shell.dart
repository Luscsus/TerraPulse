import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/botanical_motion.dart';
import '../widgets/terrapulse_bottom_nav.dart';
import 'app_routes.dart';

/// Shared live swipe progress (`0.0` = Garden, `1.0` = Plants, `2.0` = Settings)
/// passed from [TerraPulseNavigationShell] down to [SwipeableBranchContainer].
class _ShellProgressScope extends InheritedWidget {
  const _ShellProgressScope({
    required this.progressNotifier,
    required super.child,
  });

  final ValueNotifier<double> progressNotifier;

  static ValueNotifier<double>? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<_ShellProgressScope>()
        ?.progressNotifier;
  }

  @override
  bool updateShouldNotify(_ShellProgressScope oldWidget) {
    return oldWidget.progressNotifier != progressNotifier;
  }
}

/// Persistent navigation shell hosting the swipeable branch container and the
/// floating [TerraPulseBottomNav], synchronized in real time via a live
/// `pageProgress` notifier.
class TerraPulseNavigationShell extends StatefulWidget {
  const TerraPulseNavigationShell({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  @override
  State<TerraPulseNavigationShell> createState() =>
      _TerraPulseNavigationShellState();
}

class _TerraPulseNavigationShellState extends State<TerraPulseNavigationShell> {
  late final ValueNotifier<double> _pageProgress;

  @override
  void initState() {
    super.initState();
    _pageProgress = ValueNotifier<double>(
      widget.navigationShell.currentIndex.toDouble(),
    );
  }

  @override
  void dispose() {
    _pageProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _ShellProgressScope(
        progressNotifier: _pageProgress,
        child: widget.navigationShell,
      ),
      bottomNavigationBar: ValueListenableBuilder<double>(
        valueListenable: _pageProgress,
        builder: (context, progress, _) {
          return TerraPulseBottomNav(
            currentIndex: widget.navigationShell.currentIndex,
            pageProgress: progress,
            onSelectTab: (index) {
              widget.navigationShell.goBranch(
                index,
                initialLocation: index == widget.navigationShell.currentIndex,
              );
            },
            onAddPlantTap: () => context.push(AppRoutes.addPlant),
          );
        },
      ),
    );
  }
}

/// Interactive horizontal [PageView] container for [StatefulShellRoute]
/// (`Garden` ↔ `Plants` ↔ `Settings`).
///
/// - Keeps every visited branch alive via [AutomaticKeepAliveClientMixin].
/// - Uses [ValueListenableBuilder] with cached `child` so branch screens do not
///   rebuild during 60/120fps swipe drags.
/// - Marks fully off-screen branches as [Offstage] + disabled [TickerMode] so
///   ambient animations pause off-screen and semantics/tests only see active
///   visible tab(s).
/// - Synchronizes bidirectionally with [StatefulNavigationShell] without
///   triggering intermediate `goBranch` calls during multi-tab jumps.
class SwipeableBranchContainer extends StatefulWidget {
  const SwipeableBranchContainer({
    required this.navigationShell,
    required this.children,
    super.key,
  });

  final StatefulNavigationShell navigationShell;
  final List<Widget> children;

  @override
  State<SwipeableBranchContainer> createState() =>
      _SwipeableBranchContainerState();
}

class _SwipeableBranchContainerState extends State<SwipeableBranchContainer> {
  static const double _visibilityThreshold = 0.9999;

  late final PageController _pageController;
  late final ValueNotifier<double> _localProgress;
  ValueNotifier<double>? _externalProgress;
  late int _lastBranchIndex;
  bool _isAnimatingToBranch = false;

  @override
  void initState() {
    super.initState();
    _lastBranchIndex = widget.navigationShell.currentIndex;
    _localProgress = ValueNotifier<double>(_lastBranchIndex.toDouble());
    _pageController = PageController(initialPage: _lastBranchIndex);
    _pageController.addListener(_handlePageScroll);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = _ShellProgressScope.maybeOf(context);
    if (scope != _externalProgress) {
      _externalProgress = scope;
      _syncExternalProgress(_localProgress.value);
    }
  }

  @override
  void didUpdateWidget(covariant SwipeableBranchContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final targetIndex = widget.navigationShell.currentIndex;
    if (targetIndex == _lastBranchIndex) {
      return;
    }
    _lastBranchIndex = targetIndex;

    if (!_pageController.hasClients) {
      _updateProgress(targetIndex.toDouble());
      return;
    }

    final currentPage = _pageController.page ?? _localProgress.value;
    if ((currentPage - targetIndex).abs() < 0.01) {
      return;
    }

    _animateToBranch(targetIndex);
  }

  void _animateToBranch(int targetIndex) {
    final reduceMotion = BotanicalMotion.reduceMotion(context);
    if (reduceMotion) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !_pageController.hasClients) {
          return;
        }
        _isAnimatingToBranch = true;
        _pageController.jumpToPage(targetIndex);
        _isAnimatingToBranch = false;
        _updateProgress(targetIndex.toDouble());
      });
      return;
    }

    _isAnimatingToBranch = true;
    unawaited(
      _pageController
          .animateToPage(
            targetIndex,
            duration: BotanicalMotion.medium,
            curve: BotanicalMotion.emphasizedDecelerate,
          )
          .whenComplete(() {
            if (!mounted) {
              return;
            }
            _isAnimatingToBranch = false;
            final settledPage =
                _pageController.hasClients && _pageController.page != null
                ? _pageController.page!
                : targetIndex.toDouble();
            _updateProgress(settledPage);
          }),
    );
  }

  void _handlePageScroll() {
    if (!_pageController.hasClients) {
      return;
    }
    final page = _pageController.page;
    if (page == null) {
      return;
    }
    _updateProgress(page);
  }

  void _updateProgress(double nextProgress) {
    final clamped = nextProgress
        .clamp(0.0, (widget.children.length - 1).toDouble())
        .toDouble();
    if ((clamped - _localProgress.value).abs() < 0.0005) {
      return;
    }

    final isBuilding =
        SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks;
    if (isBuilding) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) {
          return;
        }
        _localProgress.value = clamped;
        _syncExternalProgress(clamped);
      });
    } else {
      _localProgress.value = clamped;
      _syncExternalProgress(clamped);
    }
  }

  void _syncExternalProgress(double value) {
    final notifier = _externalProgress;
    if (notifier == null || (notifier.value - value).abs() < 0.0005) {
      return;
    }
    final isBuilding =
        SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks;
    if (isBuilding) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && (notifier.value - value).abs() >= 0.0005) {
          notifier.value = value;
        }
      });
    } else {
      notifier.value = value;
    }
  }

  void _handlePageChanged(int index) {
    if (_isAnimatingToBranch || index == widget.navigationShell.currentIndex) {
      return;
    }
    _lastBranchIndex = index;
    BotanicalMotion.selectionHaptic();
    widget.navigationShell.goBranch(index);
  }

  @override
  void dispose() {
    _pageController.removeListener(_handlePageScroll);
    _pageController.dispose();
    _localProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = BotanicalMotion.reduceMotion(context);

    return PageView.builder(
      key: const Key('shell_swipe_page_view'),
      controller: _pageController,
      physics: const PageScrollPhysics(),
      onPageChanged: _handlePageChanged,
      itemCount: widget.children.length,
      itemBuilder: (context, index) {
        return _KeepAliveBranch(
          child: ValueListenableBuilder<double>(
            valueListenable: _localProgress,
            child: widget.children[index],
            builder: (context, progress, branchChild) {
              final distance = (index - progress).abs();
              final isVisible = distance < _visibilityThreshold;
              final opacity = reduceMotion
                  ? 1.0
                  : (0.86 + 0.14 * (1.0 - distance.clamp(0.0, 1.0))).clamp(
                      0.0,
                      1.0,
                    );

              return SizedBox.expand(
                child: Offstage(
                  offstage: !isVisible,
                  child: TickerMode(
                    enabled: isVisible,
                    child: Opacity(opacity: opacity, child: branchChild),
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}

class _KeepAliveBranch extends StatefulWidget {
  const _KeepAliveBranch({required this.child});

  final Widget child;

  @override
  State<_KeepAliveBranch> createState() => _KeepAliveBranchState();
}

class _KeepAliveBranchState extends State<_KeepAliveBranch>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
