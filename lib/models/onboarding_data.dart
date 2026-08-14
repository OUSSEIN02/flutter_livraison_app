import 'package:flutter/material.dart';

class OnboardingData {
  final String title;
  final String subtitle;
  final String image;

  const OnboardingData({
    required this.title,
    required this.subtitle,
    required this.image,
  });
}

// Tes deux pages d'onboarding

const List<OnboardingData> onboardingPages = [
  OnboardingData(
    title: "Expédiez vos\ncommandes facilement",
    subtitle:
        "Une application mobile qui met en relation les vendeurs et les livreurs indépendants en quelques instants.",
    image: "assets/illustration.png",
  ),
  OnboardingData(
    title: "Suivi intelligent\nen temps réel",
    subtitle:
        "Visualisez l'avancement de chaque livraison et restez informé jusqu'à la remise du colis.",
    image: "assets/illustration2.png",
  ),
];