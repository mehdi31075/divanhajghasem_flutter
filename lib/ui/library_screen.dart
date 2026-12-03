import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../application/app_config.dart';
import '../application/notebook_controller.dart';
import '../domain/library.dart';
import 'library_reader_screen.dart';
import 'theme.dart';
import 'widgets.dart';

class LibraryScreen extends StatelessWidget {
  const LibraryScreen({
    super.key,
    required this.controller,
    this.embedded = false,
  });
  final NotebookController controller;
  final bool embedded;

  @override
  Widget build(BuildContext context) => _CachedLibraryPage<LibraryCategory>(
    title: AppConfig.categoriesTitle,
    embedded: embedded,
    grid: true,
    cached: controller.cachedCategories,
    refresh: controller.refreshCategories,
    searchText: (category) => plainHtml('${category.name} ${category.author}'),
    emptyMessage: AppConfig.emptyCategoriesMessage,
    itemBuilder: (context, category) => _CategoryCard(
      category: category,
      image: controller.library.api.categoryImage(category),
      compact: false,
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              LibraryArticlesScreen(controller: controller, category: category),
        ),
      ),
    ),
    compactItemBuilder: (context, category) => _CategoryCard(
      category: category,
      image: controller.library.api.categoryImage(category),
      compact: true,
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              LibraryArticlesScreen(controller: controller, category: category),
        ),
      ),
    ),
  );
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({
    required this.category,
    required this.image,
    required this.compact,
    required this.onTap,
  });
  final LibraryCategory category;
  final Uri? image;
  final bool compact;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = plainHtml(category.name);
    final targetUrl = image;

    return Semantics(
      button: true,
      child: Tooltip(
        message: name,
        excludeFromSemantics: true,
        child: Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            key: ValueKey('category-${category.id}'),
            onTap: onTap,
            child: compact
                ? Padding(
                    padding: const EdgeInsets.all(8),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 72,
                          height: 72,
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: ColoredBox(
                              color: NotebookColors.soft,
                              child: targetUrl == null
                                  ? const _CategoryImagePlaceholder()
                                  : _ThrottledCachedCategoryImage(
                                      imageUrl: targetUrl.toString(),
                                    ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: NotebookTypeScale.body,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              Text(
                                plainHtml(category.author),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: NotebookTypeScale.small,
                                  color: NotebookColors.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward,
                          color: NotebookColors.teal,
                        ),
                      ],
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AspectRatio(
                        aspectRatio: 4 / 3,
                        child: ColoredBox(
                          color: NotebookColors.soft,
                          child: targetUrl == null
                              ? const _CategoryImagePlaceholder()
                              : IgnorePointer(
                                  child: _ThrottledCachedCategoryImage(
                                    imageUrl: targetUrl.toString(),
                                  ),
                                ),
                        ),
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: NotebookTypeScale.body,
                                  height: 1.5,
                                  fontWeight: FontWeight.w600,
                                  color: NotebookColors.ink,
                                ),
                              ),
                              const Spacer(),
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      plainHtml(category.author),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: NotebookTypeScale.small,
                                        height: 1.5,
                                        color: NotebookColors.muted,
                                      ),
                                    ),
                                  ),
                                  const Icon(
                                    Icons.arrow_forward,
                                    size: 24,
                                    color: NotebookColors.teal,
                                  ),
                                ],
                              ),
                            ],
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

class _CategoryImagePlaceholder extends StatelessWidget {
  const _CategoryImagePlaceholder();

  @override
  Widget build(BuildContext context) => const Center(
    child: Icon(
      Icons.auto_stories_outlined,
      size: 48,
      color: NotebookColors.teal,
    ),
  );
}

class _ThrottledCachedCategoryImage extends StatefulWidget {
  const _ThrottledCachedCategoryImage({required this.imageUrl});

  final String imageUrl;

  @override
  State<_ThrottledCachedCategoryImage> createState() =>
      _ThrottledCachedCategoryImageState();
}

