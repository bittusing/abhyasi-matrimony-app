/// Every list of members in the app.
enum ProfileListType {
  allProfiles('All Matches', 'dashboard/getAllProfiles',
      'No matches right now. New members join every day.'),
  dailyRecommendations('Daily Picks', 'interest/getDailyRecommendations',
      'No daily picks today. Try a wider partner preference.'),
  justJoined('Just Joined', 'dashboard/getjustJoined',
      'Nobody new has joined in the last 30 days.'),
  profileVisitors('Profile Visitors', 'dashboard/getProfileVisitors',
      'Nobody has viewed your profile yet.',
      seenAs: 'visitors'),
  interestReceived('Interests Received', 'interest/getInterests',
      'No new interests. Interests that members send you appear here.',
      seenAs: 'interestReceived'),
  interestSent('Interests Sent', 'dashboard/getMyInterestedProfiles',
      'You have no interests waiting for an answer.',
      seenAs: 'interestSent'),
  acceptedMe('Accepted Me', 'dashboard/getAcceptanceProfiles/acceptedMe',
      'Members who accept your interest appear here.',
      seenAs: 'acceptedMe'),
  acceptedByMe(
      'Accepted By Me',
      'dashboard/getAcceptanceProfiles/acceptedByMe',
      'Members whose interest you accept appear here.',
      seenAs: 'acceptedByMe'),
  shortlisted('Shortlisted Profiles', 'dashboard/getMyShortlistedProfiles',
      'You have not shortlisted anybody yet.',
      seenAs: 'shortlistedProfile'),
  unlocked('Unlocked Profiles', 'dashboard/getMyUnlockedProfiles',
      'Members whose contact details you have opened appear here.',
      seenAs: 'unlockedProfiles'),
  iDeclined('I Declined', 'dashboard/getMyDeclinedProfiles',
      'You have not declined any interest.',
      seenAs: 'iDeclined'),
  theyDeclined('They Declined', 'dashboard/getUsersWhoHaveDeclinedMe',
      'Nobody has declined your interest.',
      seenAs: 'theyDeclined'),
  ignored('Ignored Profiles', 'dashboard/getAllIgnoredProfiles',
      'You have not ignored anybody.',
      seenAs: 'ignoredProfile'),
  blocked('Blocked Profiles', 'dashboard/getMyBlockedProfiles',
      'You have not blocked anybody.',
      seenAs: 'blockedProfile');

  const ProfileListType(this.title, this.endpoint, this.emptyText,
      {this.seenAs});

  final String title;
  final String endpoint;
  final String emptyText;

  /// The name under which the server remembers which of these profiles were seen
  final String? seenAs;
}
