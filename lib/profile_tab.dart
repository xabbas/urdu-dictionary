import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_style.dart';
import 'common_widgets.dart';
import 'data/dictionary_repository.dart';
import 'legal_pages.dart';
import 'palette_picker.dart';
import 'word_lists.dart';

/// Library, appearance and about. Replaces the old full-screen menu.
class ProfileTab extends StatefulWidget {
  const ProfileTab({
    super.key,
    required this.repository,
    required this.onOpenEntry,
    required this.themeMode,
    required this.onThemeModeChanged,
    required this.palette,
    required this.onPaletteChanged,
  });

  final DictionaryDataSource repository;
  final OpenEntry onOpenEntry;
  final ThemeMode themeMode;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final LafzPalette palette;
  final ValueChanged<LafzPalette> onPaletteChanged;

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  late ThemeMode _mode = widget.themeMode;

  bool get _followsDevice => _mode == ThemeMode.system;

  /// Black and White set the light or dark look themselves.
  bool get _locked => widget.palette.forcedBrightness != null;

  bool _isDark(BuildContext context) {
    final forced = widget.palette.forcedBrightness;
    if (forced != null) return forced == Brightness.dark;
    return _mode == ThemeMode.dark ||
        (_mode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);
  }

  ExploreDataSource? get _explore {
    final repository = widget.repository;
    return repository is ExploreDataSource
        ? repository as ExploreDataSource
        : null;
  }

  WordOfDayDataSource? get _wordSource {
    final repository = widget.repository;
    return repository is WordOfDayDataSource
        ? repository as WordOfDayDataSource
        : null;
  }

  void _setMode(ThemeMode mode) {
    setState(() => _mode = mode);
    widget.onThemeModeChanged(mode);
  }

  void _comingSoon(String what) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text('$what is not connected yet')));
  }

  void _openLegal(String title, List<LegalSection> sections) {
    unawaited(
      Navigator.of(context).push(
        LafzRoute<void>(
          builder: (_) => LegalPage(title: title, sections: sections),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = _isDark(context);
    final explore = _explore;
    final words = _wordSource;

    return SafeArea(
      bottom: false,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 32),
            children: [
              _Brand(theme: theme),
              const SizedBox(height: 24),
              _MenuGroup(
                label: 'Library',
                children: [
                  if (explore != null)
                    _MenuTile(
                      icon: Icons.schedule_rounded,
                      title: 'Recent words',
                      onTap: () => unawaited(
                        openRecentWords(context, explore, widget.onOpenEntry),
                      ),
                    ),
                  _MenuTile(
                    icon: Icons.bookmark_border_rounded,
                    title: 'Saved words',
                    onTap: () => unawaited(
                      openSavedWords(
                        context,
                        widget.repository,
                        widget.onOpenEntry,
                      ),
                    ),
                  ),
                  if (words != null)
                    _MenuTile(
                      icon: Icons.visibility_off_outlined,
                      title: 'Hidden words',
                      subtitle: 'Kept off the Word of the Day',
                      onTap: () => unawaited(openHiddenWords(context, words)),
                    ),
                ],
              ),
              _MenuGroup(
                label: 'Appearance',
                children: [
                  _MenuTile(
                    icon: Icons.palette_outlined,
                    title: 'Color theme',
                    subtitle: widget.palette.label,
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 18,
                          height: 18,
                          decoration: BoxDecoration(
                            color: scheme.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: scheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                    onTap: () => unawaited(
                      showPaletteSheet(
                        context,
                        current: widget.palette,
                        onChanged: widget.onPaletteChanged,
                      ),
                    ),
                  ),
                  _MenuTile(
                    icon: Icons.dark_mode_outlined,
                    title: 'Dark mode',
                    subtitle: _locked
                        ? 'Set by the ${widget.palette.label} theme'
                        : 'Dark & light',
                    trailing: Switch(
                      value: isDark,
                      onChanged: (_locked || _followsDevice)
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
                      value: !_locked && _followsDevice,
                      onChanged: _locked
                          ? null
                          : (on) => _setMode(
                              on
                                  ? ThemeMode.system
                                  : (isDark ? ThemeMode.dark : ThemeMode.light),
                            ),
                    ),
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
                    icon: Icons.description_outlined,
                    title: 'Terms of service',
                    onTap: () => _openLegal('Terms of service', termsOfService),
                  ),
                  _MenuTile(
                    icon: Icons.lock_outline_rounded,
                    title: 'Privacy policy',
                    onTap: () => _openLegal('Privacy policy', privacyPolicy),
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
          child: UrduText(
            'لفظ',
            style: theme.textTheme.headlineSmall?.copyWith(
              color: scheme.primary,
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