class _ThrottledCachedCategoryImageState
    extends State<_ThrottledCachedCategoryImage> {
  bool _canLoad = false;
  int _loadGeneration = 0;

  @override
  void initState() {
    super.initState();
    _queueLoad();
  }

  @override
  void didUpdateWidget(covariant _ThrottledCachedCategoryImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.imageUrl != widget.imageUrl) {
      _canLoad = false;
      _queueLoad();
    }
  }

  void _queueLoad() {
    final generation = ++_loadGeneration;
    unawaited(
      _CategoryImageRequestThrottle.waitTurn().then((_) {
        if (mounted && generation == _loadGeneration) {
          setState(() => _canLoad = true);
        }
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_canLoad) {
      return const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return CachedNetworkImage(
      imageUrl: widget.imageUrl,
      fit: BoxFit.contain,
      placeholder: (_, _) => const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      ),
      errorWidget: (_, _, _) => const _CategoryImagePlaceholder(),
    );
  }
}

class _CategoryImageRequestThrottle {
  static Future<void> _tail = Future<void>.value();
  static DateTime? _lastRequestAt;
  static const _minimumInterval = Duration(milliseconds: 350);

  static Future<void> waitTurn() {
    final ready = Completer<void>();
    _tail = _tail.then((_) async {
      final lastRequestAt = _lastRequestAt;
      if (lastRequestAt != null) {
        final remaining =
            _minimumInterval - DateTime.now().difference(lastRequestAt);
        if (remaining > Duration.zero) await Future<void>.delayed(remaining);
      }
      _lastRequestAt = DateTime.now();
      ready.complete();
    });
    return ready.future;
  }
}

class LibraryArticlesScreen extends StatelessWidget {
  const LibraryArticlesScreen({
    super.key,
    required this.controller,
    required this.category,
  });
  final NotebookController controller;
  final LibraryCategory category;

  @override
  Widget build(BuildContext context) => _CachedLibraryPage<LibraryArticle>(
    title: plainHtml(category.name),
    changes: controller.library,
    cached: () => controller.library.cachedArticles(category.id),
    refresh: () => controller.library.refreshArticles(category.id),
    searchText: (article) => article.searchableText,
    emptyMessage: 'این دسته هنوز مطلبی ندارد.',
    itemBuilder: (context, article) => ActionCard(
      title: plainHtml(article.title),
      subtitle: [
        if (article.subtitle.isNotEmpty) plainHtml(article.subtitle),
        'بازدید: ${article.viewCount}',
      ].join(' · '),
      icon: Icons.menu_book_outlined,
      onTap: () => Navigator.push<void>(
        context,
        MaterialPageRoute<void>(
          builder: (_) =>
              LibraryReaderScreen(controller: controller, article: article),
        ),
      ),
    ),
  );
}

class _CachedLibraryPage<T> extends StatefulWidget {
  const _CachedLibraryPage({
    required this.title,
    required this.cached,
    required this.refresh,
    required this.searchText,
    required this.itemBuilder,
    required this.emptyMessage,
    this.embedded = false,
    this.grid = false,
    this.compactItemBuilder,
    this.changes,
    this.header,
  });
  final String title;
  final Future<List<T>?> Function() cached;
  final Future<List<T>> Function() refresh;
  final String Function(T) searchText;
  final Widget Function(BuildContext, T) itemBuilder;
  final String emptyMessage;
  final bool embedded;
  final bool grid;
  final Widget Function(BuildContext, T)? compactItemBuilder;
  final Listenable? changes;
  final Widget? header;
  @override
  State<_CachedLibraryPage<T>> createState() => _CachedLibraryPageState<T>();
}

class _CachedLibraryPageState<T> extends State<_CachedLibraryPage<T>> {
  List<T>? _items;
  bool _busy = true;
  bool _failed = false;
  Object? _failure;
  String _query = '';
  bool _compactCategories = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
    widget.changes?.addListener(_reloadCache);
  }

  void _reloadCache() {
    unawaited(_load());
  }

  @override
  void dispose() {
    widget.changes?.removeListener(_reloadCache);
    super.dispose();
  }

  Future<void> _load() async {
    List<T>? cached;
    try {
      cached = await widget.cached();
    } catch (_) {
      /* Try a fresh fetch if the cached snapshot cannot be read. */
    }
    if (!mounted) return;
    setState(() {
      _items = cached;
      _busy = false;
    });
    // Show the last cached snapshot immediately, then fetch current API data.
    await _refresh();
  }

  Future<void> _refresh() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _failed = false;
      _failure = null;
    });
    try {
      final items = await widget.refresh();
      if (mounted) {
        setState(() {
          _items = items;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _failed = true;
          _failure = error;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _normalize(String s) =>
      s.replaceAll('ي', 'ی').replaceAll('ك', 'ک').toLowerCase();

  String get _failureMessage {
    final reason = _failure is TimeoutException
        ? 'پاسخ API بیش از حد طول کشید. دوباره تلاش کنید.'
        : _failure is FormatException
        ? 'پاسخ API قابل خواندن نیست. دوباره تلاش کنید.'
        : kIsWeb
        ? 'ارتباط با API برقرار نشد. پیش‌نمایش را در Chrome بازشده با تنظیمات توسعه امتحان کنید؛ مرورگر داخلی ممکن است درخواست را به‌دلیل CORS مسدود کند.'
        : 'ارتباط با API برقرار نشد. دوباره تلاش کنید.';
    return _items != null
        ? '$reason مطالب آخرین بازدید همچنان در دسترس‌اند.'
        : reason;
  }

  @override
  Widget build(BuildContext context) {
    final visible =
        _items
            ?.where(
              (item) => _normalize(
                widget.searchText(item),
              ).contains(_normalize(_query)),
            )
            .toList() ??
        <T>[];
    final content = Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1040),
        child: CustomScrollView(
          key: PageStorageKey(widget.title),
          cacheExtent: widget.grid ? 0 : null,
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (widget.header != null) ...[
                      widget.header!,
                      const SizedBox(height: 16),
                    ],
                    if (widget.grid) ...[
                      const Text('برای دیدن مطالب، یک دسته را انتخاب کنید.'),
                      const SizedBox(height: 16),
                    ],
                    TextField(
                      decoration: InputDecoration(
                        hintText: widget.grid
                            ? 'جستجو در دسته‌بندی‌ها...'
                            : 'جستجو...',
                        prefixIcon: const Icon(Icons.search),
                      ),
                      onChanged: (value) => setState(() => _query = value),
                    ),
                    const SizedBox(height: 16),
                    if (widget.grid) ...[
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  setState(() => _compactCategories = false),
                              icon: const Icon(Icons.grid_view),
                              label: const Text('دو ستونه'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 64),
                                backgroundColor: !_compactCategories
                                    ? NotebookColors.soft
                                    : null,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () =>
                                  setState(() => _compactCategories = true),
                              icon: const Icon(Icons.view_list),
                              label: const Text('ردیفی'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 64),
                                backgroundColor: _compactCategories
                                    ? NotebookColors.soft
                                    : null,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                    if (_failed)
                      SoftMessage(
                        title: 'بارگذاری انجام نشد',
                        isError: true,
                        message: _failureMessage,
                      ),
                    const SizedBox(height: 16),
                    Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(64, 64),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 12,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        onPressed: _busy ? null : _refresh,
                        icon: Icon(_busy ? Icons.hourglass_top : Icons.refresh),
                        label: Text(
                          _busy
                              ? 'در حال به‌روزرسانی...'
                              : _failed
                              ? 'دوباره تلاش کن'
                              : 'به‌روزرسانی',
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    if (!_busy && !_failed && visible.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: Text(
                          _query.isEmpty
                              ? widget.emptyMessage
                              : widget.grid
                              ? 'دسته‌ای پیدا نشد.'
                              : 'مطلبی پیدا نشد.',
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (widget.grid && !_compactCategories)
              SliverLayoutBuilder(
                builder: (context, constraints) {
                  final scaler = MediaQuery.textScalerOf(context);
                  final minWidth = 136 * (scaler.scale(20) / 20);
                  final available = constraints.crossAxisExtent - 32;
                  final columns = available < 272
                      ? 1
                      : available < 600
                      ? 2
                      : ((available + 16) / (minWidth + 16)).floor().clamp(
                          2,
                          4,
                        );
                  final width = (available - 16 * (columns - 1)) / columns;
                  return SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                    sliver: SliverGrid.builder(
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: columns,
                        crossAxisSpacing: 16,
                        mainAxisSpacing: 16,
                        mainAxisExtent:
                            width * 3 / 4 +
                            scaler.scale(20) * 3 +
                            scaler.scale(16) * 1.5 +
                            40,
                      ),
                      itemCount: visible.length,
                      itemBuilder: (context, index) =>
                          widget.itemBuilder(context, visible[index]),
                    ),
                  );
                },
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                sliver: SliverList.builder(
                  itemCount: visible.length,
                  itemBuilder: (context, index) => Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: widget.grid && widget.compactItemBuilder != null
                        ? widget.compactItemBuilder!(context, visible[index])
                        : widget.itemBuilder(context, visible[index]),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    if (widget.embedded) return content;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.title, maxLines: 1, overflow: TextOverflow.ellipsis),
      ),
      body: content,
    );
  }
}
