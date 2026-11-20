import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import '../application/notebook_controller.dart';
import '../domain/announcement.dart';
import '../domain/library.dart' show plainHtml;
import 'account_login_dialog.dart';
import 'library_reader_screen.dart' show readableHtml;
import 'theme.dart';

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
    setState(() {
      _replyingTo = comment;
    });
    _commentFocus.requestFocus();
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
              const SizedBox(height: 12),
              Text(
                'تاریخ: $dateStr',
                style: const TextStyle(fontSize: NotebookTypeScale.small),
              ),
              const Divider(height: 32),
              SelectionArea(
                child: HtmlWidget(
                  html,
                  baseUrl: endpoint,
                  textStyle: TextStyle(
                    fontSize: widget.controller.textSize,
                    height: 1.8,
                  ),
                ),
              ),
              const SizedBox(height: 36),
              const Divider(height: 32),
              _buildCommentsSection(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCommentsSection() {
    // Separate root comments and replies
    final rootComments = <Map<String, dynamic>>[];
    final repliesMap = <String, List<Map<String, dynamic>>>{};

    for (final c in _comments) {
      final parentId = c['parent_id']?.toString();
      if (parentId != null && parentId.isNotEmpty) {
        repliesMap.putIfAbsent(parentId, () => []).add(c);
      } else {
        rootComments.add(c);
      }
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'نظرات و پرسش‌ها (${faDigits(_comments.length)})',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            IconButton(
              tooltip: 'تازه‌سازی نظرات',
              onPressed: _loadingComments ? null : _loadComments,
              icon: _loadingComments
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _buildCommentComposer(),
        if (_commentError != null) ...[
          const SizedBox(height: 12),
          Text(
            _commentError!,
            style: TextStyle(
              color: Theme.of(context).colorScheme.error,
              fontSize: 13,
            ),
          ),
        ],
        const SizedBox(height: 20),
        if (_loadingComments && _comments.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: CircularProgressIndicator(),
            ),
          )
        else if (_comments.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: NotebookColors.soft.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: NotebookColors.border),
            ),
            child: const Center(
              child: Text(
                'هنوز نظری ثبت نشده است. اولین نظر را شما بنویسید.',
                style: TextStyle(color: NotebookColors.muted),
              ),
            ),
          )
        else
          for (final root in rootComments) ...[
            _buildCommentTile(root),
            for (final reply in repliesMap[root['id']?.toString()] ?? const <Map<String, dynamic>>[])
              Padding(
                padding: const EdgeInsets.only(right: 24, top: 8),
                child: _buildCommentTile(reply, isReply: true),
              ),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _buildCommentComposer() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: NotebookColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_replyingTo != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              margin: const EdgeInsets.only(bottom: 10),
              decoration: BoxDecoration(
                color: NotebookColors.soft,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  const Icon(Icons.reply, size: 16, color: NotebookColors.teal),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'پاسخ به: ${_replyingTo!['user_name'] ?? 'کاربر'}',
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
                    tooltip: 'انصراف از پاسخ',
                  ),
                ],
              ),
            ),
          ],
          TextField(
            controller: _commentController,
            focusNode: _commentFocus,
            minLines: 2,
            maxLines: 5,
            maxLength: 2000,
            textDirection: TextDirection.rtl,
            textAlign: TextAlign.right,
            decoration: InputDecoration(
              hintText: _replyingTo != null
                  ? 'پاسخ خود را بنویسید…'
                  : 'نظر، پیشنهاد یا پرسش خود را دربارهٔ این اعلام بنویسید…',
              counterText: '',
              filled: true,
              fillColor: NotebookColors.soft.withValues(alpha: 0.3),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: NotebookColors.border),
              ),
              contentPadding: const EdgeInsets.all(12),
            ),
          ),
          const SizedBox(height: 10),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                minimumSize: const Size(120, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _sendingComment ? null : _sendComment,
              icon: _sendingComment
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.send_outlined, size: 18),
              label: Text(_sendingComment ? 'در حال ارسال…' : 'ارسال نظر'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCommentTile(Map<String, dynamic> c, {bool isReply = false}) {
    final userName = c['user_name']?.toString() ?? 'کاربر';
    final isAdmin = c['user_is_admin'] == true;
    final text = c['comment']?.toString() ?? '';
    final createdAt = c['created_at']?.toString() ?? '';
    final date = createdAt.isNotEmpty
        ? widget.controller.dateService.formatDate(
            DateTime.tryParse(createdAt) ?? DateTime.now(),
          )
        : '';

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: isReply ? NotebookColors.soft.withValues(alpha: 0.4) : Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isReply ? NotebookColors.teal.withValues(alpha: 0.3) : NotebookColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: isAdmin ? NotebookColors.teal : NotebookColors.soft,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isAdmin ? Icons.shield_outlined : Icons.person_outline,
                  size: 18,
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
                          fontSize: 14,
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
                          'مدیر',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: NotebookColors.teal,
                          ),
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
          const SizedBox(height: 8),
          SelectableText(
            text,
            style: const TextStyle(fontSize: 14, height: 1.6),
          ),
          const SizedBox(height: 6),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                minimumSize: Size.zero,
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _startReply(c),
              icon: const Icon(Icons.reply, size: 16),
              label: const Text('پاسخ', style: TextStyle(fontSize: 12)),
            ),
          ),
        ],
      ),
    );
  }
}
