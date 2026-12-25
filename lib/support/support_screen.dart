import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/providers.dart';
import 'support_repository.dart';

class SupportScreen extends ConsumerStatefulWidget {
  const SupportScreen({super.key, this.bookingId});
  final String? bookingId;
  @override
  ConsumerState<SupportScreen> createState() => _SupportScreenState();
}

class _SupportScreenState extends ConsumerState<SupportScreen> {
  List<SupportTicket> _tickets = [];
  String? _error;
  bool _busy = false, _more = true;
  int _page = 0;
  @override
  void initState() {
    super.initState();
    Future.microtask(() => _load(reset: true));
  }

  Future<void> _load({bool reset = false}) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final page = reset ? 1 : _page + 1;
      final result = await ref.read(supportRepositoryProvider).list(page: page);
      if (!mounted) return;
      setState(() {
        _tickets = reset
            ? result
            : {
                ...{for (final t in _tickets) t.id: t},
                ...{for (final t in result) t.id: t},
              }.values.toList();
        _page = page;
        _more = result.length == 20;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not load support tickets. Please retry.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _open(SupportTicket ticket) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => TicketScreen(id: ticket.id)));
    if (mounted) await _load(reset: true);
  }

  Future<void> _create() async {
    final ticket = await Navigator.of(context).push<SupportTicket>(
      MaterialPageRoute(
        builder: (_) => NewTicketScreen(bookingId: widget.bookingId),
      ),
    );
    if (!mounted || ticket == null) return;
    await _open(ticket);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Support tickets'),
      actions: [
        IconButton(
          onPressed: _busy ? null : () => _load(reset: true),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: _create,
      label: const Text('New ticket'),
      icon: const Icon(Icons.add),
    ),
    body: RefreshIndicator(
      onRefresh: () => _load(reset: true),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 110),
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          const Text(
            'Talk to MyMore Support about your delivery. This is a support conversation, not a chat with your rider or customer.',
          ),
          if (_error != null) Text(_error!),
          if (!_busy && _tickets.isEmpty && _error == null)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('No support tickets yet.'),
            ),
          for (final ticket in _tickets)
            ListTile(
              title: Text(ticket.subject),
              subtitle: Text('#${ticket.id} · ${ticket.status}'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _open(ticket),
            ),
          if (_busy) const Center(child: CircularProgressIndicator()),
          if (!_busy && _more && _tickets.isNotEmpty)
            TextButton(
              onPressed: () => _load(),
              child: const Text('Load more'),
            ),
        ],
      ),
    ),
  );
}

class NewTicketScreen extends ConsumerStatefulWidget {
  const NewTicketScreen({super.key, this.bookingId});
  final String? bookingId;
  @override
  ConsumerState<NewTicketScreen> createState() => _NewTicketScreenState();
}

class _NewTicketScreenState extends ConsumerState<NewTicketScreen> {
  final _subject = TextEditingController(), _message = TextEditingController();
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    if (_subject.text.trim().isEmpty || _message.text.trim().isEmpty) {
      setState(() => _error = 'Enter a subject and message.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ticket = await ref
          .read(supportRepositoryProvider)
          .create(_subject.text, _message.text, bookingId: widget.bookingId);
      if (mounted) Navigator.of(context).pop(ticket);
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Could not confirm ticket creation. Refresh your ticket list before retrying. Your message is kept here.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('New support ticket')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (widget.bookingId != null) Text('Delivery #${widget.bookingId}'),
          TextField(
            controller: _subject,
            maxLength: 150,
            decoration: const InputDecoration(labelText: 'Subject'),
          ),
          TextField(
            controller: _message,
            maxLines: 6,
            decoration: const InputDecoration(labelText: 'Message to support'),
          ),
          if (_error != null) Text(_error!),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? 'Submitting…' : 'Submit ticket'),
          ),
        ],
      ),
    ),
  );
}

class TicketScreen extends ConsumerStatefulWidget {
  const TicketScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<TicketScreen> createState() => _TicketScreenState();
}

class _TicketScreenState extends ConsumerState<TicketScreen> {
  final _message = TextEditingController();
  SupportTicket? _ticket;
  String? _error;
  bool _fetching = false, _sending = false;
  Timer? _timer;
  @override
  void initState() {
    super.initState();
    Future.microtask(_load);
    _timer = Timer.periodic(const Duration(seconds: 10), (_) {
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.paused &&
          !_sending) {
        _load();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _message.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_fetching) return;
    _fetching = true;
    try {
      final ticket = await ref.read(supportRepositoryProvider).get(widget.id);
      if (mounted) {
        setState(() {
          _ticket = ticket;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => _error = 'Could not refresh this ticket. Tap refresh to retry.',
        );
      }
    } finally {
      _fetching = false;
    }
  }

  Future<void> _send() async {
    if (_sending || _message.text.trim().isEmpty) return;
    setState(() => _sending = true);
    try {
      await ref.read(supportRepositoryProvider).reply(widget.id, _message.text);
      if (!mounted) return;
      _message.clear();
      await _load();
    } catch (_) {
      if (mounted) {
        setState(
          () => _error =
              'Reply not confirmed. Refresh before retrying; your message has been kept.',
        );
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text('Support #${widget.id}'),
      actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                if (_ticket != null) ...[
                  Text(
                    _ticket!.subject,
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                  Text(_ticket!.status),
                  if (_ticket!.message.isNotEmpty &&
                      !_ticket!.messages.any((m) => m.text == _ticket!.message))
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(_ticket!.message),
                      ),
                    ),
                  for (final message in _ticket!.messages)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [Text(message.sender), Text(message.text)],
                        ),
                      ),
                    ),
                ],
                if (_ticket == null && _error == null)
                  const Center(child: CircularProgressIndicator()),
                if (_error != null) Text(_error!),
              ],
            ),
          ),
          if (_ticket != null &&
              !const {
                'closed',
                'resolved',
              }.contains(_ticket!.status.toLowerCase()))
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _message,
                      enabled: !_sending,
                      minLines: 1,
                      maxLines: 4,
                      decoration: const InputDecoration(
                        labelText: 'Reply to support',
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: _sending ? null : _send,
                    tooltip: 'Send reply',
                    icon: const Icon(Icons.send),
                  ),
                ],
              ),
            ),
        ],
      ),
    ),
  );
}
