import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:sfmc_inbox/sfmc_inbox.dart';

class InboxTab extends StatefulWidget {
  final bool inboxReady;

  const InboxTab({super.key, required this.inboxReady});

  @override
  State<InboxTab> createState() => InboxTabState();
}

enum InboxFilter { all, unread, read, deleted }

class InboxTabState extends State<InboxTab> {
  List<InboxMessage> _messages = [];
  bool _loading = true;
  int _unreadCount = 0;
  int _readCount = 0;
  int _deletedCount = 0;
  int _totalCount = 0;
  InboxFilter _filter = InboxFilter.all;
  InboxApi? _api;
  StreamSubscription<InboxResponseEvent>? _eventSubscription;

  @override
  void initState() {
    super.initState();
    _initApi();
  }

  @override
  void dispose() {
    _eventSubscription?.cancel();
    // Fire-and-forget: unregister is async but widget is already being disposed.
    // The native side will clean up the listener reference regardless.
    _api?.unregisterInboxResponseListener();
    super.dispose();
  }

  Future<void> _initApi() async {
    if (!widget.inboxReady) return;
    _api = await InboxModule.requestSdk();
    if (!mounted) return;
    await _api!.registerInboxResponseListener();
    if (!mounted) {
      _api?.unregisterInboxResponseListener();
      return;
    }
    _eventSubscription = InboxModule.events.listen(_onInboxEvent);
    await refresh();
  }

  void _onInboxEvent(InboxResponseEvent event) {
    debugPrint(
        'Inbox changed (source: ${event.source}, ${event.messages.length} messages)');
    _loadMessages();
  }

  Future<void> refresh() async {
    if (_api == null) return;
    if (!mounted) return;
    setState(() => _loading = true);
    await _api!.refreshInbox();
    await _loadMessages();
  }

  Future<void> _loadMessages() async {
    if (_api == null) return;
    List<InboxMessage> messages;
    switch (_filter) {
      case InboxFilter.all:
        messages = await _api!.getAllMessages();
        break;
      case InboxFilter.unread:
        messages = await _api!.getUnreadMessages();
        break;
      case InboxFilter.read:
        messages = await _api!.getReadMessages();
        break;
      case InboxFilter.deleted:
        messages = await _api!.getDeletedMessages();
        break;
    }
    if (!mounted) return;
    final unread = await _api!.getUnreadMessageCount();
    final read = await _api!.getReadMessageCount();
    final deleted = await _api!.getDeletedMessageCount();
    final total = await _api!.getMessageCount();
    if (!mounted) return;
    setState(() {
      _messages = messages;
      _unreadCount = unread;
      _readCount = read;
      _deletedCount = deleted;
      _totalCount = total;
      _loading = false;
    });
  }

  Future<void> _onMessageTap(InboxMessage msg) async {
    if (_api == null) return;
    final id = msg.id;

    if (!msg.read) {
      await _api!.markMessageRead(id);
    }
    await _api!.trackInboxMessageOpened(msg);

    final url = msg.action?.value;
    if (url != null && url.isNotEmpty) {
      final uri = Uri.tryParse(url);
      if (uri != null && await canLaunchUrl(uri)) {
        await _api!.trackMessageInteraction(
          msg,
          InboxMessageInteraction(type: InboxInteractionType.cta),
        );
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
    if (_api == null) return;
    await _api!.markMessageRead(id);
    await _loadMessages();
  }

  Future<void> _deleteMessage(String id) async {
    if (_api == null) return;
    await _api!.markMessageDeleted(id);
    await _loadMessages();
  }

  // Used by the swipe-to-dismiss path. A Dismissible requires its item to be gone
  // from the backing list by the time onDismissed returns — otherwise the next build
  // re-creates the same Dismissible and Flutter throws "A dismissed Dismissible widget
  // is still part of the tree." So remove it from _messages synchronously here, then
  // run the SDK delete and count refresh in the background.
  void _dismissMessage(InboxMessage msg) {
    final id = msg.id;
    setState(() => _messages.remove(msg));
    _deleteMessage(id);
  }

  Future<void> markAllRead() async {
    if (_api == null) return;
    await _api!.markAllMessagesRead();
    await _loadMessages();
  }

  Future<void> deleteAll() async {
    if (_api == null || !mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete All'),
        content: const Text('Mark all inbox messages as deleted?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await _api!.markAllMessagesDeleted();
      await _loadMessages();
    }
  }

  Future<void> _onButtonTap(InboxMessage msg, InboxButton button) async {
    if (_api == null) return;

    await _api!.trackMessageInteraction(
      msg,
      InboxMessageInteraction(
          type: InboxInteractionType.button, buttonId: button.id),
    );

    final url = button.action.value;
    if (url != null && url.isNotEmpty) {
      final uri = Uri.tryParse(url);
      if (uri != null && await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
    }
  }

  void _showMessageDetail(InboxMessage msg) {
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
                  Text(
                    'Message Detail',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(ctx),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (msg.buttons != null && msg.buttons!.isNotEmpty) ...[
                Text(
                  'Actions',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: msg.buttons!.map((button) {
                    return OutlinedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        _onButtonTap(msg, button);
                      },
                      child: Text(button.text),
                    );
                  }).toList(),
                ),
                const Divider(height: 24),
              ],
              SelectableText(
                const JsonEncoder.withIndent('  ').convert(msg.toMap()),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showMessageActions(InboxMessage msg) {
    final id = msg.id;
    final isRead = msg.read;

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
    if (!widget.inboxReady) {
      return const Center(child: Text('Inbox SDK not initialized'));
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: SegmentedButton<InboxFilter>(
            segments: [
              ButtonSegment(
                value: InboxFilter.all,
                label: Text('All ($_totalCount)'),
              ),
              ButtonSegment(
                value: InboxFilter.unread,
                label: Text('Unread ($_unreadCount)'),
              ),
              ButtonSegment(
                value: InboxFilter.read,
                label: Text('Read ($_readCount)'),
              ),
              ButtonSegment(
                value: InboxFilter.deleted,
                label: Text('Del ($_deletedCount)'),
              ),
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
                      final isRead = msg.read;
                      return Dismissible(
                        key: Key(msg.id),
                        direction: DismissDirection.endToStart,
                        background: Container(
                          color: Colors.red,
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.only(right: 16),
                          child: const Icon(Icons.delete, color: Colors.white),
                        ),
                        onDismissed: (_) => _dismissMessage(msg),
                        child: ListTile(
                          leading: Icon(
                            isRead ? Icons.mail_outline : Icons.mail,
                            color: isRead
                                ? Colors.grey
                                : Theme.of(context).colorScheme.primary,
                          ),
                          title: Text(
                            msg.subject ?? 'No subject',
                            style: TextStyle(
                              fontWeight:
                                  isRead ? FontWeight.normal : FontWeight.bold,
                            ),
                          ),
                          subtitle: Text(
                            msg.message ?? '',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          trailing: Text(
                            msg.sendDateUtc ?? '',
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
