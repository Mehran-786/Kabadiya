import 'package:flutter/material.dart';
import '../models/app_user.dart';
import '../screens/auth/welcome_screen.dart';
import '../screens/common/info_screen.dart';
import '../screens/common/notifications_screen.dart';
import '../screens/common/profile_screen.dart';
import '../screens/common/rates_screen.dart';
import '../services/auth_service.dart';
import '../services/prefs_service.dart';
import '../theme/app_theme.dart';
import '../utils/format.dart';
import 'kb_widgets.dart';

// One line in the drawer.
class DrawerEntry {
  final IconData icon;
  final String title;
  final Widget Function() screen; // the screen to open
  DrawerEntry(this.icon, this.title, this.screen);
}

// Drawer for secondary pages. The role home screens give their own extra entries,
// the common ones (notifications, rates, profile, about) are added here.
class AppDrawer extends StatelessWidget {
  final AppUser user;
  final List<DrawerEntry> extra;
  const AppDrawer({super.key, required this.user, this.extra = const []});

  void _open(BuildContext context, Widget screen) {
    Navigator.pop(context); // close the drawer
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return Drawer(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            color: AppColors.ink,
            padding: EdgeInsets.fromLTRB(20, MediaQuery.of(context).padding.top + 20, 20, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset('assets/images/logo-mark.png', height: 36)),
                    const SizedBox(width: 10),
                    const Text('Kabadiya', style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900)),
                  ],
                ),
                const SizedBox(height: 14),
                Text(user.fullName, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w800)),
                Text(user.email, style: const TextStyle(color: Colors.white70, fontSize: 13)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                      decoration: BoxDecoration(color: AppColors.lime, borderRadius: BorderRadius.circular(20)),
                      child: Text(roleNames[user.role] ?? user.role,
                          style: const TextStyle(color: AppColors.onLime, fontWeight: FontWeight.w700, fontSize: 12)),
                    ),
                    const SizedBox(width: 8),
                    StatusChip(user.verificationStatus),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.zero,
              children: [
                for (final e in extra)
                  ListTile(
                    leading: Icon(e.icon, color: AppColors.green700),
                    title: Text(e.title),
                    onTap: () => _open(context, e.screen()),
                  ),
                if (extra.isNotEmpty) const Divider(),
                SwitchListTile(
                  secondary: Icon(AppColors.dark ? Icons.dark_mode_rounded : Icons.dark_mode_outlined, color: AppColors.green700),
                  title: const Text('Dark mode'),
                  value: AppColors.dark,
                  onChanged: (v) {
                    ThemeController.set(v);
                    PrefsService.setDarkMode(v);
                  },
                ),
                ListTile(
                  leading: Icon(Icons.notifications_outlined, color: AppColors.green700),
                  title: const Text('Notifications'),
                  onTap: () => _open(context, const NotificationsScreen()),
                ),
                ListTile(
                  leading: Icon(Icons.price_change_outlined, color: AppColors.green700),
                  title: const Text('Market rates'),
                  onTap: () => _open(context, const RatesScreen()),
                ),
                ListTile(
                  leading: Icon(Icons.person_outline, color: AppColors.green700),
                  title: const Text('My profile'),
                  onTap: () => _open(context, const ProfileScreen()),
                ),
                ListTile(
                  leading: Icon(Icons.school_outlined, color: AppColors.green700),
                  title: const Text('App tutorial'),
                  onTap: () {
                    Navigator.pop(context); // close the drawer
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        fullscreenDialog: true,
                        builder: (ctx) => WelcomeScreen(role: user.role, onDone: () => Navigator.pop(ctx)),
                      ),
                    );
                  },
                ),
                ListTile(
                  leading: Icon(Icons.info_outline, color: AppColors.green700),
                  title: const Text('About, how it works, contact'),
                  onTap: () => _open(context, const InfoScreen()),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          ListTile(
            leading: Icon(Icons.logout, color: AppColors.red),
            title: Text('Log out', style: TextStyle(color: AppColors.red, fontWeight: FontWeight.w700)),
            onTap: () async {
              final ok = await confirmDialog(context, 'Log out', 'Do you want to log out?', yes: 'Log out');
              if (ok) {
                // pop to the first screen; AuthGate then shows the login screen
                if (context.mounted) Navigator.of(context).popUntil((r) => r.isFirst);
                await AuthService.logout();
              }
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }
}
