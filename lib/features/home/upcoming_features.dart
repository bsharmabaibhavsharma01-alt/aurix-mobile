import 'package:flutter/material.dart';

/// A feature on the roadmap, shown as a tile on the Day 1 home screen.
class UpcomingFeature {
  const UpcomingFeature({
    required this.title,
    required this.arrives,
    required this.icon,
  });

  final String title;

  /// When it is planned, for example "Month 2" or "Days 8–15".
  final String arrives;
  final IconData icon;
}

/// Order follows the roadmap.
const List<UpcomingFeature> upcomingFeatures = [
  UpcomingFeature(
    title: 'Contacts and phone calendar',
    arrives: 'V2',
    icon: Icons.contacts_outlined,
  ),
  UpcomingFeature(
    title: 'Home-screen widget',
    arrives: 'V2',
    icon: Icons.widgets_outlined,
  ),
  UpcomingFeature(
    title: 'Smart home',
    arrives: 'V3',
    icon: Icons.home_outlined,
  ),
];
