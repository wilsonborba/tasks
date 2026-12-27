/// Dedicated `/downloads` multi-platform release hub matching the
/// `annotations` `DownloadPage` + `InstallGrid` architecture (`AS3.MIG.02`).
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/settings.dart';
import '../../../../domain/models/auth_models.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../components/tasks_common_widgets.dart';
import '../../handlers/tasks_ui_formatters.dart';

/// Multi-platform direct distribution hub for Linux (x86_64), macOS,
/// iOS / iPadOS, and Android routed strictly through `api.asodya.com`.
class TasksDownloadsView extends StatefulWidget {
  const TasksDownloadsView({
    super.key,
    required this.settings,
    required this.authController,
    required this.onOpenUri,
    required this.onNavigateRoute,
    this.platformFilter,
  });

  static const Key refreshButtonKey =
      ValueKey<String>('tasks_downloads_refresh');
  static const Key sourceCommandKey =
      ValueKey<String>('tasks_downloads_source_command');
  static const Key iosGuideButtonKey =
      ValueKey<String>('tasks_downloads_ios_guide');

  static Key platformCardKey(DownloadPlatform platform) =>
      ValueKey<String>('tasks_downloads_card_${platform.name}');

  static Key platformDownloadKey(DownloadPlatform platform) =>
      ValueKey<String>('tasks_downloads_action_${platform.name}');

  final AppSettings settings;
  final AuthStateController authController;
  final ValueChanged<Uri> onOpenUri;
  final ValueChanged<String> onNavigateRoute;
  final DownloadPlatform? platformFilter;

  @override
  State<TasksDownloadsView> createState() => _TasksDownloadsViewState();
}

