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
    title: 'Saved chat history',
    arrives: 'Days 16–18',
    icon: Icons.history,
  ),
  UpcomingFeature(
    title: 'AURIX personality',
    arrives: 'Days 19–20',
    icon: Icons.face_retouching_natural,
  ),
  UpcomingFeature(
    title: 'Safety controls',
    arrives: 'Days 21–22',
    icon: Icons.shield_outlined,
  ),
  UpcomingFeature(
    title: 'Voice in Hindi and English',
    arrives: 'Month 2',
    icon: Icons.mic_none,
  ),
  UpcomingFeature(
    title: 'Personal memory',
    arrives: 'Month 2',
    icon: Icons.psychology_outlined,
  ),
  UpcomingFeature(
    title: 'Reminders and alarms',
    arrives: 'Month 3',
    icon: Icons.alarm,
  ),
  UpcomingFeature(
    title: 'Study assistant',
    arrives: 'Month 3',
    icon: Icons.school_outlined,
  ),
  UpcomingFeature(
    title: 'Files and documents',
    arrives: 'Month 4',
    icon: Icons.description_outlined,
  ),
  UpcomingFeature(
    title: 'Research and news',
    arrives: 'Month 4',
    icon: Icons.travel_explore,
  ),
  UpcomingFeature(
    title: 'AI task agent',
    arrives: 'Month 5',
    icon: Icons.auto_awesome,
  ),
  UpcomingFeature(
    title: 'Goals and productivity',
    arrives: 'Month 6',
    icon: Icons.flag_outlined,
  ),
];
