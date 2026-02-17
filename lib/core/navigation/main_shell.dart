import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'app_drawer.dart';

/// A tab entry for the bottom navigation bar.
class TabItem {
  const TabItem({
    required this.label,
    required this.icon,
    required this.activeIcon,
    required this.builder,
    this.badgeCount = 0,
  });

  final String label;
  final IconData icon;
  final IconData activeIcon;
  final WidgetBuilder builder;
  final int badgeCount;
}

/// Main app shell with a bottom navigation bar, side drawer, and independent
/// navigator stacks per tab (preserving back-stack when switching tabs).
class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.tabs});

  final List<TabItem> tabs;

  @override
  State<MainShell> createState() => MainShellState();
}

class MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  // One GlobalKey per tab so each Navigator retains its state.
  late final List<GlobalKey<NavigatorState>> _navigatorKeys;
  late final List<_RouteDepthObserver> _routeObservers;

  /// Expose the scaffold key so child screens can open the drawer.
  GlobalKey<ScaffoldState> get scaffoldKey => _scaffoldKey;

  /// Open the side drawer.
  void openDrawer() => _scaffoldKey.currentState?.openDrawer();

  @override
  void initState() {
    super.initState();
    _navigatorKeys = List.generate(
      widget.tabs.length,
      (_) => GlobalKey<NavigatorState>(),
    );
    _routeObservers = List.generate(
      widget.tabs.length,
      (_) => _RouteDepthObserver(() {
        if (mounted) setState(() {});
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        // Try popping the current tab's navigator first.
        final nav = _navigatorKeys[_currentIndex].currentState;
        if (nav != null && nav.canPop()) {
          nav.pop();
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawer: AppDrawer(
          currentTabIndex: _currentIndex,
          onTabSelected: (index) {
            setState(() => _currentIndex = index);
          },
        ),
        drawerEdgeDragWidth: 40,
        // Disable drawer edge drag when the active tab has routes to pop,
        // so the iOS back swipe gesture works instead.
        drawerEnableOpenDragGesture:
            _routeObservers[_currentIndex].depth <= 1,
        body: IndexedStack(
          index: _currentIndex,
          children: [
            for (var i = 0; i < widget.tabs.length; i++)
              _TabNavigator(
                navigatorKey: _navigatorKeys[i],
                builder: widget.tabs[i].builder,
                observer: _routeObservers[i],
              ),
          ],
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: (index) {
            if (index == _currentIndex) {
              // Tap the active tab -> pop to root.
              _navigatorKeys[_currentIndex].currentState?.popUntil(
                (route) => route.isFirst,
              );
            } else {
              setState(() => _currentIndex = index);
            }
          },
          type: BottomNavigationBarType.fixed,
          showSelectedLabels: false,
          showUnselectedLabels: false,
          items: [
            for (final tab in widget.tabs)
              BottomNavigationBarItem(
                label: tab.label,
                icon: tab.badgeCount > 0
                    ? Badge.count(
                        count: tab.badgeCount,
                        child: Icon(tab.icon),
                      )
                    : Icon(tab.icon),
                activeIcon: tab.badgeCount > 0
                    ? Badge.count(
                        count: tab.badgeCount,
                        child: Icon(tab.activeIcon),
                      )
                    : Icon(tab.activeIcon),
              ),
          ],
        ),
      ),
    );
  }
}

class _TabNavigator extends StatelessWidget {
  const _TabNavigator({
    required this.navigatorKey,
    required this.builder,
    required this.observer,
  });

  final GlobalKey<NavigatorState> navigatorKey;
  final WidgetBuilder builder;
  final NavigatorObserver observer;

  @override
  Widget build(BuildContext context) {
    return Navigator(
      key: navigatorKey,
      observers: [observer],
      onGenerateRoute: (_) {
        return MaterialPageRoute(builder: builder);
      },
    );
  }
}

/// Tracks the route depth of a navigator so the shell can decide
/// whether to enable the drawer's edge drag gesture.
class _RouteDepthObserver extends NavigatorObserver {
  _RouteDepthObserver(this._onChanged);

  final VoidCallback _onChanged;
  int depth = 0;

  void _notify() {
    // Defer to avoid calling setState during build/route transitions.
    SchedulerBinding.instance.addPostFrameCallback((_) => _onChanged());
  }

  @override
  void didPush(Route route, Route? previousRoute) {
    depth++;
    _notify();
  }

  @override
  void didPop(Route route, Route? previousRoute) {
    depth--;
    _notify();
  }

  @override
  void didRemove(Route route, Route? previousRoute) {
    depth--;
    _notify();
  }

  @override
  void didReplace({Route? newRoute, Route? oldRoute}) {
    _notify();
  }
}
