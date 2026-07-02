import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'screens/rooms_screen.dart';
import 'screens/settings_screen.dart';
import 'services/notification_service.dart';
import 'services/refresh_service.dart';

final ValueNotifier<int> tabChangeNotifier = ValueNotifier<int>(0);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setEnabledSystemUIMode(
    SystemUiMode.manual,
    overlays: SystemUiOverlay.values,
  );
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Color(0xFF007DFF),
      statusBarIconBrightness: Brightness.light,
      statusBarBrightness: Brightness.dark,
      systemNavigationBarColor: Colors.white,
      systemNavigationBarIconBrightness: Brightness.dark,
    ),
  );
  runApp(MyApp());
  unawaited(NotificationService.init());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bordi',
      debugShowCheckedModeBanner: false,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Color(0xFF007DFF),
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
          systemNavigationBarColor: Colors.white,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: child ?? const SizedBox.shrink(),
      ),
      home: const MainScreen(),
      theme: ThemeData(
        useMaterial3: false,
        brightness: Brightness.light,
        scaffoldBackgroundColor: const Color(0xFFF5F8FC),
        colorScheme: const ColorScheme(
          brightness: Brightness.light,
          primary: Color(0xFF007DFF),
          onPrimary: Color(0xFFFFFFFF),
          primaryContainer: Color(0xFFD8ECFF),
          onPrimaryContainer: Color(0xFF004B99),
          secondary: Color(0xFF00B14F),
          onSecondary: Color(0xFFFFFFFF),
          secondaryContainer: Color(0xFFDDF7E8),
          onSecondaryContainer: Color(0xFF0A6A34),
          tertiary: Color(0xFF00AEEF),
          onTertiary: Color(0xFFFFFFFF),
          tertiaryContainer: Color(0xFFD9F4FF),
          onTertiaryContainer: Color(0xFF066C92),
          error: Color(0xFFBA1A1A),
          onError: Color(0xFFFFFFFF),
          errorContainer: Color(0xFFFFDAD6),
          onErrorContainer: Color(0xFF93000A),
          surface: Color(0xFFFCFEFF),
          onSurface: Color(0xFF1C1C1C),
          onSurfaceVariant: Color(0xFF526070),
          outline: Color(0xFFC8D8EA),
          outlineVariant: Color(0xFFDCE8F5),
          surfaceContainerHighest: Color(0xFFE6F0FA),
          surfaceContainerHigh: Color(0xFFEDF5FC),
          surfaceContainer: Color(0xFFF3F8FD),
          surfaceContainerLow: Color(0xFFF8FBFE),
          surfaceContainerLowest: Color(0xFFFFFFFF),
          inverseSurface: Color(0xFF2D2D2D),
          inversePrimary: Color(0xFFA7D3FF),
          onInverseSurface: Color(0xFFF0F0F0),
          shadow: Color(0x00000000),
          surfaceTint: Color(0x00000000),
          scrim: Color(0x00000000),
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 14,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD7E3EF)),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFFD7E3EF)),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: Color(0xFF007DFF), width: 1.4),
          ),
          labelStyle: const TextStyle(fontSize: 16, color: Color(0xFF607080)),
          hintStyle: const TextStyle(fontSize: 16, color: Color(0xFF7B8EA3)),
        ),
        dialogTheme: DialogThemeData(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
        ),
        chipTheme: ChipThemeData(
          backgroundColor: Colors.white,
          selectedColor: const Color(0xFF007DFF),
          disabledColor: const Color(0xFFE8F0FA),
          secondarySelectedColor: const Color(0xFF007DFF),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          labelStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: Color(0xFF12304A),
          ),
          secondaryLabelStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
          brightness: Brightness.light,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(999),
          ),
        ),
        snackBarTheme: SnackBarThemeData(
          behavior: SnackBarBehavior.floating,
          backgroundColor: const Color(0xFF12304A),
          contentTextStyle: const TextStyle(fontSize: 15, color: Colors.white),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: const Color(0xFF007DFF),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        outlinedButtonTheme: OutlinedButtonThemeData(
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFF007DFF),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            side: const BorderSide(color: Color(0xFFD7E6F7)),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF007DFF),
            textStyle: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
        textTheme: const TextTheme(
          titleLarge: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1C1C1C),
          ),
          titleMedium: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w700,
            color: Color(0xFF1C1C1C),
          ),
          bodySmall: TextStyle(fontSize: 15, height: 1.45),
          bodyMedium: TextStyle(fontSize: 17, height: 1.5),
          labelSmall: TextStyle(fontSize: 14, height: 1.35),
          labelMedium: TextStyle(fontSize: 16, height: 1.35),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Color(0xFF007DFF),
          foregroundColor: Colors.white,
          elevation: 0,
          scrolledUnderElevation: 0,
          centerTitle: false,
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: Color(0xFF007DFF),
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
            systemNavigationBarColor: Colors.white,
            systemNavigationBarIconBrightness: Brightness.dark,
          ),
          titleTextStyle: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w700,
            color: Colors.white,
          ),
        ),
        pageTransitionsTheme: const PageTransitionsTheme(
          builders: {
            TargetPlatform.android: _NoTransitionsBuilder(),
            TargetPlatform.iOS: _NoTransitionsBuilder(),
            TargetPlatform.macOS: _NoTransitionsBuilder(),
            TargetPlatform.windows: _NoTransitionsBuilder(),
            TargetPlatform.linux: _NoTransitionsBuilder(),
            TargetPlatform.fuchsia: _NoTransitionsBuilder(),
          },
        ),
      ),
    );
  }
}

