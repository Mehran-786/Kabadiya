import 'package:flutter/material.dart';
import '../../models/misc_models.dart';
import '../../services/chat_service.dart';
import '../../services/realtime_service.dart';
import '../../services/supabase_service.dart';
import '../../theme/app_theme.dart';
import '../../utils/format.dart';
import '../../widgets/kb_widgets.dart';
import '../../widgets/state_views.dart';

// Chat between the seller and the chosen collector (opens after a bid is accepted).
class ChatScreen extends StatefulWidget {
  final String listingId;
  final bool canSend; // admin can only read
  const ChatScreen({super.key, required this.listingId, this.canSend = true});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _textController = TextEditingController();
  final _scrollController = ScrollController();
  List<ChatMessage> _messages = []; // newest first (index 0 = the bottom of the chat)
  bool _loading = true;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    RealtimeService.changes.addListener(_onChange); // a new message arrives at once
  }

  @override
  void dispose() {
    RealtimeService.changes.removeListener(_onChange);
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _onChange() => _load(silent: true);

  Future<void> _load({bool silent = false}) async {
    try {
      final list = await ChatService.messages(widget.listingId);
      if (widget.canSend) await ChatService.markRead(widget.listingId);
      if (!mounted) return;
      // a new message is one whose id we have not shown yet
      final newest = list.isEmpty ? null : list.first.id;
      final hadNewest = _messages.isEmpty ? null : _messages.first.id;
      final arrived = newest != null && newest != hadNewest;
      setState(() {
        _messages = list;
        _loading = false;
        _error = null;
      });
      if (arrived) _scrollToLatest();
    } catch (e) {
      if (!mounted) return;
      if (!silent) {
        setState(() {
          _error = errorText(e);
          _loading = false;
        });
      }
    }
  }

  // The list is reversed (it starts at the bottom), so the latest message is at offset 0.
  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients && _scrollController.offset > 0) {
        _scrollController.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
      }
    });
  }

  Future<void> _send() async {
    final text = _textController.text.trim();
    if (text.isEmpty) return;
    setState(() => _sending = true);
    try {
      await ChatService.send(widget.listingId, text);
      _textController.clear();
      await _load();
    } catch (e) {
      if (mounted) showSnack(context, errorText(e), error: true);
    }
    if (mounted) setState(() => _sending = false);
  }

  bool _sameDay(DateTime? a, DateTime? b) {
    if (a == null || b == null) return true;
    final x = a.toLocal(), y = b.toLocal();
    return x.year == y.year && x.month == y.month && x.day == y.day;
  }

  String _time(DateTime? d) {
    if (d == null) return '';
    final t = d.toLocal();
    final h = t.hour % 12 == 0 ? 12 : t.hour % 12;
    return '$h:${t.minute.toString().padLeft(2, '0')} ${t.hour < 12 ? 'AM' : 'PM'}';
  }

  Widget _dayLabel(DateTime? d) {
    final now = DateTime.now();
    String text = formatDate(d).split(',').first;
    if (d != null && _sameDay(d, now)) text = 'Today';
    if (d != null && _sameDay(d, now.subtract(const Duration(days: 1)))) text = 'Yesterday';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
          decoration: BoxDecoration(color: AppColors.surface, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.border)),
          child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.muted)),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Chat')),
      body: Column(
        children: [
          Expanded(
            child: _loading
                ? const LoadingView()
                : _error != null
                    ? ErrorView(message: _error!, onRetry: _load)
                    : _messages.isEmpty
                        ? const EmptyView(icon: Icons.chat_bubble_outline, text: 'No messages yet. Say hello!')
                        // WhatsApp style: reverse: true keeps the newest message at the bottom
                        // and opens the chat at the bottom; older messages are above it.
                        : ListView.builder(
                            controller: _scrollController,
                            reverse: true,
                            padding: const EdgeInsets.all(12),
                            itemCount: _messages.length,
                            itemBuilder: (context, i) {
                              final m = _messages[i];
                              final mine = m.senderId == myId;
                              // day label above the first message of each day
                              final older = i + 1 < _messages.length ? _messages[i + 1] : null;
                              final newDay = older == null || !_sameDay(older.createdAt, m.createdAt);
                              final bubble = Align(
                                alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
                                child: Container(
                                  margin: const EdgeInsets.symmetric(vertical: 4),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
                                  decoration: BoxDecoration(
                                    color: mine ? AppColors.lime : AppColors.surface,
                                    borderRadius: BorderRadius.only(
                                      topLeft: const Radius.circular(18),
                                      topRight: const Radius.circular(18),
                                      bottomLeft: Radius.circular(mine ? 18 : 4),
                                      bottomRight: Radius.circular(mine ? 4 : 18),
                                    ),
                                    border: mine ? null : Border.all(color: AppColors.border),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(m.body, style: TextStyle(color: mine ? AppColors.onLime : AppColors.green900, fontSize: 15)),
                                      const SizedBox(height: 2),
                                      Text(
                                        _time(m.createdAt) + (mine && m.readAt != null ? '  ✓✓' : ''),
                                        style: TextStyle(fontSize: 10.5, color: mine ? const Color(0xFF2F6B1F) : AppColors.muted),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                              if (!newDay) return bubble;
                              return Column(children: [_dayLabel(m.createdAt), bubble]);
                            },
                          ),
          ),
          if (widget.canSend)
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 10),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _textController,
                        maxLength: 1000,
                        minLines: 1,
                        maxLines: 4,
                        decoration: const InputDecoration(hintText: 'Type a message', counterText: ''),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _sending ? null : _send,
                      icon: const Icon(Icons.send),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
