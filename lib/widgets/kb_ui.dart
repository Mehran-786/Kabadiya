import 'package:flutter/material.dart';

import '../screens/common/notifications_screen.dart';
import '../services/notification_service.dart';
import '../services/realtime_service.dart';
import '../theme/app_theme.dart';

// Building blocks of the new look: round buttons, big cards, tags, setting rows.

// Round dark button (bell, menu ...). Optional small mint dot for "something new".
class RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final bool dot;
  final bool light;
  final String? tooltip;
  const RoundIconButton({super.key, required this.icon, required this.onTap, this.dot = false, this.light = false, this.tooltip});

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip ?? '',
      child: InkResponse(
        onTap: onTap,
        radius: 26,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: light ? AppColors.surface : AppColors.ink,
                border: light ? Border.all(color: AppColors.border) : null,
              ),
              child: Icon(icon, size: 21, color: light ? AppColors.green900 : Colors.white),
            ),
            if (dot)
              Positioned(
                right: 9,
                top: 9,
                child: Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.ink, width: 1.5),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// Bell that shows a dot when there are unread notifications (updates live).
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  int _unread = 0;

  @override
  void initState() {
    super.initState();
    _load();
    RealtimeService.changes.addListener(_load);
  }

  @override
  void dispose() {
    RealtimeService.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final n = await NotificationService.unreadCount();
      if (mounted) setState(() => _unread = n);
    } catch (_) {
      // the dot is only a hint; ignore errors
    }
  }

  @override
  Widget build(BuildContext context) {
    return RoundIconButton(
      icon: Icons.notifications_none_rounded,
      dot: _unread > 0,
      tooltip: 'Notifications',
      onTap: () async {
        await Navigator.push(context, MaterialPageRoute(builder: (_) => const NotificationsScreen()));
        _load();
      },
    );
  }
}

// Small rounded tag, like "15 min" on the cards.
class PillTag extends StatelessWidget {
  final String text;
  final bool dark; // for use on a black card
  final IconData? icon;
  const PillTag(this.text, {super.key, this.dark = false, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: dark ? Colors.white.withValues(alpha: 0.12) : AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: dark ? null : Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[Icon(icon, size: 14, color: dark ? Colors.white : AppColors.green900), const SizedBox(width: 4)],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: dark ? Colors.white : AppColors.green900),
            ),
          ),
        ],
      ),
    );
  }
}

// Round arrow button used on the right of the cards.
class CircleGo extends StatelessWidget {
  final Color color;
  final Color iconColor;
  final IconData icon;
  final double size;
  const CircleGo({
    super.key,
    this.color = AppColors.lime,
    this.iconColor = AppColors.onLime,
    this.icon = Icons.arrow_forward_rounded,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: Icon(icon, color: iconColor, size: size * 0.5),
    );
  }
}

// Big square-ish card: black, white or mint. Title on top, a tag and an arrow at the bottom.
class HeroCard extends StatelessWidget {
  final String title;
  final String tag;
  final IconData? icon;
  final String style; // 'dark' | 'light' | 'mint'
  final VoidCallback onTap;
  const HeroCard({super.key, required this.title, required this.tag, required this.onTap, this.icon, this.style = 'light'});

