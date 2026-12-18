import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../io/codec.dart';
import '../io/jobs.dart';
import '../l10n.dart';
import '../services/incoming.dart';
import '../state/app_state.dart';
import '../state/phone_book.dart';
import 'home.dart';
import 'import_issues.dart';
import 'import_sheet.dart';
import 'phone_home.dart';
import 'calls_screen.dart';
import '../tags/tag_book.dart';
import 'tags_screen.dart';
import 'theme.dart';
import 'workspace.dart';

int effectiveTab(
  AppState app,
  PhoneBook book, {
  bool tags = false,
  bool? calls,
  bool? phone,
}) {
  final phoneOn = phone ?? app.phoneOn;
  int fallback() => phoneOn ? tabContacts : tabFiles;
  if (app.tab >= 0) {
    final t = app.tab;
    if (t == tabContacts && !phoneOn) return tabFiles;
    if (t == tabCalls && !(calls ?? app.callsOn)) return fallback();
    if (t == tabTags && !tags) return fallback();
    return t;
  }
  if (phoneOn && book.granted) return tabContacts;
  return app.people.isEmpty ? fallback() : tabFiles;
}

class WorkspaceRoot extends StatefulWidget {
  const WorkspaceRoot({super.key});

  @override
  State<WorkspaceRoot> createState() => _WorkspaceRootState();
}

class _WorkspaceRootState extends State<WorkspaceRoot>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final book = context.read<PhoneBook>();
      if (book.load == LoadState.idle) unawaited(book.checkAccess());
      Incoming.attach(_receive);
    });
  }

  @override
  void dispose() {
    Incoming.detach(_receive);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _receive(List<IncomingFile> files) async {
    if (!mounted) return;
    final s = context.read<AppState>();
    final l = L.of(context);
    final nav = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    final results = <ImportResult>[];
    for (final f in files) {
      try {
        if (f.error == 'tooLarge') {
          results.add(ImportResult.problem(f.name, ImportIssue.tooLarge));
          continue;
        }
        final path = f.path;
        if (f.error == null && f.bytes == null && path != null) {
          results.add(await decodeInBackground(DecodeJob.file(f.name, path)));
          continue;
        }
        final bytes = f.error == null ? await f.read() : null;
        if (bytes == null) {
          results.add(ImportResult.failed(f.name));
          continue;
        }
        results.add(await decodeInBackground(DecodeJob(f.name, bytes)));
      } catch (_) {
        results.add(ImportResult.failed(f.name));
      }
    }
    final total = results.fold<int>(0, (a, r) => a + r.people.length);
    if (total == 0) {
      final why = ImportIssues.describe(l, results);
      messenger.showSnackBar(
        SnackBar(
          content: Text(why.isEmpty ? l.t('nothingFound') : why),
          duration: const Duration(seconds: 6),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
        ),
      );
      return;
    }
    final added = await nav.push<int>(
      MaterialPageRoute(builder: (_) => ReviewScreen(plan: s.plan(results))),
    );
    if (added != null && added >= 0) {
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(l.t('imported', {'n': added})),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
        ),
      );
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(context.read<PhoneBook>().onResume());
    }
  }

  @override
  Widget build(BuildContext context) {
    final app = context.watch<AppState>();
    final book = context.watch<PhoneBook>();
    var hasTags = false;
    try {
      context.watch<TagBook>();
      hasTags = true;
    } catch (_) {}
    final tab = effectiveTab(
      app,
      book,
      tags: hasTags,
      calls: app.callsOn,
      phone: app.phoneOn,
    );
    void go(int t) => app.setTab(t);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom > 0;
    return Scaffold(
      resizeToAvoidBottomInset: false,
      body: TabStack(
        tab: tab,
        builder: (t) => switch (t) {
          tabCalls => CallsScreen(key: const ValueKey('calls'), onTab: go),
          tabTags => const TagsScreen(key: ValueKey('tags')),
          tabFiles => HomeScreen(key: const ValueKey('files'), onTab: go),
          _ => app.phoneOn
              ? PhoneHome(key: const ValueKey('phone'), onTab: go)
              : HomeScreen(key: const ValueKey('files'), onTab: go),
        },
      ),
      bottomNavigationBar: keyboard
          ? null
          : AppNavBar(
              tab: tab,
              tags: hasTags,
              calls: app.callsOn,
              phone: app.phoneOn,
              onChanged: go,
            ),
    );
  }
}

class TabStack extends StatefulWidget {
  final int tab;
  final Widget Function(int tab) builder;
  const TabStack({super.key, required this.tab, required this.builder});

  @override
  State<TabStack> createState() => _TabStackState();
}

class _TabStackState extends State<TabStack>
    with SingleTickerProviderStateMixin {
  final Set<int> _seen = {};
  late final AnimationController _fade = AnimationController(
    vsync: this,
    duration: AppMotion.base,
    value: 1,
  );
  late final Animation<double> _curve = CurvedAnimation(
    parent: _fade,
    curve: AppMotion.curve,
  );
  int _order = 0;

  @override
  void didUpdateWidget(TabStack old) {
    super.didUpdateWidget(old);
    if (old.tab != widget.tab) {
      _order = widget.tab;
      _fade.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _seen.add(widget.tab);
    final order = _seen.toList()..sort();
    final reduce = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        for (final t in order)
          Offstage(
            key: ValueKey('tab-$t'),
            offstage: t != widget.tab,
            child: TickerMode(
              enabled: t == widget.tab,
              child: FadeTransition(
                opacity: t == widget.tab ? _curve : kAlwaysCompleteAnimation,
                child: SlideTransition(
                  position: t == widget.tab && !reduce
                      ? Tween<Offset>(
                          begin: Offset(
                            (t >= _order ? 1 : -1) * 0.035,
                            0.012,
                          ),
                          end: Offset.zero,
                        ).animate(_curve)
                      : const AlwaysStoppedAnimation(Offset.zero),
                  child: widget.builder(t),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
