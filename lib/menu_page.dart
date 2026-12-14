import 'package:material_ui/material_ui.dart';

import 'app_style.dart';

/// Full-screen menu: settings and shortcuts, reached from the home screen's
/// top-right button.
class MenuPage extends StatefulWidget {
  const MenuPage({
    super.key,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.onOpenSavedWords,
    this.onOpenHiddenWords,
  });

  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final VoidCallback onOpenSavedWords;
  final VoidCallback? onOpenHiddenWords;

  @override
  State<MenuPage> createState() => _MenuPageState();
}

class _MenuPageState extends State<MenuPage> {
  late ThemeMode _mode = widget.themeMode;

  bool get _followsDevice => _mode == ThemeMode.system;

  bool _isDark(BuildContext context) =>
      _mode == ThemeMode.dark ||
      (_mode == ThemeMode.system &&
          MediaQuery.platformBrightnessOf(context) == Brightness.dark);

  void _setMode(ThemeMode mode) {
    setState(() => _mode = mode);
    widget.onThemeModeChanged(mode);
  }

  void _comingSoon(String what) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$what is not connected yet')));
  }

  void _openText(String title, String body) {
    Navigator.of(context).push(
      LafzRoute<void>(
        builder: (_) => _TextPage(title: title, body: body),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = _isDark(context);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 8, 8),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                  ),
                  Expanded(
                    child: Text(
                      'Menu',
                      textAlign: TextAlign.center,
                      style: serifStyle(
                        theme.textTheme.titleLarge,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 48),
                ],
              ),
            ),
            Divider(height: 1, color: scheme.outlineVariant),
            Expanded(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 680),
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
                    children: [
                      _Brand(theme: theme),
                      const SizedBox(height: 28),
                      _MenuGroup(
                        label: 'Library',
                        children: [
                          _MenuTile(
                            icon: Icons.bookmark_border_rounded,
                            title: 'Saved words',
                            onTap: widget.onOpenSavedWords,
                          ),
                          if (widget.onOpenHiddenWords != null)
                            _MenuTile(
                              icon: Icons.visibility_off_outlined,
                              title: 'Hidden words',
                              subtitle: 'Kept off the Word of the Day',
                              onTap: widget.onOpenHiddenWords,
                            ),
                        ],
                      ),
                      _MenuGroup(
                        label: 'General settings',
                        children: [
                          _MenuTile(
                            icon: Icons.dark_mode_outlined,
                            title: 'Dark mode',
                            subtitle: 'Dark & light',
                            trailing: Switch(
                              value: isDark,
                              onChanged: _followsDevice
                                  ? null
                                  : (on) => _setMode(
                                      on ? ThemeMode.dark : ThemeMode.light,
                                    ),
                            ),
                          ),
                          _MenuTile(
                            icon: Icons.brightness_auto_outlined,
                            title: 'Match device',
                            subtitle: 'Follow the system theme',
                            trailing: Switch(
                              value: _followsDevice,
                              onChanged: (on) => _setMode(
                                on
                                    ? ThemeMode.system
                                    : (isDark
                                          ? ThemeMode.dark
                                          : ThemeMode.light),
                              ),
                            ),
                          ),
                          _MenuTile(
                            icon: Icons.language_rounded,
                            title: 'Language',
                            subtitle: 'English',
                            onTap: () => _comingSoon('App language'),
                          ),
                        ],
                      ),
                      _MenuGroup(
                        label: 'About',
                        children: [
                          _MenuTile(
                            icon: Icons.help_outline_rounded,
                            title: 'About Lafz',
                            onTap: () => showAboutDialog(
                              context: context,
                              applicationName: 'Lafz',
                              applicationVersion: '1.0.0',
                              applicationLegalese: 'English · اردو dictionary',
                            ),
                          ),
                          _MenuTile(
                            icon: Icons.info_outline_rounded,
                            title: 'Terms & conditions',
                            onTap: () => _openText(
                              'Terms & conditions',
                              'Replace this text with your terms before release.',
                            ),
                          ),
                          _MenuTile(
                            icon: Icons.lock_outline_rounded,
                            title: 'Privacy policy',
                            onTap: () => _openText(
                              'Privacy policy',
                              'Replace this text with your privacy policy before release.',
                            ),
                          ),
                        ],
                      ),
                      _MenuGroup(
                        label: 'Support',
                        children: [
                          _MenuTile(
                            icon: Icons.star_outline_rounded,
                            title: 'Rate this app',
                            // TODO: wire up the in_app_review package.
                            onTap: () => _comingSoon('Rating'),
                          ),
                          _MenuTile(
                            icon: Icons.ios_share_rounded,
                            title: 'Share this app',
                            // TODO: wire up the share_plus package.
                            onTap: () => _comingSoon('Sharing'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          'Lafz · 1.0.0',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand({required this.theme});

  final ThemeData theme;

  @override
  Widget build(BuildContext context) {
    final scheme = theme.colorScheme;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          'Lafz',
          style: serifStyle(
            theme.textTheme.displaySmall,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(width: 12),
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: Text(
              'لفظ',
              style: theme.textTheme.headlineSmall?.copyWith(
                color: scheme.primary,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _MenuGroup extends StatelessWidget {
  const _MenuGroup({required this.label, required this.children});

  final String label;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 10),
            child: Text(
              label.toUpperCase(),
              style: theme.textTheme.labelSmall?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.6,
              ),
            ),
          ),
          Material(
            color: scheme.surface,
            shape: cardShape(scheme),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      indent: 74,
                      color: scheme.outlineVariant,
                    ),
                  children[i],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: scheme.primaryContainer,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 21, color: scheme.primary),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.bodyLarge),
                  if (subtitle != null)
                    Text(
                      subtitle!,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            trailing ??
                (onTap == null
                    ? const SizedBox.shrink()
                    : Icon(
                        Icons.chevron_right_rounded,
                        color: scheme.onSurfaceVariant,
                      )),
          ],
        ),
      ),
    );
  }
}

class _TextPage extends StatelessWidget {
  const _TextPage({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [Text(body, style: Theme.of(context).textTheme.bodyLarge)],
      ),
    );
  }
}
