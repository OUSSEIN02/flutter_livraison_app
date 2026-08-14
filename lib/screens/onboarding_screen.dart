import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../widgets/dot_indicator.dart';
import '../models/onboarding_data.dart';
import 'welcome_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _onNextPressed() {
    if (_currentPage < onboardingPages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeInOut,
      );
    } else {
      // Dernière page -> aller vers la WelcomeScreen
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
      );
    }
  }

  void _onSkipPressed() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => const WelcomeScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          child: Column(
            children: [
              const SizedBox(height: 15),

              // Bouton "Passer"
              Align(
                alignment: Alignment.centerRight,
                child: _currentPage == onboardingPages.length - 1
                    ? const SizedBox(height: 48)
                    : TextButton(
                        onPressed: _onSkipPressed,
                        child: const Text(
                          "Passer",
                          style: TextStyle(
                            color: Colors.black54,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
              ),

              const SizedBox(height: 10),

              // PageView avec les 2 pages
              Expanded(
                child: PageView.builder(
                  controller: _pageController,
                  itemCount: onboardingPages.length,
                  onPageChanged: (index) {
                    setState(() {
                      _currentPage = index;
                    });
                  },
                  itemBuilder: (context, index) {
                    final page = onboardingPages[index];
                    return _buildOnboardingPage(page);
                  },
                ),
              ),

              const SizedBox(height: 20),

              // Dot indicators dynamiques
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  onboardingPages.length,
                  (index) => DotIndicator(active: index == _currentPage),
                ),
              ),

              const SizedBox(height: 25),

              // Bouton Suivant
              Align(
                alignment: Alignment.centerRight,
                child: InkWell(
                  onTap: _onNextPressed,
                  borderRadius: BorderRadius.circular(40),
                  child: Container(
                    width: 50,
                    height: 50,
                    decoration: BoxDecoration(
                      color: AppColors.orange,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.orange.withOpacity(.35),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Icon(
                      _currentPage == onboardingPages.length - 1
                          ? Icons.check_rounded
                          : Icons.arrow_forward_ios_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 35),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildOnboardingPage(OnboardingData page) {
    return Column(
      children: [
        const SizedBox(height: 10),
        Text(
          page.title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: AppColors.black,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 18),
        Text(
          page.subtitle,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 16,
            color: AppColors.grey,
            height: 1.6,
          ),
        ),
        const SizedBox(height: 25),
        Expanded(
          child: Image.asset(
            page.image,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stackTrace) {
              return Container(
                color: Colors.grey[200],
                child: const Icon(
                  Icons.local_shipping,
                  size: 100,
                  color: AppColors.orange,
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}