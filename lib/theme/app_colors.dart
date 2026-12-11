import 'package:flutter/material.dart';

/// Colori principali tra cui chi usa l'app può scegliere.
/// Il colore scelto diventa il colore principale dell'app.
class AppColorChoice {
  const AppColorChoice({
    required this.id,
    required this.name,
    required this.color,
  });

  final String id;
  final String name;
  final Color color;
}

const List<AppColorChoice> appColorChoices = [
  AppColorChoice(id: 'viola', name: 'Viola', color: Color(0xFF7C3AED)),
  AppColorChoice(
      id: 'arancione', name: 'Arancione volpe', color: Color(0xFFE86A1C)),
  AppColorChoice(id: 'verde', name: 'Verde', color: Color(0xFF2E7D32)),
  AppColorChoice(id: 'blu', name: 'Blu', color: Color(0xFF1565C0)),
  AppColorChoice(id: 'rosa', name: 'Rosa', color: Color(0xFFC2185B)),
];

AppColorChoice appColorById(String id) => appColorChoices.firstWhere(
      (choice) => choice.id == id,
      orElse: () => appColorChoices.first,
    );
