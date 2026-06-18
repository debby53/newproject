import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'services/session_store.dart';

import 'screens/splash_screen.dart';
import 'screens/landing_screen.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/signup_screen.dart';
import 'screens/auth/forgot_password_screen.dart';

import 'screens/farmer/farmer_dashboard.dart';
import 'screens/farmer/health_assessment_screen.dart';
import 'screens/farmer/request_vet_screen.dart';
import 'screens/farmer/farmer_animals_screen.dart';
import 'screens/farmer/farmer_add_animal_screen.dart';
import 'screens/farmer/farmer_health_records_screen.dart';
import 'screens/farmer/farmer_cases_screen.dart';
import 'screens/farmer/farmer_messages_screen.dart';
import 'screens/farmer/farmer_advisories_screen.dart';
import 'screens/farmer/farmer_analytics_screen.dart';

import 'screens/cahw/cahw_dashboard.dart';
import 'screens/cahw/cahw_case_detail_screen.dart';
import 'screens/cahw/nearby_cases_map_screen.dart';
import 'screens/cahw/cahw_courses_screen.dart';
import 'screens/cahw/cahw_learn_course_screen.dart';
import 'screens/cahw/cahw_messages_screen.dart';
import 'screens/cahw/cahw_advisories_screen.dart';
import 'screens/cahw/cahw_treatments_screen.dart';

import 'screens/shared/ration_calculator_screen.dart';
import 'screens/shared/marketplace_screen.dart';
import 'screens/shared/settings_screen.dart';
import 'screens/shared/notifications_screen.dart';
import 'screens/shared/schedule_visit_screen.dart';

import 'screens/vet/vet_dashboard.dart';
import 'screens/vet/emergency_case_screen.dart';
import 'screens/vet/supervision_screen.dart';
import 'screens/vet/vet_patients_screen.dart';
import 'screens/vet/vet_treatment_plans_screen.dart';
import 'screens/vet/vet_training_upload_screen.dart';
import 'screens/vet/vet_cases_screen.dart';
import 'screens/vet/vet_case_detail_screen.dart';
import 'screens/vet/vet_messages_screen.dart';
import 'screens/vet/vet_analytics_screen.dart';
import 'screens/vet/vet_my_courses_screen.dart';
import 'screens/vet/vet_cahws_screen.dart';
import 'screens/vet/vet_advisories_screen.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