class MainScreen extends StatefulWidget {
  const MainScreen({super.key});
  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  int _selectedIndex = 0;
  final _roomsKey = GlobalKey<NavigatorState>();
  final _settingsKey = GlobalKey<NavigatorState>();

  void _onTabTapped(int index) {
    if (index == _selectedIndex) {
      _navigatorKeys[index].currentState?.popUntil((route) => route.isFirst);
    }
    RefreshService.markMany([RefreshTarget.rooms]);
    RefreshService.setActiveTab(index);
    tabChangeNotifier.value++;
    setState(() => _selectedIndex = index);
  }

  List<GlobalKey<NavigatorState>> get _navigatorKeys => [
    _roomsKey,
    _settingsKey,
  ];

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Color(0xFFF5F8FC),
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: Colors.white,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) {
            final canPop =
                _navigatorKeys[_selectedIndex].currentState?.canPop() ?? false;
            if (canPop) {
              _navigatorKeys[_selectedIndex].currentState?.maybePop();
            }
          }
        },
        child: Scaffold(
          body: IndexedStack(
            index: _selectedIndex,
            children: [
              _buildRoomsNavigator(),
              Navigator(
                key: _settingsKey,
                onGenerateRoute: (_) =>
                    MaterialPageRoute(builder: (_) => const SettingsScreen()),
              ),
            ],
          ),
          bottomNavigationBar: Container(
            color: Colors.transparent,
            child: SafeArea(
              minimum: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                  border: Border.all(color: const Color(0xFFDDE8F4)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x08001D3D),
                      blurRadius: 10,
                      offset: Offset(0, 3),
                    ),
                  ],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    Expanded(
                      child: _navItem(
                        Icons.bed_outlined,
                        Icons.bed,
                        'Rooms',
                        0,
                      ),
                    ),
                    Expanded(
                      child: _navItem(
                        Icons.settings_outlined,
                        Icons.settings,
                        'Settings',
                        1,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildRoomsNavigator() {
    return Navigator(
      key: _roomsKey,
      onGenerateRoute: (settings) {
        return MaterialPageRoute(builder: (_) => const RoomsScreen());
      },
    );
  }

  Widget _navItem(
    IconData outlineIcon,
    IconData fillIcon,
    String label,
    int index,
  ) {
    final active = _selectedIndex == index;
    final color = active ? const Color(0xFF007DFF) : const Color(0xFF607080);
    return GestureDetector(
      onTap: () => _onTabTapped(index),
      behavior: HitTestBehavior.opaque,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              margin: const EdgeInsets.only(bottom: 4),
              decoration: BoxDecoration(
                color: active ? const Color(0xFFE5F1FF) : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
              ),
              child: Icon(
                active ? fillIcon : outlineIcon,
                size: 22,
                color: color,
              ),
            ),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: color,
                letterSpacing: 0.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NoTransitionsBuilder extends PageTransitionsBuilder {
  const _NoTransitionsBuilder();

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return child;
  }
}
