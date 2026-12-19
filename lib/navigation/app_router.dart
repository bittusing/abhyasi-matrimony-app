import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../screens/auth/login_screen.dart';
import '../screens/auth/register_screen.dart';
import '../screens/auth/welcome_screen.dart';
import '../member/preferences/partner_prefs_screen.dart';
import '../screens/auth/forgot_password_screen.dart';
import '../screens/onboarding/verification_pending_screen.dart';
import '../screens/onboarding/personal_details_screen.dart';
import '../screens/onboarding/career_details_screen.dart';
import '../screens/onboarding/social_details_screen.dart';
import '../screens/onboarding/srcm_details_screen.dart';
import '../screens/onboarding/family_details_screen.dart';
import '../screens/onboarding/partner_preference_screen.dart';
import '../screens/edit_profile/edit_profile_basic_page.dart';
import '../screens/edit_profile/edit_about_page.dart';
import '../screens/edit_profile/edit_education_page.dart';
import '../screens/edit_profile/edit_career_page.dart';
import '../screens/edit_profile/edit_family_page.dart';
import '../screens/edit_profile/edit_contact_page.dart';
import '../screens/edit_profile/edit_horoscope_page.dart';
import '../screens/edit_profile/edit_lifestyle_page.dart';
import '../screens/edit_profile/edit_critical_page.dart';
import '../screens/onboarding/about_you_screen.dart';
import '../screens/interests/interests_received_screen.dart';
import '../screens/interests/interests_sent_screen.dart';
import '../screens/profile_actions/shortlisted_profiles_screen.dart';
import '../screens/profile_actions/blocked_profiles_screen.dart';
import '../screens/profile_actions/ignored_profiles_screen.dart';
import '../screens/settings/change_password_screen.dart';
import '../screens/settings/help_center_screen.dart';
import '../screens/settings/delete_profile_screen.dart';
import '../screens/my_profile/my_profile_screen.dart';
import '../screens/profile_lists/profile_list_screen.dart';
import '../screens/profile_lists/profile_list_type.dart';
import '../screens/acceptance/acceptance_screen.dart';
import '../member/notifications/whats_new_screen.dart';
import '../screens/notifications/unlocked_profiles_screen.dart';
import '../screens/notifications/i_declined_screen.dart';
import '../screens/notifications/they_declined_screen.dart';
import '../screens/feedback/feedback_screen.dart';
import '../screens/legal/legal_page_screen.dart';
import '../screens/legal/policy_screen.dart';
import '../screens/splash/splash_screen.dart';
import '../member/member_shell.dart';
import '../member/profile/profile_screen.dart';
import '../member/activity/inbox.dart';
import '../member/messenger/chat_screen.dart';
import '../member/settings/account_settings_screen.dart';
import '../member/settings/privacy_settings_screen.dart';
import '../member/settings/search_by_id_screen.dart';
import '../member/astro/kundli_screens.dart';
import '../member/profile/profile_pager.dart';
import '../member/stories/success_stories_screen.dart';
import '../member/spotlight/spotlight_screen.dart';
import '../member/membership/mini_packs.dart';
import '../member/settings/safety_center_screen.dart';
import '../models/profile_models.dart';
import '../providers/auth_provider.dart';
import '../utils/screen_routes.dart';
import 'deep_links.dart';

final GlobalKey<NavigatorState> _rootNavigatorKey = GlobalKey<NavigatorState>();

