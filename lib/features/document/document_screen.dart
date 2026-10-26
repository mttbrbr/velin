import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../application/document_controller.dart';
import '../../domain/scan.dart';
import '../../l10n/app_localizations.dart';
import 'export_sheet.dart';
import 'style_sheet.dart';

/// The working document: one large page at a time, its tools, and a
/// reorderable strip of every page.
class DocumentScreen extends ConsumerStatefulWidget {
  const DocumentScreen({
    required this.onCapture,
    required this.onCrop,
    super.key,
  });
  final Future<void> Function(BuildContext) onCapture;
  final Future<void> Function(BuildContext, String pageId) onCrop;
  @override
  ConsumerState<DocumentScreen> createState() => _DocumentScreenState();
}

class _DocumentScreenState extends ConsumerState<DocumentScreen> {
  final PageController _pager = PageController();
  final ScrollController _strip = ScrollController();
  String? _currentId;
  int _lastIndex = 0;
  int _pageCount = 0;
  bool _original = false;

  /// After capture/import, show the first page that was added.
  bool _followNew = false;

  DocumentController get _controller => ref.read(documentProvider.notifier);

  @override
  void dispose() {
    _pager.dispose();
    _strip.dispose();
    super.dispose();
  }

  void _show(int index, {bool animate = true}) {
    final pages = ref.read(documentProvider).pages;
    if (index < 0 || index >= pages.length) return;
    setState(() {
      _currentId = pages[index].id;
      _lastIndex = index;
      _original = false;
    });
    _controller.prioritize(pages[index].id);
    if (!_pager.hasClients) return;
    if (animate) {
      unawaited(
        _pager.animateToPage(
          index,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
        ),
      );
    } else {
      _pager.jumpToPage(index);
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final state = ref.watch(documentProvider);
    final pages = state.pages;
    if (pages.isEmpty) return const Scaffold();
    var index = pages.indexWhere((p) => p.id == _currentId);
    if (_followNew && pages.length > _pageCount) {
      _followNew = false;
      index = _pageCount;
    } else if (index < 0) {
      // After a deletion, show the neighbour of the removed page.
      index = _lastIndex.clamp(0, pages.length - 1);
    }
    _currentId = pages[index].id;
    _pageCount = pages.length;
    _lastIndex = index;
    final page = pages[index];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pager.hasClients) return;
      if (_pager.page?.round() != index &&
          !_pager.position.isScrollingNotifier.value) {
        _pager.jumpToPage(index);
      }
    });
    final busy = state.exporting;
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: text.discard,
          icon: const Icon(Icons.close),
          onPressed: busy ? null : () => _confirmDiscard(pages.length),
        ),
        title: Text(text.pageCount(pages.length)),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(48, 44),
                padding: const EdgeInsets.symmetric(horizontal: 16),
              ),
              onPressed: busy ? null : _export,
              icon: const Icon(Icons.picture_as_pdf_outlined, size: 20),
              label: Text(text.export),
            ),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: PageView.builder(
                controller: _pager,
                itemCount: pages.length,
                onPageChanged: (i) {
                  setState(() {
                    _currentId = pages[i].id;
                    _lastIndex = i;
                    _original = false;
                  });
                  _controller.prioritize(pages[i].id);
                },
                itemBuilder: (_, i) => _PageImage(
                  key: ValueKey(pages[i].id),
                  page: pages[i],
                  original: _original && i == index,
                  pending: state.pending(pages[i]),
                  failed: state.failed(pages[i]),
                  onRetry: () => _controller.retry(pages[i].id),
                ),
              ),
            ),
            SizedBox(
              height: 48,
              child: Center(
                child: page.needsReview && page.analyzed
                    ? Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                text.checkEdges,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton.icon(
                              onPressed: busy
                                  ? null
                                  : () => _controller.confirmEdges(page.id),
                              icon: const Icon(Icons.check, size: 18),
                              label: Text(text.edgesCorrect),
                            ),
                          ],
                        ),
                      )
                    : Text(
                        text.pageOf(index + 1, pages.length),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
              ),
            ),
            _Toolbar(
              children: [
                _Tool(
                  icon: Icons.crop_free,
                  label: text.edgesShort,
                  tooltip: text.edges,
                  onPressed: busy
                      ? null
                      : () => widget.onCrop(context, page.id),
                ),
                _Tool(
                  icon: Icons.rotate_90_degrees_cw_outlined,
                  label: text.rotateShort,
                  tooltip: text.rotate,
                  onPressed: busy ? null : () => _controller.rotate(page.id),
                ),
                _Tool(
                  icon: Icons.tune,
                  label: text.style,
                  tooltip: text.style,
                  onPressed: busy ? null : () => _openStyle(page.id),
                ),
                _Tool(
                  icon: Icons.compare_outlined,
                  label: text.compareShort,
                  tooltip: text.compare,
                  selected: _original,
                  onPressed: () => setState(() => _original = !_original),
                ),
                _Tool(
                  icon: Icons.delete_outline,
                  label: text.deleteShort,
                  tooltip: text.deletePage,
                  onPressed: busy ? null : () => _delete(page.id),
                ),
              ],
            ),
            const Divider(height: 1),
            SizedBox(
              height: 104,
              child: Row(
                children: [
                  Expanded(
                    child: ReorderableListView.builder(
                      scrollController: _strip,
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                      itemCount: pages.length,
                      onReorderItem: busy ? (_, _) {} : _controller.movePage,
                      proxyDecorator: (child, _, _) => Material(
                        type: MaterialType.transparency,
                        child: child,
                      ),
                      itemBuilder: (_, i) => _Thumbnail(
                        key: ValueKey(pages[i].id),
                        page: pages[i],
                        number: i + 1,
                        selected: i == index,
                        attention:
                            pages[i].needsReview || state.failed(pages[i]),
                        onTap: () => _show(i),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: _AddPageButton(
                      enabled: !busy && state.remaining > 0 && !state.importing,
                      onCapture: () {
                        _followNew = true;
                        widget.onCapture(context);
                      },
                      onImport: () {
                        _followNew = true;
                        _controller.importImages();
                      },
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _delete(String pageId) {
    final removed = _controller.removePage(pageId);
    if (removed == null) return;
    final text = AppLocalizations.of(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(text.pageDeleted),
          action: SnackBarAction(
            label: text.undo,
            onPressed: () {
              _currentId = removed.page.id;
              _controller.restorePage(removed.page, removed.index);
            },
          ),
        ),
      );
  }

  Future<void> _openStyle(String pageId) => showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => StyleSheet(pageId: pageId),
  );

  Future<void> _confirmDiscard(int count) async {
    final text = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text.discardTitle),
        content: Text(text.discardBody(count)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(text.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(text.discard),
          ),
        ],
      ),
    );
    if (confirmed == true) await _controller.discard();
  }

  String _defaultName(AppLocalizations text, ScanDocument document) {
    if (document.title.trim().isNotEmpty) return document.title;
    final d = document.createdAt.toLocal();
    String two(int v) => v.toString().padLeft(2, '0');
    return text.defaultTitle(
      '${d.year}-${two(d.month)}-${two(d.day)} ${two(d.hour)}.${two(d.minute)}',
    );
  }

  Future<void> _export() async {
    final text = AppLocalizations.of(context);
    final state = ref.read(documentProvider);
    final document = state.document;
    if (document == null) return;
    final request = await showModalBottomSheet<ExportRequest>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => ExportSheet(
        initialName: _defaultName(text, document),
        unreviewed: document.pages.where((p) => p.needsReview).length,
      ),
    );
    if (request == null || !mounted) return;
    if (request.review) {
      final first = document.pages.indexWhere((p) => p.needsReview);
      if (first >= 0) _show(first);
      return;
    }
    _controller.rename(request.name);
    final navigator = Navigator.of(context, rootNavigator: true);
    unawaited(
      showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) => const ExportProgressDialog(),
      ),
    );
    final path = await _controller.export(request.options, name: request.name);
    navigator.pop();
    if (path == null || !mounted) return;
    final delivered = request.share
        ? await _controller.share(path)
        : await _controller.save(path);
    if (!delivered || !mounted) return;
    if (!request.share) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(text.savedPdf)));
    }
    final finish = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(text.finishTitle),
        content: Text(text.finishBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(text.keepEditing),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(text.newDocument),
          ),
        ],
      ),
    );
    if (finish == true) await _controller.discard();
  }
}