final GoRouter appRouter = GoRouter(
  navigatorKey: _rootNavigatorKey,
  initialLocation: '/',
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const SplashScreen(),
    ),
    GoRoute(
      path: '/landing',
      builder: (context, state) => const LandingScreen(),
    ),
    GoRoute(
      path: '/login',
      builder: (context, state) => const LoginScreen(),
    ),
    GoRoute(
      path: '/signup',
      builder: (context, state) => const SignupScreen(),
    ),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) => const ForgotPasswordScreen(),
    ),
    
    // Farmer Routes
    GoRoute(
      path: '/farmer',
      builder: (context, state) {
        final session = state.extra as UserSession?;
        return FarmerDashboard(session: session);
      },
      routes: [
        GoRoute(
          path: 'health-assessment',
          builder: (context, state) => const HealthAssessmentScreen(),
        ),
        GoRoute(
          path: 'request-vet',
          builder: (context, state) => const RequestVetScreen(),
        ),
        GoRoute(
          path: 'animals',
          builder: (context, state) => const FarmerAnimalsScreen(),
          routes: [
            GoRoute(
              path: 'add',
              builder: (context, state) => const FarmerAddAnimalScreen(),
            ),
          ]
        ),
        GoRoute(
          path: 'records',
          builder: (context, state) => const FarmerHealthRecordsScreen(),
        ),
        GoRoute(
          path: 'cases',
          builder: (context, state) => const FarmerCasesScreen(),
        ),
        GoRoute(
          path: 'messages',
          builder: (context, state) => const FarmerMessagesScreen(),
        ),
        GoRoute(
          path: 'advisories',
          builder: (context, state) => const FarmerAdvisoriesScreen(),
        ),
        GoRoute(
          path: 'analytics',
          builder: (context, state) => const FarmerAnalyticsScreen(),
        ),
        GoRoute(
          path: 'visits',
          builder: (context, state) => const ScheduleVisitScreen(role: 'farmer'),
        ),
      ]
    ),

    // CAHW Routes
    GoRoute(
      path: '/cahw',
      builder: (context, state) {
        final session = state.extra as UserSession?;
        return CahwDashboard(session: session);
      },
      routes: [
        GoRoute(
          path: 'case/:id',
          builder: (context, state) => CahwCaseDetailScreen(orderId: state.pathParameters['id'] ?? 'Unknown'),
        ),
        GoRoute(
          path: 'nearby-cases',
          builder: (context, state) => const NearbyCasesMapScreen(),
        ),
        GoRoute(
          path: 'training',
          builder: (context, state) => const CahwCoursesScreen(),
        ),
        GoRoute(
          path: 'learn/:trainingId/:enrollmentId',
          builder: (context, state) => CahwLearnCourseScreen(
            trainingId: int.tryParse(state.pathParameters['trainingId'] ?? '') ?? 0,
            enrollmentId: int.tryParse(state.pathParameters['enrollmentId'] ?? '') ?? 0,
            reviewMode: false,
          ),
        ),
        GoRoute(
          path: 'review-course/:enrollmentId',
          builder: (context, state) => CahwLearnCourseScreen(
            trainingId: 0,
            enrollmentId: int.tryParse(state.pathParameters['enrollmentId'] ?? '') ?? 0,
            reviewMode: true,
          ),
        ),
        GoRoute(
          path: 'trainings',
          builder: (context, state) => const CahwCoursesScreen(),
        ),
        GoRoute(
          path: 'available-trainings',
          builder: (context, state) => const CahwCoursesScreen(),
        ),
        GoRoute(
          path: 'messages',
          builder: (context, state) => const CahwMessagesScreen(),
        ),
        GoRoute(
          path: 'treatments',
          builder: (context, state) => const CahwTreatmentsScreen(),
        ),
        GoRoute(
          path: 'advisories',
          builder: (context, state) => const CahwAdvisoriesScreen(),
        ),
      ]
    ),

    // Vet Routes
    GoRoute(
      path: '/vet',
      builder: (context, state) {
        final session = state.extra as UserSession?;
        return VetDashboard(session: session);
      },
      routes: [
         GoRoute(
          path: 'emergency',
          builder: (context, state) => const EmergencyCaseScreen(),
        ),
        GoRoute(
          path: 'supervision',
          builder: (context, state) => const SupervisionScreen(),
        ),
        GoRoute(
          path: 'patients',
          builder: (context, state) => const VetPatientsScreen(),
        ),
        GoRoute(
          path: 'treatment-plans',
          builder: (context, state) => const VetTreatmentPlansScreen(),
        ),
        GoRoute(
          path: 'training-upload',
          builder: (context, state) => const VetTrainingUploadScreen(),
        ),
        GoRoute(
          path: 'cases',
          builder: (context, state) => const VetCasesScreen(),
        ),
        GoRoute(
          path: 'case/:id',
          builder: (context, state) => VetCaseDetailScreen(caseId: state.pathParameters['id'] ?? ''),
        ),
        GoRoute(
          path: 'messages',
          builder: (context, state) => const VetMessagesScreen(),
        ),
        GoRoute(
          path: 'analytics',
          builder: (context, state) => const VetAnalyticsScreen(),
        ),
        GoRoute(
          path: 'my-courses',
          builder: (context, state) => const VetMyCoursesScreen(),
        ),
        GoRoute(
          path: 'cahws',
          builder: (context, state) => const VetCahwsScreen(),
        ),
        GoRoute(
          path: 'advisories',
          builder: (context, state) => const VetAdvisoriesScreen(),
        ),
        GoRoute(
          path: 'visits',
          builder: (context, state) => const ScheduleVisitScreen(role: 'veterinarian'),
        ),
      ]
    ),
    // Shared Routes
    GoRoute(
      path: '/shared/rations',
      builder: (context, state) => const RationCalculatorScreen(),
    ),
    GoRoute(
      path: '/shared/market',
      builder: (context, state) => const MarketplaceScreen(),
    ),
    GoRoute(
      path: '/shared/settings',
      builder: (context, state) => const SettingsScreen(),
    ),
    GoRoute(
      path: '/shared/notifications',
      builder: (context, state) => const NotificationsScreen(),
    ),
  ],
);