GoRouter createAppRouter(AuthProvider authProvider) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/splash', // Start with splash screen
    refreshListenable: authProvider,
    redirect: (context, state) {
      final currentPath = state.uri.path;

      // Allow splash screen to handle its own navigation
      if (currentPath == '/splash') {
        return null;
      }

      // Wait for initial auth check to complete. A link that opened the app is opened after it.
      if (authProvider.isCheckingAuth) {
        DeepLinks.remember(state.uri);
        return '/splash';
      }

      final isLoggedIn = authProvider.isAuthenticated;
      final isGoingToLogin = currentPath == '/login' || currentPath == '/register' || currentPath == '/welcome';
      final isGoingToForgotPassword = currentPath == '/forgot-password';

      // If logged in and trying to access login/register, redirect based on screenName
      if (isLoggedIn && isGoingToLogin) {
        return routeForScreen(authProvider.user?.screenName);
      }

      // Pages that everybody may read, also while registering
      const publicPages = ['/terms', '/privacy', '/policy'];
      if (!isLoggedIn && !isGoingToLogin && !isGoingToForgotPassword && !publicPages.contains(currentPath)) {
        // A link from an email or a notification opens after logging in
        DeepLinks.remember(state.uri);
        return '/welcome';
      }

      // Website paths (https://abhyasimatrimony.com/activity/received, …) open the same page of the app
      return DeepLinks.toApp(state.uri);
    },
    routes: [
      // Splash Screen
      GoRoute(
        path: '/splash',
        builder: (context, state) => const SplashScreen(),
      ),
      // Auth Routes
      GoRoute(
        path: '/welcome',
        builder: (context, state) => const WelcomeScreen(),
      ),
      GoRoute(
        path: '/login',
        builder: (context, state) => const LoginScreen(),
      ),
      GoRoute(
        path: '/register',
        builder: (context, state) => const RegisterScreen(),
      ),
      GoRoute(
        path: '/forgot-password',
        builder: (context, state) => const ForgotPasswordScreen(),
      ),
      GoRoute(
        path: '/policy',
        builder: (context, state) => const PolicyScreen(),
      ),
      GoRoute(
        path: '/verification-pending',
        builder: (context, state) => const VerificationPendingScreen(),
      ),
      // Onboarding Routes
      GoRoute(
        path: '/personal-details',
        builder: (context, state) => const PersonalDetailsScreen(),
      ),
      GoRoute(
        path: '/career-details',
        builder: (context, state) => const CareerDetailsScreen(),
      ),
      GoRoute(
        path: '/social-details',
        builder: (context, state) => const SocialDetailsScreen(),
      ),
      GoRoute(
        path: '/srcm-details',
        builder: (context, state) => const SRCMDetailsScreen(),
      ),
      GoRoute(
        path: '/family-details',
        builder: (context, state) => const FamilyDetailsScreen(),
      ),
      GoRoute(
        path: '/partner-preference',
        builder: (context, state) => const PartnerPreferenceScreen(),
      ),
      GoRoute(
        path: '/about-you',
        builder: (context, state) => const AboutYouScreen(),
      ),
      // Member area: Matches, Activity, Messenger, Member
      GoRoute(
        path: '/',
        builder: (context, state) => MemberShell(initialTab: int.tryParse(state.uri.queryParameters['tab'] ?? '') ?? 0),
      ),
      // Old pages of the five-tab app now open the matching tab
      GoRoute(path: '/search', redirect: (_, __) => '/'),
      GoRoute(path: '/daily-picks', redirect: (_, __) => '/'),
      GoRoute(path: '/profiles', redirect: (_, __) => '/'),
      GoRoute(path: '/profile-visitors', redirect: (_, __) => '/inbox?title=Profile%20Visits&lists=visitors'),
      GoRoute(path: '/membership', redirect: (_, __) => '/?tab=3'),
      GoRoute(path: '/spotlight', builder: (_, __) => const SpotlightScreen()),
      GoRoute(path: '/packs', builder: (_, s) => MiniPacksScreen(only: s.uri.queryParameters['type'])),
      GoRoute(
          path: '/contacts', redirect: (_, __) => '/inbox?title=Contacts&lists=contactsViewed,sharedWithMe,sharedByMe'),
      GoRoute(
        path: '/inbox',
        builder: (context, state) {
          final q = state.uri.queryParameters;
          final lists = [
            for (final name in (q['lists'] ?? 'received').split(','))
              if (Inboxes.byName[name] != null) Inboxes.byName[name]!
          ];
          return InboxScreen(
            title: q['title'] ?? 'Activity',
            lists: lists.isEmpty ? [Inboxes.received] : lists,
            initial: int.tryParse(q['tab'] ?? '') ?? 0,
          );
        },
      ),
      GoRoute(
        path: '/chat/:id',
        builder: (context, state) => ChatScreen(
          otherId: state.pathParameters['id']!,
          name: state.uri.queryParameters['name'] ?? '',
        ),
      ),
      GoRoute(path: '/astrology', builder: (context, state) => const AstroServicesScreen()),
      GoRoute(path: '/success-stories', builder: (context, state) => const SuccessStoriesScreen()),
      GoRoute(path: '/kundli-matches', builder: (context, state) => const KundliMatchesScreen()),
      GoRoute(
        path: '/kundli-milan/:id',
        builder: (context, state) => KundliMilanScreen(
          id: state.pathParameters['id']!,
          name: state.uri.queryParameters['name'] ?? '',
        ),
      ),
      GoRoute(path: '/search-by-id', builder: (context, state) => const SearchByIdScreen()),
      GoRoute(path: '/account-settings', builder: (context, state) => const AccountSettingsScreen()),
      GoRoute(path: '/safety', builder: (context, state) => const SafetyCenterScreen()),
      GoRoute(path: '/privacy-settings', builder: (context, state) => const PrivacySettingsScreen()),
      GoRoute(path: '/hide-delete-profile', builder: (context, state) => const HideDeleteProfileScreen()),
      // Profile Detail
      GoRoute(
        path: '/profile/:id',
        builder: (context, state) {
          final profileId = state.pathParameters['id']!;
          final nav = state.extra;
          if (nav is ProfileNav && nav.ids.length > 1) return ProfilePager(nav: nav);
          return ProfileScreen(id: profileId);
        },
      ),
      // Search Results
      GoRoute(
        path: '/search-results',
        builder: (context, state) {
          final filters = state.extra as ProfileSearchPayload? ?? ProfileSearchPayload();
          return SearchResultsScreen(filters: filters);
        },
      ),
      // Profile Lists
      GoRoute(
        path: '/interest-received',
        builder: (context, state) => const ProfileListScreen(lists: [ProfileListType.interestReceived]),
      ),
      GoRoute(
        path: '/interests-received',
        builder: (context, state) => const InterestsReceivedScreen(),
      ),
      GoRoute(
        path: '/interests-sent',
        builder: (context, state) => const InterestsSentScreen(),
      ),
      GoRoute(
        path: '/shortlisted',
        builder: (context, state) => const ShortlistedProfilesScreen(),
      ),
      GoRoute(
        path: '/blocked',
        builder: (context, state) => const BlockedProfilesScreen(),
      ),
      GoRoute(
        path: '/ignored',
        builder: (context, state) => const IgnoredProfilesScreen(),
      ),
      GoRoute(
        path: '/acceptance',
        builder: (context, state) => const AcceptanceScreen(),
      ),
      GoRoute(
        path: '/just-joined',
        builder: (context, state) => const ProfileListScreen(lists: [ProfileListType.justJoined]),
      ),
      GoRoute(
        path: '/daily-recommendations',
        builder: (context, state) => const ProfileListScreen(lists: [ProfileListType.dailyRecommendations]),
      ),
      GoRoute(
        path: '/all-profiles',
        builder: (context, state) => const ProfileListScreen(lists: [ProfileListType.allProfiles]),
      ),
      // My Profile
      GoRoute(
        path: '/my-profile',
        builder: (context, state) => const MyProfileScreen(),
      ),
      // Settings
      GoRoute(
        path: '/settings-partner-preference',
        builder: (context, state) => const PartnerPrefsScreen(),
      ),
      GoRoute(
        path: '/change-password',
        builder: (context, state) => const ChangePasswordScreen(),
      ),
      GoRoute(
        path: '/help',
        builder: (context, state) => const HelpCenterScreen(),
      ),
      GoRoute(
        path: '/delete-profile',
        builder: (context, state) => const DeleteProfileScreen(),
      ),
      // Notifications
      GoRoute(
        path: '/notifications',
        builder: (context, state) => const WhatsNewScreen(),
      ),
      GoRoute(
        path: '/unlocked-profiles',
        builder: (context, state) => const UnlockedProfilesScreen(),
      ),
      GoRoute(
        path: '/i-declined',
        builder: (context, state) => const IDeclinedScreen(),
      ),
      GoRoute(
        path: '/they-declined',
        builder: (context, state) => const TheyDeclinedScreen(),
      ),
      // Feedback
      GoRoute(
        path: '/feedback',
        builder: (context, state) => const FeedbackScreen(),
      ),
      // Legal
      GoRoute(
        path: '/terms',
        builder: (context, state) => const LegalPageScreen(keyName: 'terms'),
      ),
      GoRoute(
        path: '/privacy',
        builder: (context, state) => const LegalPageScreen(keyName: 'privacy'),
      ),
      // Edit Profile Pages
      GoRoute(
        path: '/edit-profile-basic',
        builder: (context, state) => const EditProfileBasicPage(),
      ),
      GoRoute(
        path: '/edit-about',
        builder: (context, state) => const EditAboutPage(),
      ),
      GoRoute(
        path: '/edit-education',
        builder: (context, state) => const EditEducationPage(),
      ),
      GoRoute(
        path: '/edit-career',
        builder: (context, state) => const EditCareerPage(),
      ),
      GoRoute(
        path: '/edit-family',
        builder: (context, state) => const EditFamilyPage(),
      ),
      GoRoute(
        path: '/edit-contact',
        builder: (context, state) => const EditContactPage(),
      ),
      GoRoute(
        path: '/edit-horoscope',
        builder: (context, state) => EditHoroscopePage(forKundli: state.uri.queryParameters['for'] == 'kundli'),
      ),
      GoRoute(
        path: '/edit-lifestyle',
        builder: (context, state) => const EditLifestylePage(),
      ),
      GoRoute(
        path: '/edit-critical',
        builder: (context, state) => const EditCriticalPage(),
      ),
    ],
  );
}
