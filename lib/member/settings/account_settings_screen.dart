import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/member_provider.dart';
import '../../services/chat_socket.dart';
import '../../theme/js.dart';
import '../member_shell.dart';
import 'notification_settings_screen.dart';
import 'opening_messages_screen.dart';

/// Account & Settings, laid out like Jeevansathi's: groups of rows and Logout at the bottom.
class AccountSettingsScreen extends StatelessWidget {
  const AccountSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    Widget group(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 4),
          child: Text(title, style: const TextStyle(fontSize: 13.5, color: Js.muted)),
        );
    Widget row(String label, VoidCallback onTap) => InkWell(
          onTap: onTap,
          child: Container(
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.symmetric(vertical: 17),
            decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Js.line))),
            child: Row(children: [
              Expanded(
                  child:
                      Text(label, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w600, color: Js.ink))),
              const Icon(Icons.chevron_right, color: Color(0xFF6B7280), size: 20),
            ]),
          ),
        );

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(backgroundColor: Colors.white, surfaceTintColor: Colors.white),
      body: ListView(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, 0),
          child: Text('Account & Settings', style: Js.h1),
        ),
        group('Manage Account'),
        row('Privacy Settings', () => context.push('/privacy-settings')),
        row('Change Password', () => context.push('/change-password')),
        row('Hide/Delete Profile', () => context.push('/hide-delete-profile')),
        row('Manage Membership', () {
          context.go('/?tab=3');
          MemberShell.tab.value = 3;
        }),
        group('Opening Messages'),
        row('Manage Opening Messages',
            () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const OpeningMessagesScreen()))),
        group('Notifications'),
        row('Notification Settings',
            () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const NotificationSettingsScreen()))),
        group('Lists'),
        row('Ignored & Blocked Profiles',
            () => context.push('/inbox?title=Ignored%20%26%20Blocked&lists=ignored,blocked')),
        group('About'),
        row('Feedback', () => context.push('/feedback')),
        row('Terms & Conditions', () => context.push('/terms')),
        row('Privacy Policy', () => context.push('/privacy')),
        const SizedBox(height: 40),
      ]),
      bottomNavigationBar: SafeArea(
        child: Material(
          color: Js.greyBg,
          child: InkWell(
            onTap: () => logout(context),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20, vertical: 20),
              child: Row(children: [
                Icon(Icons.logout, color: Js.text),
                SizedBox(width: 14),
                Text('Logout', style: TextStyle(fontSize: 17, color: Js.text)),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  static Future<void> logout(BuildContext context) async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Log out?'),
        content: const Text('You can log in again with your phone number and password.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(c, true), child: const Text('Log out', style: TextStyle(color: Js.red))),
        ],
      ),
    );
    if (yes != true || !context.mounted) return;
    ChatSocket.instance.disconnect();
    context.read<MemberProvider>().clear();
    await context.read<AuthProvider>().logout();
    if (context.mounted) context.go('/welcome');
  }
}
