import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:sfmc_marketingcloudsdk/sfmc_marketingcloudsdk.dart';

class InboxTab extends StatefulWidget {
  final bool mcReady;

  const InboxTab({super.key, required this.mcReady});

  @override
  State<InboxTab> createState() => InboxTabState();
}

enum InboxFilter { all, unread, read, deleted }

class InboxTabState extends State<InboxTab> {
  List<Map<String, dynamic>> _messages = [];
  bool _loading = true;
  int _unreadCount = 0;
  int _readCount = 0;
  int _deletedCount = 0;
  int _totalCount = 0;
  InboxFilter _filter = InboxFilter.all;

  @override
  void initState() {
    super.initState();
    refresh();
  }

  Future<void> refresh() async {
    if (!widget.mcReady) return;
    setState(() => _loading = true);
    await MarketingCloudSdk.refreshInbox();
    await _loadMessages();
  }

  Future<void> _loadMessages() async {
    List<dynamic>? messages;
    switch (_filter) {
      case InboxFilter.all:
        messages = await MarketingCloudSdk.getAllMessages();
        break;
      case InboxFilter.unread:
        messages = await MarketingCloudSdk.getUnreadMessages();
        break;
      case InboxFilter.read:
        messages = await MarketingCloudSdk.getReadMessages();
        break;
      case InboxFilter.deleted:
        messages = await MarketingCloudSdk.getDeletedMessages();
        break;
    }
    final unread = await MarketingCloudSdk.getUnreadMessageCount();
    final read = await MarketingCloudSdk.getReadMessageCount();
    final deleted = await MarketingCloudSdk.getDeletedMessageCount();
    final total = await MarketingCloudSdk.getMessageCount();
    setState(() {
      _messages = messages != null
          ? messages.map((m) => Map<String, dynamic>.from(m as Map)).toList()
          : [];
      _unreadCount = unread ?? 0;
      _readCount = read ?? 0;
      _deletedCount = deleted ?? 0;
      _totalCount = total ?? 0;
      _loading = false;
    });
  }

  Future<void> _onMessageTap(Map<String, dynamic> msg) async {
    final id = msg['id'] as String;
    final isRead = msg['read'] == true;

    if (!isRead) {
      await MarketingCloudSdk.markMessageRead(id);
    }
    await MarketingCloudSdk.trackInboxMessageOpened(id);

    final url = msg['url'] as String?;
    if (url != null && url.isNotEmpty) {
      final uri = Uri.tryParse(url);
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        _showMessageDetail(msg);
      }
    } else {
      _showMessageDetail(msg);
    }

    await _loadMessages();
  }

  Future<void> _markRead(String id) async {
    await MarketingCloudSdk.markMessageRead(id);
    await MarketingCloudSdk.trackInboxMessageOpened(id);
    await _loadMessages();
  }

  Future<void> _deleteMessage(String id) async {
    await MarketingCloudSdk.markMessageDeleted(id);
    await _loadMessages();
  }

  Future<void> markAllRead() async {
    await MarketingCloudSdk.markAllMessagesRead();
    await _loadMessages();
  }

  Future<void> deleteAll() async {
    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete All'),
        content: const Text('Mark all inbox messages as deleted?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await MarketingCloudSdk.markAllMessagesDeleted();
      await _loadMessages();
    }
  }

  void _showMessageDetail(Map<String, dynamic> msg) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        builder: (ctx, scrollController) => Padding(
          padding: const EdgeInsets.all(16),
          child: ListView(
            controller: scrollController,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('Message Detail', style: Theme.of(context).textTheme.titleLarge),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SelectableText(
                const JsonEncoder.withIndent('  ').convert(msg),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMessageActions(Map<String, dynamic> msg) {
    final id = msg['id'] as String;
    final isRead = msg['read'] == true;

    showModalBottomSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.info_outline),
              title: const Text('View Details'),
              onTap: () {
                Navigator.pop(ctx);
                _showMessageDetail(msg);
              },
            ),
            if (!isRead)
              ListTile(
                leading: const Icon(Icons.mark_email_read),
                title: const Text('Mark Read'),
                onTap: () {
                  Navigator.pop(ctx);
                  _markRead(id);
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Delete', style: TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(ctx);
                _deleteMessage(id);
              },
            ),
            ListTile(
              leading: const Icon(Icons.cancel),
              title: const Text('Cancel'),
              onTap: () => Navigator.pop(ctx),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.mcReady) {
      return const Center(child: Text('MarketingCloud SDK not initialized'));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SegmentedButton<InboxFilter>(
            segments: [
              ButtonSegment(value: InboxFilter.all, label: Text('All ($_totalCount)')),
              ButtonSegment(value: InboxFilter.unread, label: Text('Unread ($_unreadCount)')),
              ButtonSegment(value: InboxFilter.read, label: Text('Read ($_readCount)')),
              ButtonSegment(value: InboxFilter.deleted, label: Text('Del ($_deletedCount)')),
            ],
            selected: {_filter},
            onSelectionChanged: (selected) {
              setState(() => _filter = selected.first);
              _loadMessages();
            },
          ),
        ),
        const Divider(height: 1),
        if (_loading)
          const Expanded(child: Center(child: CircularProgressIndicator()))
        else
          Expanded(
            child: _messages.isEmpty
                ? const Center(child: Text('No inbox messages'))
                : ListView.separated(
                    itemCount: _messages.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final msg = _messages[index];
                      final isRead = msg['read'] == true;
                      return Dismissible(
                        key: Key(msg['id'] as String),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Colors.red,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        onDismissed: (_) => _deleteMessage(msg['id'] as String),
                        child: ListTile(
                          leading: Icon(
                            isRead ? Icons.mail_outline : Icons.mail,
                            color: isRead ? Colors.grey : Theme.of(context).colorScheme.primary,
                          ),
                          title: Text(
                            msg['subject'] as String? ?? msg['title'] as String? ?? 'No subject',
                            style: TextStyle(fontWeight: isRead ? FontWeight.normal : FontWeight.bold),
                          ),
                          subtitle: Text(
                            msg['alert'] as String? ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Text(
                            msg['sendDateUtc'] as String? ?? '',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          onTap: () => _onMessageTap(msg),
                          onLongPress: () => _showMessageActions(msg),
                        ),
                      );
                    },
                  ),
          ),
      ],
    );
  }
}