class _TasksDownloadsViewState extends State<TasksDownloadsView> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        widget.authController.loadDownloadCatalog();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final AsodyaColorTokens tokens = AsodyaThemeExtension.of(context).colors;
    final TextTheme textTheme = Theme.of(context).textTheme;

    return ListenableBuilder(
      listenable: widget.authController,
      builder: (BuildContext context, Widget? _) {
        final PlatformDownloadCatalog? catalog =
            widget.authController.downloadCatalog;
        final bool loading = widget.authController.isLoadingDownloads;
        final List<DownloadPlatform> visiblePlatforms =
            widget.platformFilter == null
                ? DownloadPlatform.values
                : <DownloadPlatform>[widget.platformFilter!];

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TasksSectionHeader(
              eyebrow: 'Direct Distribution',
              title: 'Download Tasks for Every Device',
              subtitle:
                  'Install native builds for Linux (x86_64), macOS, iOS and iPadOS, and Android. '
                  'All downloads and checksums resolve through api.asodya.com.',
              trailing: Wrap(
                spacing: AsodyaSpacing.sm,
                runSpacing: AsodyaSpacing.sm,
                children: <Widget>[
                  AsodyaButton(
                    key: TasksDownloadsView.refreshButtonKey,
                    label: 'Refresh',
                    size: AsodyaButtonSize.small,
                    variant: AsodyaButtonVariant.secondary,
                    loading: loading,
                    leading: const AsodyaIcon(AsodyaIcons.refresh, size: 14),
                    onPressed: () => widget.authController
                        .loadDownloadCatalog(forceRefresh: true),
                  ),
                  AsodyaButton(
                    label: 'GitHub Releases',
                    size: AsodyaButtonSize.small,
                    variant: AsodyaButtonVariant.ghost,
                    trailing:
                        const AsodyaIcon(AsodyaIcons.externalLink, size: 14),
                    onPressed: () => widget.onOpenUri(
                      catalog?.releasesPageUri ??
                          widget.settings.githubReleasesPageUri,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AsodyaSpacing.lg),
            Wrap(
              spacing: AsodyaSpacing.xs,
              runSpacing: AsodyaSpacing.xs,
              children: <Widget>[
                AsodyaButton(
                  label: 'All Platforms',
                  size: AsodyaButtonSize.small,
                  variant: widget.platformFilter == null
                      ? AsodyaButtonVariant.primary
                      : AsodyaButtonVariant.secondary,
                  onPressed: () => widget.onNavigateRoute('/downloads'),
                ),
                for (final DownloadPlatform p in DownloadPlatform.values)
                  AsodyaButton(
                    label: downloadPlatformTitle(p),
                    size: AsodyaButtonSize.small,
                    variant: widget.platformFilter == p
                        ? AsodyaButtonVariant.primary
                        : AsodyaButtonVariant.secondary,
                    onPressed: () =>
                        widget.onNavigateRoute('/downloads/${p.name}'),
                  ),
              ],
            ),
            const SizedBox(height: AsodyaSpacing.xl),
            if (loading && catalog == null)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: AsodyaSpacing.xxl),
                child: Center(child: CircularProgressIndicator()),
              )
            else
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  final double maxWidth = box.maxWidth.isFinite
                      ? box.maxWidth
                      : MediaQuery.sizeOf(context).width;
                  final int columns = widget.platformFilter != null
                      ? 1
                      : (maxWidth >= 960
                          ? 2
                          : (maxWidth >= 680 ? 2 : 1));
                  final double cardWidth = columns == 1
                      ? maxWidth
                      : (maxWidth - AsodyaSpacing.lg) / 2;

                  return Wrap(
                    spacing: AsodyaSpacing.lg,
                    runSpacing: AsodyaSpacing.lg,
                    children: <Widget>[
                      for (final DownloadPlatform platform in visiblePlatforms)
                        SizedBox(
                          width: cardWidth,
                          child: _buildPlatformCard(
                            context,
                            tokens,
                            textTheme,
                            platform,
                            catalog?[platform],
                          ),
                        ),
                    ],
                  );
                },
              ),
            const SizedBox(height: AsodyaSpacing.xxl),
            // Annotations-parity Build from Source + Updates sections.
            LayoutBuilder(
              builder: (BuildContext context, BoxConstraints box) {
                final double maxWidth = box.maxWidth.isFinite
                    ? box.maxWidth
                    : MediaQuery.sizeOf(context).width;
                final bool twoCols = maxWidth >= 820;
                final Widget sourceCard = AsodyaCard(
                  key: TasksDownloadsView.sourceCommandKey,
                  maxWidth: 640,
                  accentEdge: AsodyaAccentEdge.left,
                  accentColor: tokens.brandPurple,
                  padding: const EdgeInsets.all(AsodyaSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Build from Source',
                        style: textTheme.titleMedium?.copyWith(
                          color: tokens.inkPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AsodyaSpacing.xs),
                      Text(
                        'Tasks source code is public. Clone the repository and build locally with Flutter.',
                        style: textTheme.bodySmall?.copyWith(
                          color: tokens.inkMuted,
                        ),
                      ),
                      const SizedBox(height: AsodyaSpacing.md),
                      CommandCopyBox(
                        label: 'Git repository',
                        value: widget.settings.cloneCommand,
                        copyMessage: 'Git clone command copied.',
                      ),
                    ],
                  ),
                );
                final Widget updatesCard = AsodyaCard(
                  maxWidth: 640,
                  accentEdge: AsodyaAccentEdge.left,
                  accentColor: tokens.brandCyan,
                  padding: const EdgeInsets.all(AsodyaSpacing.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Updates and Verification',
                        style: textTheme.titleMedium?.copyWith(
                          color: tokens.inkPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AsodyaSpacing.xs),
                      Text(
                        'Re-run the Linux installer or download the latest release archive here whenever a new version ships. '
                        'Your workspaces and tasks remain synced in PostgreSQL and CouchDB.',
                        style: textTheme.bodySmall?.copyWith(
                          color: tokens.inkMuted,
                        ),
                      ),
                      const SizedBox(height: AsodyaSpacing.md),
                      Wrap(
                        spacing: AsodyaSpacing.sm,
                        runSpacing: AsodyaSpacing.sm,
                        children: <Widget>[
                          AsodyaButton(
                            label: 'Release Archive',
                            size: AsodyaButtonSize.small,
                            variant: AsodyaButtonVariant.secondary,
                            trailing: const AsodyaIcon(
                              AsodyaIcons.externalLink,
                              size: 13,
                            ),
                            onPressed: () => widget.onOpenUri(
                              widget.settings.githubReleasesPageUri,
                            ),
                          ),
                          AsodyaButton(
                            label: 'Source Repository',
                            size: AsodyaButtonSize.small,
                            variant: AsodyaButtonVariant.ghost,
                            trailing: const AsodyaIcon(
                              AsodyaIcons.externalLink,
                              size: 13,
                            ),
                            onPressed: () => widget.onOpenUri(
                              widget.settings.githubRepoPageUri,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );

                if (!twoCols) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      sourceCard,
                      const SizedBox(height: AsodyaSpacing.lg),
                      updatesCard,
                    ],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(child: sourceCard),
                    const SizedBox(width: AsodyaSpacing.lg),
                    Expanded(child: updatesCard),
                  ],
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildPlatformCard(
    BuildContext context,
    AsodyaColorTokens tokens,
    TextTheme textTheme,
    DownloadPlatform platform,
    PlatformReleaseLookup? lookup,
  ) {
    final ReleaseLookupStatus status =
        lookup?.status ?? ReleaseLookupStatus.unavailable;
    final ReleaseAssetMetadata? asset = lookup?.asset;
    final bool available = status == ReleaseLookupStatus.available &&
        asset != null;

    final AsodyaBadgeTone statusTone = switch (status) {
      ReleaseLookupStatus.available => AsodyaBadgeTone.success,
      ReleaseLookupStatus.unavailable => AsodyaBadgeTone.neutral,
      ReleaseLookupStatus.error => AsodyaBadgeTone.warning,
    };

    final String statusLabel = switch (status) {
      ReleaseLookupStatus.available => 'Available',
      ReleaseLookupStatus.unavailable => 'Not published yet',
      ReleaseLookupStatus.error => 'Release check unavailable',
    };

    final Uri fallbackProxyUri = switch (platform) {
      DownloadPlatform.linux =>
        widget.settings.tasksApiUri('/downloads/linux-x64/tar.gz'),
      DownloadPlatform.macos =>
        widget.settings.tasksApiUri('/downloads/macos/installer.dmg'),
      DownloadPlatform.android =>
        widget.settings.tasksApiUri('/downloads/android/apk'),
      DownloadPlatform.ios =>
        widget.settings.tasksApiUri('/downloads/ios/manual.ipa'),
    };
    final Uri effectiveDownloadUri = asset?.downloadUrl ?? fallbackProxyUri;
    final String? command = platform == DownloadPlatform.linux
        ? (asset?.installCommand ?? widget.settings.linuxInstallCommand)
        : null;
    final List<String> steps = _installSteps(platform);

    return AsodyaCard(
      key: TasksDownloadsView.platformCardKey(platform),
      maxWidth: null,
      accentEdge: AsodyaAccentEdge.left,
      accentColor: available ? tokens.brandGreen : tokens.border,
      padding: const EdgeInsets.all(AsodyaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints box) {
              final bool stackBadge =
                  box.maxWidth.isFinite && box.maxWidth < 290;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      AsodyaIcon(
                        _platformIcon(platform),
                        size: 20,
                        color: available ? tokens.brandGreen : tokens.inkMuted,
                      ),
                      const SizedBox(width: AsodyaSpacing.sm),
                      Expanded(
                        child: Text(
                          downloadPlatformTitle(platform),
                          style: textTheme.titleLarge?.copyWith(
                            color: tokens.inkPrimary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (!stackBadge)
                        AsodyaBadge(label: statusLabel, tone: statusTone),
                    ],
                  ),
                  if (stackBadge) ...<Widget>[
                    const SizedBox(height: AsodyaSpacing.xs),
                    AsodyaBadge(label: statusLabel, tone: statusTone),
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          Text(
            downloadPlatformPackageHint(platform),
            style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
          ),
          const SizedBox(height: AsodyaSpacing.md),
          if (available) ...<Widget>[
            Wrap(
              spacing: AsodyaSpacing.xs,
              runSpacing: AsodyaSpacing.xs,
              children: <Widget>[
                AsodyaBadge(
                  label: 'v${asset.version}',
                  tone: AsodyaBadgeTone.info,
                ),
                AsodyaBadge(
                  label: formatByteSize(asset.sizeBytes),
                  tone: AsodyaBadgeTone.neutral,
                ),
                AsodyaBadge(
                  label: asset.filename,
                  tone: AsodyaBadgeTone.neutral,
                ),
              ],
            ),
            if (asset.sha256 != null && asset.sha256!.isNotEmpty) ...<Widget>[
              const SizedBox(height: AsodyaSpacing.md),
              CommandCopyBox(
                label: 'SHA-256 checksum',
                value: asset.sha256!,
                copyMessage: 'SHA-256 checksum copied.',
              ),
            ],
          ] else
            Text(
              status == ReleaseLookupStatus.error
                  ? 'Could not reach the release catalog right now. Try refreshing in a moment.'
                  : 'Waiting for published ${downloadPlatformTitle(platform)} artifact via api.asodya.com.',
              style: textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
            ),
          if (command != null) ...<Widget>[
            const SizedBox(height: AsodyaSpacing.md),
            CommandCopyBox(
              label: 'Terminal install command',
              value: command,
              copyMessage: 'Linux install command copied.',
            ),
          ],
          const SizedBox(height: AsodyaSpacing.md),
          Wrap(
            spacing: AsodyaSpacing.sm,
            runSpacing: AsodyaSpacing.sm,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              AsodyaButton(
                key: TasksDownloadsView.platformDownloadKey(platform),
                label: available
                    ? 'Download ${asset.filename}'
                    : _defaultDownloadLabel(platform),
                size: AsodyaButtonSize.medium,
                variant: available
                    ? AsodyaButtonVariant.primary
                    : AsodyaButtonVariant.secondary,
                leading: const AsodyaIcon(AsodyaIcons.download, size: 16),
                onPressed: available
                    ? () => widget.onOpenUri(effectiveDownloadUri)
                    : null,
              ),
              if (platform == DownloadPlatform.ios)
                AsodyaButton(
                  key: TasksDownloadsView.iosGuideButtonKey,
                  label: 'How to install (.ipa)',
                  size: AsodyaButtonSize.small,
                  variant: AsodyaButtonVariant.ghost,
                  onPressed: () => _showManualIosInstructions(context, tokens),
                ),
            ],
          ),
          const SizedBox(height: AsodyaSpacing.md),
          Divider(height: 1, color: tokens.border),
          const SizedBox(height: AsodyaSpacing.md),
          Text(
            'Install Steps',
            style: textTheme.labelLarge?.copyWith(
              color: tokens.inkPrimary,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: AsodyaSpacing.xs),
          for (int i = 0; i < steps.length; i++)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '${i + 1}. ${steps[i]}',
                style: textTheme.bodySmall?.copyWith(color: tokens.inkMuted),
              ),
            ),
        ],
      ),
    );
  }

  String _defaultDownloadLabel(DownloadPlatform platform) {
    switch (platform) {
      case DownloadPlatform.linux:
        return 'Download Linux (.tar.gz)';
      case DownloadPlatform.macos:
        return 'Download macOS (.dmg)';
      case DownloadPlatform.android:
        return 'Download Android (.apk)';
      case DownloadPlatform.ios:
        return 'Download iOS (.ipa)';
    }
  }

  List<String> _installSteps(DownloadPlatform platform) {
    switch (platform) {
      case DownloadPlatform.linux:
        return const <String>[
          'Copy and run the terminal command above or download the .tar.gz archive.',
          'Extract the bundle directory and add tasks to your desktop launcher or PATH.',
          'Verify the extracted binary checksum against the published SHA-256 above.',
        ];
      case DownloadPlatform.macos:
        return const <String>[
          'Download the .dmg disk image from api.asodya.com and verify its SHA-256.',
          'Open the disk image and drag Tasks.app into Applications.',
          'For development builds without notarization, Control-click Tasks.app and choose Open once.',
        ];
      case DownloadPlatform.ios:
        return const <String>[
          'Download the unsigned manual .ipa package from api.asodya.com.',
          'Sign it with your Apple Developer identity or sideloading tool before installing.',
          'Trust the developer certificate on iPhone or iPad under Settings > General > VPN & Device Management.',
        ];
      case DownloadPlatform.android:
        return const <String>[
          'Download the signed .apk installer from api.asodya.com.',
          'Confirm the SHA-256 checksum matches the hash displayed on this card.',
          'Open the APK on your Android device and allow installs from your browser or file manager.',
        ];
    }
  }

  Future<void> _showManualIosInstructions(
    BuildContext context,
    AsodyaColorTokens tokens,
  ) {
    return showDialog<void>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Manual iOS and iPadOS Installation'),
        content: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'The manual .ipa package is unsigned and intended for user-managed signing on iPhone and iPad.',
                  style: Theme.of(dialogContext).textTheme.bodyMedium?.copyWith(
                        color: tokens.inkMuted,
                      ),
                ),
                const SizedBox(height: AsodyaSpacing.md),
                const Text(
                  '1. Download tasks-ios-universal-manual.ipa via api.asodya.com.\n'
                  '2. Sign and sideload using Xcode, Apple Configurator, AltStore, or Sideloadly.\n'
                  '3. Enable Developer Mode and trust your certificate in Settings before opening Tasks.',
                ),
                const SizedBox(height: AsodyaSpacing.md),
                Wrap(
                  spacing: AsodyaSpacing.sm,
                  runSpacing: AsodyaSpacing.xs,
                  children: <Widget>[
                    AsodyaButton(
                      label: 'AltStore macOS Guide',
                      size: AsodyaButtonSize.small,
                      variant: AsodyaButtonVariant.ghost,
                      trailing: const AsodyaIcon(
                        AsodyaIcons.externalLink,
                        size: 13,
                      ),
                      onPressed: () => widget.onOpenUri(
                        Uri.parse(
                          'https://faq.altstore.io/altstore-classic/how-to-install-altstore-macos',
                        ),
                      ),
                    ),
                    AsodyaButton(
                      label: 'AltStore Windows Guide',
                      size: AsodyaButtonSize.small,
                      variant: AsodyaButtonVariant.ghost,
                      trailing: const AsodyaIcon(
                        AsodyaIcons.externalLink,
                        size: 13,
                      ),
                      onPressed: () => widget.onOpenUri(
                        Uri.parse(
                          'https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        actions: <Widget>[
          AsodyaButton(
            label: 'Close',
            size: AsodyaButtonSize.small,
            variant: AsodyaButtonVariant.secondary,
            onPressed: () => Navigator.of(dialogContext).pop(),
          ),
        ],
      ),
    );
  }

  AsodyaIconData _platformIcon(DownloadPlatform platform) {
    switch (platform) {
      case DownloadPlatform.linux:
        return AsodyaIcons.terminal;
      case DownloadPlatform.macos:
        return AsodyaIcons.deviceLaptop;
      case DownloadPlatform.android:
        return AsodyaIcons.deviceMobile;
      case DownloadPlatform.ios:
        return AsodyaIcons.deviceTablet;
    }
  }
}
