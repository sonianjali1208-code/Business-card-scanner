import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_colors.dart';
import '../contacts/contacts_database.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan History')),
      body: const DecoratedBox(
        decoration: BoxDecoration(gradient: AppColors.backgroundGradient),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: ScanList(),
          ),
        ),
      ),
    );
  }
}

class ScanList extends StatelessWidget {
  const ScanList({super.key, this.recent = false});
  final bool recent;

  @override
  Widget build(BuildContext context) {
    final auth = FirebaseAuth.instance;
    return StreamBuilder<User?>(
      stream: auth.authStateChanges(),
      initialData: auth.currentUser,
      builder: (context, snapshot) {
        final uid = snapshot.data?.uid;
        if (uid == null) {
          return const Center(child: Text('Sign in to see your scans.'));
        }
        return _SavedScans(key: ValueKey(uid), userId: uid, recent: recent);
      },
    );
  }
}

class _SavedScans extends StatefulWidget {
  const _SavedScans({super.key, required this.userId, required this.recent});
  final String userId;
  final bool recent;

  @override
  State<_SavedScans> createState() => _SavedScansState();
}

class _SavedScansState extends State<_SavedScans> {
  final _db = ContactsDatabase.instance;
  final _search = TextEditingController();
  late Future<List<ScanEntry>> _scans;

  @override
  void initState() {
    super.initState();
    _scans = _load();
  }

  Future<List<ScanEntry>> _load() =>
      _db.getHistory(widget.userId, limit: widget.recent ? 3 : null);

  void _reload() => setState(() => _scans = _load());

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _remove(ScanEntry scan) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Remove from history?'),
        content: Text(
          'Remove the scan for ${scan.title}? Your phone contacts and My Contacts entries will stay saved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Remove',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (ok != true ||
        !mounted ||
        FirebaseAuth.instance.currentUser?.uid != scan.userId) {
      return;
    }
    try {
      await _db.deleteHistory(scan.id, scan.userId);
      if (mounted) _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not remove this scan. Try again.'),
          ),
        );
      }
    }
  }

  Widget _notice(
    IconData icon,
    String title,
    String subtitle, {
    bool retry = false,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: _panel,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: AppColors.textSecondary, size: 36),
          const SizedBox(height: 12),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          if (retry) TextButton(onPressed: _reload, child: const Text('Retry')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim();
    return FutureBuilder<List<ScanEntry>>(
      future: _scans,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(20),
              child: CircularProgressIndicator(),
            ),
          );
        }
        if (snapshot.hasError) {
          return _notice(
            Icons.error_outline,
            'Could not load scans',
            'Try loading your saved scans again.',
            retry: true,
          );
        }
        final all = snapshot.data ?? const <ScanEntry>[];
        if (all.isEmpty) {
          return _notice(
            Icons.history_rounded,
            'No saved scans yet',
            'Scan a card and save a contact to see it here.',
          );
        }
        if (widget.recent) {
          return Column(
            children: [for (final scan in all) _ScanTile(scan: scan)],
          );
        }
        final visible = query.isEmpty
            ? all
            : all.where((s) => s.matches(query)).toList();
        return Column(
          children: [
            TextField(
              controller: _search,
              onChanged: (_) => setState(() {}),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Search by name, company or number',
                suffixIcon: _search.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear search',
                        icon: const Icon(Icons.clear),
                        onPressed: () => setState(_search.clear),
                      ),
              ),
            ),
            const SizedBox(height: 18),
            Expanded(
              child: visible.isEmpty
                  ? SingleChildScrollView(
                      child: _notice(
                        Icons.search_off,
                        'No matching scans',
                        'Try another name, company or number.',
                      ),
                    )
                  : ListView.builder(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: visible.length,
                      itemBuilder: (context, i) {
                        final scan = visible[i];
                        return _ScanTile(
                          scan: scan,
                          onRemove: () => _remove(scan),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

final _panel = BoxDecoration(
  gradient: AppColors.glassGradient,
  border: Border.all(color: AppColors.glassBorder),
  borderRadius: BorderRadius.circular(18),
);

class _ScanTile extends StatelessWidget {
  const _ScanTile({required this.scan, this.onRemove});
  final ScanEntry scan;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final date = scan.date;
    final local = MaterialLocalizations.of(context);
    final stamp = date == null
        ? 'Date unavailable'
        : '${local.formatMediumDate(date)}  ·  ${TimeOfDay.fromDateTime(date).format(context)}';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: _panel,
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          key: ValueKey(scan.id),
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          leading: CircleAvatar(
            radius: 19,
            backgroundColor: AppColors.glow,
            child: Icon(
              scan.people.length > 1
                  ? Icons.people_outline
                  : Icons.person_outline,
              color: AppColors.accent,
              size: 22,
            ),
          ),
          title: Text(
            scan.title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              color: AppColors.textPrimary,
            ),
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (scan.organization.isNotEmpty)
                Text(
                  scan.organization,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              const SizedBox(height: 4),
              Text(
                stamp,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
          children: [
            if (scan.people.isEmpty)
              const Text('This contact is no longer in My Contacts.'),
            for (final person in scan.people)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: const BoxDecoration(
                  border: Border(top: BorderSide(color: AppColors.glassBorder)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      person.name,
                      style: const TextStyle(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    for (final field in [
                      person.designation,
                      person.phone,
                      if (person.alternatePhone.isNotEmpty)
                        'Second mobile · ${person.alternatePhone}',
                      if (person.landline.isNotEmpty)
                        'Landline · ${person.landline}',
                      person.email,
                      if (person.hasSecondaryPerson) ...[
                        person.secondaryName,
                        person.secondaryDesignation,
                        person.secondaryPhone,
                      ],
                      if (person.company != scan.organization) person.company,
                      person.website,
                      person.address,
                    ])
                      if (field.isNotEmpty) SelectableText(field),
                  ],
                ),
              ),
            if (onRemove != null)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Remove from history'),
                  style: TextButton.styleFrom(foregroundColor: AppColors.error),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
