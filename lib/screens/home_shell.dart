import 'package:flutter/material.dart';

import '../app_state.dart';
import '../nook/sound_mixer.dart';

import 'cozy_nook_screen.dart';
import 'cycle_screen.dart';
import 'home_screen.dart';
import 'learn_screen.dart';
import 'tea_table_screen.dart';

/// Bottom navigation: Home, Cycle, Tea Table, Cozy Nook, Learn.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => HomeShellState();
}

class HomeShellState extends State<HomeShell> {
  int index = 0;

  void goTo(int i) => setState(() => index = i);

  @override
  Widget build(BuildContext context) {
    const pages = [
      HomeScreen(),
      CycleScreen(),
      TeaTableScreen(),
      CozyNookScreen(),
      LearnScreen(),
    ];
    return Scaffold(
      body: IndexedStack(index: index, children: pages),
      bottomNavigationBar: Column(mainAxisSize: MainAxisSize.min, children: [
        MiniPlayer(ambient: AppScope.of(context).ambient),
        NavigationBar(
          selectedIndex: index,
          onDestinationSelected: goTo,
          destinations: const [
            NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home),
                label: 'Home'),
            NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month),
                label: 'Cycle'),
            NavigationDestination(
                icon: Icon(Icons.emoji_food_beverage_outlined),
                selectedIcon: Icon(Icons.emoji_food_beverage),
                label: 'Tea Table'),
            NavigationDestination(
                icon: Icon(Icons.weekend_outlined),
                selectedIcon: Icon(Icons.weekend),
                label: 'Cozy Nook'),
            NavigationDestination(
                icon: Icon(Icons.auto_awesome_outlined),
                selectedIcon: Icon(Icons.auto_awesome),
                label: 'Learn'),
          ],
        ),
      ]),
    );
  }
}
