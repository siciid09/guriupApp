import 'package:flutter/material.dart';
import 'package:guriup/src/features/about/screens/about.dart';
import 'package:guriup/src/features/propert/provider/filter_provider.dart';
import 'package:guriup/src/features/propert/screens/home.dart';
import 'package:guriup/src/features/propert/screens/fav.dart';
import 'package:guriup/src/features/propert/screens/mappro.dart';
import 'package:guriup/src/features/hotels/HotelsMain.dart';
import 'package:provider/provider.dart';

class MainContainerScreen extends StatefulWidget {
  const MainContainerScreen({super.key});

  @override
  State<MainContainerScreen> createState() => _MainContainerScreenState();
}

class _MainContainerScreenState extends State<MainContainerScreen> {
  DateTime? _lastPressed;
  final GlobalKey<Home2State> _home2Key = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Provider.of<FilterProvider>(context, listen: false).changeTab(0);
    });
  }

  List<Widget> get _pages => <Widget>[
        Home2(key: _home2Key),
        const MapScreen(),
        const HotelsMainScreen(),
        const Favo(),
        const AboutScreen(),
      ];

  @override
  Widget build(BuildContext context) {
    final filterProvider = context.watch<FilterProvider>();
    final theme = Theme.of(context);
    final isDarkMode = theme.brightness == Brightness.dark;

    return WillPopScope(
      onWillPop: () async {
        if (filterProvider.tabIndex != 0) {
          filterProvider.changeTab(0);
          return false;
        }

        final now = DateTime.now();
        final wasQuick = _lastPressed != null &&
            now.difference(_lastPressed!) < const Duration(seconds: 2);

        if (wasQuick) {
          return true;
        } else {
          _lastPressed = now;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Press back again to exit'),
              duration: Duration(seconds: 2),
            ),
          );
          return false;
        }
      },
      child: Scaffold(
        body: PageView(
          controller: filterProvider.pageController,
          physics: const NeverScrollableScrollPhysics(),
          onPageChanged: (index) {
            filterProvider.setTabIndex(index);
          },
          children: _pages,
        ),
        bottomNavigationBar: Container(
          height: 90,
          // --- FIX: Added MediaQuery padding to prevent system UI from overlapping the nav bar ---
          padding: EdgeInsets.only(
              bottom: 20 + MediaQuery.of(context).padding.bottom),
          decoration: BoxDecoration(
            color: theme.cardColor,
            boxShadow: [
              BoxShadow(
                color: isDarkMode
                    ? Colors.black.withOpacity(0.25)
                    : Colors.black.withOpacity(0.05),
                blurRadius: 10,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              _buildNavItem(
                  Icons.home, Icons.home_outlined, 'Home', 0, filterProvider),
              _buildNavItem(Icons.hotel, Icons.hotel_outlined, 'Hotels', 2,
                  filterProvider),
              _buildNavItem(
                  Icons.map, Icons.map_outlined, 'Map', 1, filterProvider),
              _buildNavItem(Icons.favorite, Icons.favorite_border, 'Favorites',
                  3, filterProvider),
              _buildNavItem(Icons.settings, Icons.settings_outlined, 'Settings',
                  4, filterProvider),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    IconData selectedIcon,
    IconData unselectedIcon,
    String label,
    int index,
    FilterProvider provider,
  ) {
    final theme = Theme.of(context);
    final bool isSelected = provider.tabIndex == index;
    final Color activeColor = theme.primaryColor;
    final Color inactiveColor = theme.textTheme.bodyMedium!.color!;

    return Expanded(
      child: GestureDetector(
        onTap: () {
          if (isSelected) {
            if (index == 0 && _home2Key.currentState != null) {
              _home2Key.currentState!.scrollToTop();
            }
          }
          provider.changeTab(index);
        },
        behavior: HitTestBehavior.opaque,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              isSelected ? selectedIcon : unselectedIcon,
              size: 28,
              color: isSelected ? activeColor : inactiveColor,
            ),
            const SizedBox(height: 5),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                color: isSelected ? activeColor : inactiveColor,
              ),
            )
          ],
        ),
      ),
    );
  }
}