  @override
  Widget build(BuildContext context) {
    final dark = style == 'dark';
    final bg = dark ? AppColors.ink : (style == 'mint' ? AppColors.lime : AppColors.surface);
    final fg = dark ? Colors.white : (style == 'mint' ? AppColors.onLime : AppColors.green900);
    return Material(
      color: bg,
      borderRadius: BorderRadius.circular(26),
      child: InkWell(
        borderRadius: BorderRadius.circular(26),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 150),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26),
            border: style == 'light' ? Border.all(color: AppColors.border) : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (icon != null) Icon(icon, color: fg.withValues(alpha: 0.8), size: 22),
              if (icon != null) const SizedBox(height: 8),
              Text(
                title,
                style: TextStyle(color: fg, fontSize: 20, height: 1.15, fontWeight: FontWeight.w700, letterSpacing: -0.4),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: PillTag(tag, dark: dark),
                    ),
                  ),
                  const SizedBox(width: 6),
                  CircleGo(
                    size: 34,
                    color: dark || AppColors.dark ? AppColors.lime : AppColors.ink,
                    iconColor: dark || AppColors.dark ? AppColors.onLime : Colors.white,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// Wide coloured card, like "Morning Gratitude": title, tags and a white round arrow.
class ActionTile extends StatelessWidget {
  final String title;
  final List<String> tags;
  final Widget? leading;
  final bool mint;
  final VoidCallback onTap;
  const ActionTile({super.key, required this.title, required this.onTap, this.tags = const [], this.leading, this.mint = true});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(24),
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: mint ? AppColors.limeGradient : null,
            borderRadius: BorderRadius.circular(24),
            border: mint ? null : Border.all(color: AppColors.border),
          ),
          child: InkWell(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
              child: Row(
                children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 12)],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title, style: const TextStyle(fontSize: 16.5, fontWeight: FontWeight.w700, letterSpacing: -0.2)),
                        if (tags.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          Wrap(spacing: 6, runSpacing: 6, children: [for (final t in tags) PillTag(t)]),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  CircleGo(color: mint ? Colors.white : AppColors.lime, size: 44),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// "Special for you        See all >"
class SectionHeader extends StatelessWidget {
  final String title;
  final String? action;
  final VoidCallback? onAction;
  const SectionHeader(this.title, {super.key, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 22, bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700, letterSpacing: -0.3)),
          ),
          if (action != null)
            InkWell(
              borderRadius: BorderRadius.circular(20),
              onTap: onAction,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Row(
                  children: [
                    Text(
                      action!,
                      style: TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      width: 24,
                      height: 24,
                      decoration: BoxDecoration(color: AppColors.surface, shape: BoxShape.circle),
                      child: Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.green900),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

// Black card with a quote mark box, like "Every day is a new opportunity".
class QuoteCard extends StatelessWidget {
  final String text;
  const QuoteCard(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(24)),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(color: AppColors.lime, borderRadius: BorderRadius.circular(14)),
            child: const Icon(Icons.format_quote_rounded, color: AppColors.onLime),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(color: Colors.white, fontSize: 14.5, height: 1.35, fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }
}

// Coloured status banner (waiting for approval etc.), rounded like the cards.
class NoticeBanner extends StatelessWidget {
  final String text;
  final Color color;
  final Color background;
  final String? action;
  final VoidCallback? onAction;
  const NoticeBanner({super.key, required this.text, required this.color, required this.background, this.action, this.onAction});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(20)),
      child: Row(
        children: [
          Icon(Icons.info_outline_rounded, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(color: color, fontWeight: FontWeight.w600),
            ),
          ),
          if (action != null)
            TextButton(
              onPressed: onAction,
              child: Text(action!, style: TextStyle(color: color)),
            ),
        ],
      ),
    );
  }
}

// Top bar of the three home screens: round menu button, title (or "Hello, name 👋") and the bell.
AppBar kbHomeBar({required String title, String? greetName}) {
  return AppBar(
    title: greetName == null
        ? Text(title)
        : FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              'Hello, $greetName \u{1F44B}',
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.6),
            ),
          ),
    actions: const [NotificationBell(), SizedBox(width: 14)],
  );
}

// Tabs as a white pill track with a black pill on the selected tab.
// Works in the body of a screen and as AppBar.bottom.
class KbTabBar extends StatelessWidget implements PreferredSizeWidget {
  final List<Widget> tabs;
  final bool isScrollable;
  const KbTabBar({super.key, required this.tabs, this.isScrollable = false});

  @override
  Size get preferredSize => const Size.fromHeight(66);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: AppColors.border),
        ),
        child: TabBar(
          isScrollable: isScrollable,
          tabAlignment: isScrollable ? TabAlignment.start : TabAlignment.fill,
          labelPadding: const EdgeInsets.symmetric(horizontal: 14),
          tabs: tabs,
        ),
      ),
    );
  }
}

// Padding for a scrolling page inside a home tab: the extra bottom space (the height of the
// see-through bottom bar, given by Scaffold.extendBody) lets the last item scroll above the bar.
EdgeInsets kbPagePadding(BuildContext context, [double all = 16]) {
  return EdgeInsets.fromLTRB(all, all, all, all + MediaQuery.paddingOf(context).bottom);
}