ImageProvider _fileImage(String path, int box) => ResizeImage(
  FileImage(File(path)),
  width: box,
  height: box,
  policy: ResizeImagePolicy.fit,
);

class _PageImage extends StatelessWidget {
  const _PageImage({
    required this.page,
    required this.original,
    required this.pending,
    required this.failed,
    required this.onRetry,
    super.key,
  });
  final ScanPage page;
  final bool original;
  final bool pending;
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final preview = page.previewPath;
    final showSource = original || preview == null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
      child: Stack(
        fit: StackFit.expand,
        children: [
          AnimatedOpacity(
            opacity: showSource && !original ? .35 : 1,
            duration: const Duration(milliseconds: 200),
            child: Image(
              image: _fileImage(showSource ? page.sourcePath : preview, 1600),
              fit: BoxFit.contain,
              gaplessPlayback: true,
              semanticLabel: original ? text.original : text.processed,
              errorBuilder: (_, _, _) => Center(child: Text(text.invalidImage)),
            ),
          ),
          if (failed && !original)
            Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(text.pageFailed, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  OutlinedButton(onPressed: onRetry, child: Text(text.retry)),
                ],
              ),
            )
          else if (pending && !original)
            Align(
              alignment: preview == null
                  ? Alignment.center
                  : Alignment.topRight,
              child: Container(
                margin: const EdgeInsets.all(8),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: colors.surface.withValues(alpha: .85),
                  shape: BoxShape.circle,
                ),
                child: Semantics(
                  label: text.rendering,
                  child: SizedBox.square(
                    dimension: preview == null ? 28 : 18,
                    child: const CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
    child: Row(
      children: [for (final child in children) Expanded(child: child)],
    ),
  );
}

class _Tool extends StatelessWidget {
  const _Tool({
    required this.icon,
    required this.label,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
  });
  final IconData icon;
  final String label;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = onPressed == null
        ? colors.onSurface.withValues(alpha: .38)
        : selected
        ? colors.onPrimary
        : colors.onSurface;
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        selected: selected,
        label: tooltip,
        excludeSemantics: true,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onPressed,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            margin: const EdgeInsets.symmetric(horizontal: 2),
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: selected ? colors.primary : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: foreground),
                const SizedBox(height: 4),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall
                      ?.copyWith(color: foreground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({
    required this.page,
    required this.number,
    required this.selected,
    required this.attention,
    required this.onTap,
    super.key,
  });
  final ScanPage page;
  final int number;
  final bool selected;
  final bool attention;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final text = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Semantics(
        button: true,
        selected: selected,
        label: text.pageNumber(number),
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            width: 60,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected
                    ? colors.primary
                    : colors.outline.withValues(alpha: .35),
                width: selected ? 2.5 : 1,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: colors.surfaceContainerHighest,
                  child: Image(
                    image: _fileImage(page.previewPath ?? page.sourcePath, 160),
                    fit: BoxFit.cover,
                    gaplessPlayback: true,
                    excludeFromSemantics: true,
                    errorBuilder: (_, _, _) => const SizedBox(),
                  ),
                ),
                Positioned(
                  left: 4,
                  bottom: 4,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: colors.surface.withValues(alpha: .9),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '$number',
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                  ),
                ),
                if (attention)
                  Positioned(
                    right: 4,
                    top: 4,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: colors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: colors.surface, width: 1.5),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AddPageButton extends StatelessWidget {
  const _AddPageButton({
    required this.enabled,
    required this.onCapture,
    required this.onImport,
  });
  final bool enabled;
  final VoidCallback onCapture;
  final VoidCallback onImport;

  @override
  Widget build(BuildContext context) {
    final text = AppLocalizations.of(context);
    return MenuAnchor(
      alignmentOffset: const Offset(-120, 0),
      menuChildren: [
        MenuItemButton(
          leadingIcon: const Icon(Icons.document_scanner_outlined),
          onPressed: onCapture,
          child: Text(text.scanPages),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.photo_library_outlined),
          onPressed: onImport,
          child: Text(text.importImage),
        ),
      ],
      builder: (context, menu, _) => SizedBox(
        width: 60,
        height: 80,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: const Size(60, 80),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          onPressed: enabled
              ? () => menu.isOpen ? menu.close() : menu.open()
              : null,
          child: Semantics(
            label: text.addPage,
            excludeSemantics: true,
            child: const Icon(Icons.add),
          ),
        ),
      ),
    );
  }
}
