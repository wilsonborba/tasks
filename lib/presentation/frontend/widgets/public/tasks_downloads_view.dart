/// Dedicated `/downloads` multi-platform release hub wired to
/// `ReleaseDownloadsClient` (`AS3.MIG.02`).
library;

import 'package:asodya_ui/asodya_ui.dart';
import 'package:flutter/material.dart';

import '../../../../core/settings.dart';
import '../../../../domain/models/auth_models.dart';
import '../../../../domain/services/tasks_state_controller.dart';
import '../../components/tasks_common_widgets.dart';
import '../../handlers/tasks_ui_formatters.dart';

/// Multi-platform direct distribution hub matching the `annotations` release
/// pattern for Linux, macOS, Android, and iOS.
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

  static Key platformCardKey(DownloadPlatform platform) =>
      ValueKey<String>('tasks_downloads_card_${platform.name}');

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
                  'Install signed packages for Linux, macOS, Android, and iOS '
                  'with verified SHA-256 checksums.',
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
              Wrap(
                spacing: AsodyaSpacing.lg,
                runSpacing: AsodyaSpacing.lg,
                children: <Widget>[
                  for (final DownloadPlatform platform in visiblePlatforms)
                    _buildPlatformCard(
                      context,
                      tokens,
                      textTheme,
                      platform,
                      catalog?[platform],
                    ),
                ],
              ),
            const SizedBox(height: AsodyaSpacing.xl),
            AsodyaCard(
              maxWidth: 760,
              accentEdge: AsodyaAccentEdge.left,
              accentColor: tokens.brandCyan,
              padding: const EdgeInsets.all(AsodyaSpacing.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Linux Quick Install Script',
                    style: textTheme.titleMedium?.copyWith(
                      color: tokens.inkPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: AsodyaSpacing.xs),
                  Text(
                    'Run this command in a Linux terminal after a Linux release is published.',
                    style: textTheme.bodySmall?.copyWith(
                      color: tokens.inkMuted,
                    ),
                  ),
                  const SizedBox(height: AsodyaSpacing.md),
                  CommandCopyBox(
                    label: 'Shell command',
                    value: widget.settings.linuxInstallCommand,
                    copyMessage: 'Linux install command copied.',
                  ),
                ],
              ),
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

    return AsodyaCard(
      key: TasksDownloadsView.platformCardKey(platform),
      maxWidth: 560,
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
            if (asset.installCommand != null &&
                asset.installCommand!.isNotEmpty) ...<Widget>[
              const SizedBox(height: AsodyaSpacing.md),
              CommandCopyBox(
                label: 'Install command',
                value: asset.installCommand!,
                copyMessage: 'Install command copied.',
              ),
            ],
            const SizedBox(height: AsodyaSpacing.md),
            AsodyaButton(
              label: 'Download ${asset.filename}',
              leading: const AsodyaIcon(AsodyaIcons.download, size: 16),
              onPressed: () => widget.onOpenUri(asset.downloadUrl),
            ),
          ] else ...<Widget>[
            Text(
              status == ReleaseLookupStatus.error
                  ? 'Could not reach the release catalog right now. Try refreshing or check GitHub Releases.'
                  : 'No published ${downloadPlatformTitle(platform)} package is live yet. Check GitHub Releases for upcoming builds.',
              style: textTheme.bodyMedium?.copyWith(color: tokens.inkMuted),
            ),
            const SizedBox(height: AsodyaSpacing.md),
            AsodyaButton(
              label: 'Check GitHub Releases',
              size: AsodyaButtonSize.small,
              variant: AsodyaButtonVariant.secondary,
              trailing: const AsodyaIcon(AsodyaIcons.externalLink, size: 14),
              onPressed: () =>
                  widget.onOpenUri(widget.settings.githubReleasesPageUri),
            ),
          ],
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
