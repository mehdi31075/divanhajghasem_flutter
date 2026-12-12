import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import '../application/app_config.dart';
import '../application/notebook_controller.dart';
import '../domain/announcement.dart';
import '../domain/library.dart' show plainHtml;
import 'account_login_dialog.dart';
import 'library_reader_screen.dart' show readableHtml;
import 'media_viewer.dart';
import 'theme.dart';
import 'widgets.dart';

class AnnouncementReaderScreen extends StatefulWidget {
  const AnnouncementReaderScreen({
    super.key,
    required this.controller,
    required this.announcement,
  });

  final NotebookController controller;
  final Announcement announcement;

  @override
  State<AnnouncementReaderScreen> createState() =>
      _AnnouncementReaderScreenState();
}

class _AnnouncementReaderScreenState extends State<AnnouncementReaderScreen> {
  final _commentController = TextEditingController();
  final _commentFocus = FocusNode();
  final _scrollController = ScrollController();
  List<Map<String, dynamic>> _comments = [];
  bool _loadingComments = false;
  bool _sendingComment = false;
  String? _commentError;
  Map<String, dynamic>? _replyingTo;

  @override
  void initState() {
    super.initState();
    _recordView();
    _loadComments();
  }

  @override
  void dispose() {
    _commentController.dispose();
    _commentFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _recordView() async {
    final token = widget.controller.accountToken;
    if (token == null) return;
    try {
      await widget.controller.library.api.recordAnnouncementView(
        token,
        widget.announcement.id,
      );
    } catch (_) {}
  }

  Future<void> _loadComments() async {
    final token = widget.controller.accountToken;
    if (token == null) return;
    setState(() {
      _loadingComments = true;
      _commentError = null;
    });
    try {
      final list = await widget.controller.library.api.announcementComments(
        token,
        widget.announcement.id,
      );
      if (mounted) {
        setState(() {
          _comments = list;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _commentError = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _loadingComments = false);
    }
  }

  Future<void> _sendComment() async {
    final text = _commentController.text.trim();
    if (text.isEmpty) return;

    if (!widget.controller.isSignedIn) {
      final loggedIn = await showDialog<bool>(
        context: context,
        builder: (_) => AccountLoginDialog(controller: widget.controller),
      );
      if (loggedIn != true || !mounted) return;
    }

    final token = widget.controller.accountToken;
    if (token == null) return;

    setState(() {
      _sendingComment = true;
      _commentError = null;
    });

    try {
      await widget.controller.library.api.submitAnnouncementComment(
        token,
        widget.announcement.id,
        text,
        parentId: _replyingTo?['id']?.toString(),
      );
      if (mounted) {
        _commentController.clear();
        setState(() => _replyingTo = null);
        await _loadComments();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _commentError = e.toString().replaceFirst('Exception: ', ''));
      }
    } finally {
      if (mounted) setState(() => _sendingComment = false);
    }
  }

  void _startReply(Map<String, dynamic> comment) {
    final replyCopy = Map<String, dynamic>.from(comment);
    if (replyCopy['user_is_admin'] == true) {
      replyCopy['user_name'] = AppConfig.supportLabel;
    }
    setState(() {
      _replyingTo = replyCopy;
    });
    _commentFocus.requestFocus();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final endpoint = widget.controller.library.api.endpoint;
    final html = readableHtml(widget.announcement.htmlBody, endpoint);
    final dateStr =
        widget.controller.dateService.formatDate(widget.announcement.createdAt);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: const Text('اعلام'),
        ),
        body: SingleChildScrollView(
          controller: _scrollController,
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                plainHtml(widget.announcement.title),
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              if (widget.announcement.subtitle.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    plainHtml(widget.announcement.subtitle),
                    style: TextStyle(
                      fontSize: NotebookTypeScale.body,
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              Text(
                'تاریخ: $dateStr',
                style: const TextStyle(
                  fontSize: NotebookTypeScale.small,
                  color: NotebookColors.muted,
                ),
              ),
              const Divider(height: 28),
              SelectionArea(
                child: HtmlWidget(
                  html,
                  baseUrl: endpoint,
                  customStylesBuilder: resolveCustomFontStyles,
                  customWidgetBuilder: (element) =>
                      buildHtmlMediaWidget(context, element),
                  buildAsync: false,
                  textStyle: TextStyle(
                    fontSize: widget.controller.textSize,
                    height: 1.8,
                  ),
                  onErrorBuilder: (_, _, _) =>
                      const Text('تصویر در دسترس نیست.'),
                ),
              ),
              const SizedBox(height: 24),
              const Divider(height: 28),
              _buildCommentsSection(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCommentsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              _comments.isEmpty
                  ? 'نظرات'
                  : 'نظرات (${faDigits(_comments.length)})',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            if (_loadingComments)
              const SizedBox(
                width: 16,
                height: 16,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
          ],
        ),
        if (_commentError != null) ...[
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.errorContainer.withValues(alpha: 0.4),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _commentError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 12,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _loadComments,
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  child: const Text('تلاش دوباره', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        if (_loadingComments && _comments.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_comments.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(
              child: Text(
                'هنوز نظری ثبت نشده است.',
                style: TextStyle(color: NotebookColors.muted),
              ),
            ),
          )
        else ...[
          for (final node in _buildCommentTree(_comments))
            Padding(
              padding: EdgeInsets.only(
                right: node.depth > 0 ? (node.depth == 1 ? 18.0 : 28.0) : 0.0,
                top: node.depth > 0 ? 6.0 : 10.0,
              ),
              child: _buildCommentTile(
                node.comment,
                isReply: node.depth > 0,
                parentComment: node.parent,
              ),
            ),
        ],
        const SizedBox(height: 14),
        _buildCommentComposer(),
      ],
    );
  }

  List<_CommentNode> _buildCommentTree(List<Map<String, dynamic>> raw) {
    final commentsById = <String, Map<String, dynamic>>{};
    for (final c in raw) {
      final id = c['id']?.toString();
      if (id != null) {
        commentsById[id] = c;
      }
    }

    final childrenMap = <String, List<Map<String, dynamic>>>{};
    final rootComments = <Map<String, dynamic>>[];

    for (final c in raw) {
      final parentId = c['parent_id']?.toString();
      if (parentId != null && parentId.isNotEmpty && commentsById.containsKey(parentId)) {
        childrenMap.putIfAbsent(parentId, () => []).add(c);
      } else {
        rootComments.add(c);
      }
    }

    final result = <_CommentNode>[];

    void traverse(Map<String, dynamic> c, int depth, Map<String, dynamic>? parent) {
      result.add(_CommentNode(
        comment: c,
        depth: depth,
        parent: parent,
      ));
      final id = c['id']?.toString();
      if (id != null) {
        final children = childrenMap[id] ?? const [];
        for (final child in children) {
          traverse(child, depth + 1, c);
        }
      }
    }

    for (final root in rootComments) {
      traverse(root, 0, null);
    }

    return result;
  }

  Widget _buildCommentComposer() {
    final isAccountAdmin = widget.controller.accountUser?['is_admin'] == true;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: NotebookColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isAccountAdmin && _replyingTo == null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: NotebookColors.teal.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Row(
                children: [
                  Icon(Icons.support_agent_rounded, size: 16, color: NotebookColors.teal),
                  SizedBox(width: 6),
                  Text(
                    'ارسال در نقش پشتیبان دیوان انصارالحسین(ع)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: NotebookColors.teal,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_replyingTo != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: NotebookColors.soft,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  const Icon(Icons.reply, size: 16, color: NotebookColors.teal),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'پاسخ به ${_replyingTo!['user_is_admin'] == true ? AppConfig.supportLabel : (_replyingTo!['user_name'] ?? 'کاربر')}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: NotebookColors.teal,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 16),
                    onPressed: () => setState(() => _replyingTo = null),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    tooltip: 'انصراف',
                  ),
                ],
              ),
            ),
          ],
          TextField(
            controller: _commentController,
            focusNode: _commentFocus,
            minLines: 1,
            maxLines: 4,
            maxLength: 2000,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              hintText: _replyingTo != null
                  ? 'پاسخ خود را بنویسید…'
                  : (isAccountAdmin ? 'پاسخ پشتیبان دیوان را بنویسید…' : 'نظر خود را بنویسید…'),
              counterText: '',
              filled: true,
              fillColor: NotebookColors.soft.withValues(alpha: 0.35),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(100, 44),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              onPressed: _sendingComment ? null : _sendComment,
              icon: _sendingComment
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 16),
              label: Text(
                _sendingComment
                    ? 'در حال ارسال…'
                    : (_replyingTo != null
                        ? (isAccountAdmin ? 'ارسال پاسخ پشتیبان' : 'ارسال پاسخ')
                        : (isAccountAdmin ? 'ارسال نظر (پشتیبان دیوان)' : 'ارسال نظر')),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentTile(
    Map<String, dynamic> c, {
    bool isReply = false,
    Map<String, dynamic>? parentComment,
  }) {
    final isAdmin = c['user_is_admin'] == true;
    final userName = isAdmin ? AppConfig.supportLabel : (c['user_name']?.toString() ?? 'کاربر');
    final text = c['comment']?.toString() ?? '';
    final createdAt = c['created_at']?.toString() ?? '';
    final date = createdAt.isNotEmpty
        ? widget.controller.dateService.formatDate(
            DateTime.tryParse(createdAt) ?? DateTime.now(),
          )
        : '';

    String? parentName;
    if (parentComment != null) {
      final parentIsAdmin = parentComment['user_is_admin'] == true;
      parentName = parentIsAdmin
          ? AppConfig.supportLabel
          : (parentComment['user_name']?.toString() ?? 'کاربر');
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isReply ? NotebookColors.soft.withValues(alpha: 0.35) : Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isReply ? NotebookColors.teal.withValues(alpha: 0.2) : NotebookColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 26,
                height: 26,
                decoration: BoxDecoration(
                  color: isAdmin ? NotebookColors.teal : NotebookColors.soft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isAdmin ? Icons.support_agent_rounded : Icons.person_outline,
                  size: 16,
                  color: isAdmin ? Colors.white : NotebookColors.teal,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        userName,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (isAdmin) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: NotebookColors.teal.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'پشتیبان دیوان',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: NotebookColors.teal,
                          ),
                        ),
                      ),
                    ],
                    if (parentName != null) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: NotebookColors.soft,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.reply,
                              size: 11,
                              color: NotebookColors.muted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              parentName,
                              style: const TextStyle(
                                fontSize: 10,
                                color: NotebookColors.muted,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (date.isNotEmpty)
                Text(
                  date,
                  style: const TextStyle(
                    fontSize: 11,
                    color: NotebookColors.muted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          SelectableText(
            text,
            style: const TextStyle(fontSize: 14, height: 1.5),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _startReply(c),
              icon: const Icon(Icons.reply, size: 14),
              label: const Text('پاسخ', style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }
}

class _CommentNode {
  const _CommentNode({
    required this.comment,
    required this.depth,
    this.parent,
  });

  final Map<String, dynamic> comment;
  final int depth;
  final Map<String, dynamic>? parent;
}
