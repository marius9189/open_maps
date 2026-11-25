import 'package:flutter/material.dart';

import 'app_state.dart';
import 'map/map_page.dart';

class OpenMapsApp extends StatelessWidget {
  const OpenMapsApp({super.key, required this.state});

  final AppState state;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Karte',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0F766E)),
      ),
      home: MapPage(state: state),
    );
  }
}
