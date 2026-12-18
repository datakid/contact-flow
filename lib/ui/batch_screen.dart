import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../batch/batch_ops.dart';
import '../l10n.dart';
import '../models/person.dart';
import '../state/app_state.dart';
import 'theme.dart';
import 'widgets.dart';

typedef BatchSave =
    Future<bool> Function(
      BuildContext context,
      List<Person> originals,
      List<Person> edited,
    );

Future<void> openBatchEditor(
  BuildContext context,
  List<Person> people, {
  BatchSave? onSave,
}) {
  final l = L.of(context);
  if (people.isEmpty) {
    toast(context, l.t('nothingToEdit'));
    return Future.value();
  }
  ScaffoldMessenger.of(context).hideCurrentSnackBar();
  return Navigator.of(context).push(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => BatchScreen(people: people, onSave: onSave),
    ),
  );
}

enum _Col { name, phone1, phone2, company, note }

class _ColDef {
  final _Col col;
  final double width;
  final bool phone;
  const _ColDef(this.col, this.width, {this.phone = false});
}

const _numW = 44.0;
const _rowH = 52.0;
const _headH = 42.0;
const _colName = _ColDef(_Col.name, 178);
const _colPhone1 = _ColDef(_Col.phone1, 156, phone: true);
const _colPhone2 = _ColDef(_Col.phone2, 156, phone: true);
const _colCompany = _ColDef(_Col.company, 138);
const _colNote = _ColDef(_Col.note, 178);

class BatchScreen extends StatefulWidget {
  final List<Person> people;
  final BatchSave? onSave;
  const BatchScreen({super.key, required this.people, this.onSave});

  @override
  State<BatchScreen> createState() => _BatchScreenState();
}

class _BatchScreenState extends State<BatchScreen> {
  late final Map<String, Person> _orig = {
    for (final p in widget.people) p.id: p,
  };
  late List<Person> _rows = widget.people.map(clonePerson).toList();
  final List<List<Person>> _history = [];
  final Set<String> _picked = {};
  final _hScroll = ScrollController();
  final _vScroll = ScrollController();
  final _cell = TextEditingController();
  final _focus = FocusNode();
  (String, _Col)? _active;
  bool _live = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus && _live && mounted) _commitCell();
    });
  }

  @override
  void dispose() {
    _hScroll.dispose();
    _vScroll.dispose();
    _cell.dispose();
    _focus.dispose();
    super.dispose();
  }

  bool get _showPhone2 =>
      _rows.any((p) => p.phones.length > 1) ||
      widget.people.any((p) => p.phones.length > 1);

  bool get _showNote =>
      _rows.any((p) => p.note.isNotEmpty) ||
      widget.people.any((p) => p.note.isNotEmpty);

  List<_ColDef> get _cols => [
    _colName,
    _colPhone1,
    if (_showPhone2) _colPhone2,
    _colCompany,
    if (_showNote) _colNote,
  ];

  List<Person> get _changed => [
    for (final r in _rows)
      if (!samePerson(_orig[r.id]!, r)) r,
  ];

  List<Person> get _targets => _picked.isEmpty
      ? _rows
      : [
          for (final r in _rows)
            if (_picked.contains(r.id)) r,
        ];

  void _snapshot() {
    _history.add(_rows.map(clonePerson).toList());
    if (_history.length > 60) _history.removeAt(0);
  }

  void _undo() {
    if (_history.isEmpty) return;
    HapticFeedback.selectionClick();
    _live = false;
    _focus.unfocus();
    setState(() => _rows = _history.removeLast());
  }

  String _value(Person p, _Col c) => switch (c) {
    _Col.name => p.name,
    _Col.phone1 => p.phones.isNotEmpty ? p.phones[0].number : '',
    _Col.phone2 => p.phones.length > 1 ? p.phones[1].number : '',
    _Col.company => p.org,
    _Col.note => p.note,
  };

  void _write(Person p, _Col c, String v) {
    switch (c) {
      case _Col.name:
        p.name = v;
      case _Col.company:
        p.org = v;
      case _Col.note:
        p.note = v;
      case _Col.phone1:
      case _Col.phone2:
        final k = c == _Col.phone1 ? 0 : 1;
        if (v.isEmpty) {
          if (k < p.phones.length) p.phones.removeAt(k);
        } else if (k < p.phones.length) {
          p.phones[k] = PhoneEntry(v, p.phones[k].label);
        } else {
          p.phones.add(PhoneEntry(v));
        }
    }
  }

  bool _cellChanged(Person p, _Col c) {
    final o = _orig[p.id];
    return o != null && _value(o, c) != _value(p, c);
  }

  int _indexOf(String id) => _rows.indexWhere((r) => r.id == id);

  void _startEdit(String id, _Col c) {
    if (_live) _commitCell();
    final i = _indexOf(id);
    if (i < 0) return;
    final row = _rows[i];
    setState(() {
      _active = (id, c);
      _live = true;
      _cell.text = _value(row, c);
      _cell.selection = TextSelection(
        baseOffset: 0,
        extentOffset: _cell.text.length,
      );
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _active == (id, c)) _focus.requestFocus();
    });
  }

  void _commitCell() {
    final a = _active;
    if (a == null || !_live) {
      if (_live) setState(() => _live = false);
      return;
    }
    final i = _indexOf(a.$1);
    if (i < 0) {
      setState(() => _live = false);
      return;
    }
    final row = _rows[i];
    final v = _cell.text.trim();
    if (v == _value(row, a.$2)) {
      setState(() => _live = false);
      return;
    }
    _snapshot();
    final next = clonePerson(row);
    _write(next, a.$2, v);
    setState(() {
      _live = false;
      _rows[i] = next;
    });
  }

  void _submit() {
    final a = _active;
    if (a == null) return;
    _commitCell();
    if (a.$2 == _Col.name) {
      _focus.unfocus();
      return;
    }
    final i = _indexOf(a.$1);
    if (i >= 0 && i + 1 < _rows.length) {
      _startEdit(_rows[i + 1].id, a.$2);
    } else {
      _focus.unfocus();
    }
  }

  void _toggleRow(String id) {
    HapticFeedback.selectionClick();
    setState(() {
      if (!_picked.remove(id)) _picked.add(id);
    });
  }

  void _pickRow(String id) {
    HapticFeedback.mediumImpact();
    setState(() {
      if (_picked.length == 1 && _picked.contains(id)) {
        _picked.clear();
      } else {
        _picked
          ..clear()
          ..add(id);
      }
    });
  }

  void _pickAll() {
    HapticFeedback.selectionClick();
    setState(() {
      if (_picked.length == _rows.length) {
        _picked.clear();
      } else {
        _picked
          ..clear()
          ..addAll(_rows.map((r) => r.id));
      }
    });
  }

  void _clearPicked() {
    if (_picked.isEmpty) return;
    HapticFeedback.selectionClick();
    setState(_picked.clear);
  }

  Future<void> _applyOp(BatchOp op) async {
    _commitCell();
    _focus.unfocus();
    final res = BatchOp.run(op, _targets);
    if (res.isEmpty) {
      toast(context, L.of(context).t('noChanges'));
      return;
    }
    _snapshot();
    final byId = {for (final (_, after) in res) after.id: after};
    setState(() {
      _rows = [for (final r in _rows) byId[r.id] ?? r];
    });
    HapticFeedback.mediumImpact();
    toast(context, L.of(context).n(res.length, 'opAppliedOne', 'opApplied'));
  }

  Future<void> _save() async {
    _commitCell();
    _focus.unfocus();
    final l = L.of(context);
    final s = context.read<AppState>();
    final changed = _changed;
    if (changed.isEmpty) {
      Navigator.pop(context);
      return;
    }
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    final custom = widget.onSave;
    if (custom != null) {
      final originals = [for (final c in changed) _orig[c.id]!];
      final ok = await custom(context, originals, changed);
      if (!mounted) return;
      if (ok) {
        nav.pop();
      } else {
        setState(() => _saving = false);
      }
      return;
    }
    try {
      final before = await s.replaceMany(changed);
      nav.pop();
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(
          content: Text(l.n(changed.length, 'updatedOne', 'updatedN')),
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 92),
          duration: const Duration(seconds: 5),
          action: SnackBarAction(
            label: l.t('undo'),
            onPressed: () => s.replaceMany(before),
          ),
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        toast(context, friendlyError(e));
      }
    }
  }

  Future<bool> _confirmDiscard() async {
    _commitCell();
    if (_changed.isEmpty) return true;
    final l = L.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(l.t('discardTitle')),
        content: Text(l.t('discardBody', {'n': _changed.length})),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(l.t('keepEditing')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(c, true),
            child: Text(l.t('discard')),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _leave() async {
    final nav = Navigator.of(context);
    if (await _confirmDiscard()) nav.pop();
  }

  void _openOps(BuildContext context) {
    _commitCell();
    _focus.unfocus();
    final picked = _picked.length;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (c) => _OpsSheet(
        rows: _targets,
        scoped: picked > 0,
        onApply: (op) {
          Navigator.pop(c);
          _applyOp(op);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final p = context.pal;
    final changed = _changed.length;
    final cols = _cols;
    final width = _numW + cols.fold<double>(0, (a, c) => a + c.width);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (did, _) async {
        if (did) return;
        await _leave();
      },
      child: Shortcuts(
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.tab): _NextCellIntent(),
          SingleActivator(LogicalKeyboardKey.tab, shift: true):
              _PrevCellIntent(),
          SingleActivator(LogicalKeyboardKey.escape): _LeaveCellIntent(),
        },
        child: Actions(
          actions: {
            _NextCellIntent: CallbackAction<_NextCellIntent>(
              onInvoke: (_) {
                _submitFocusOnly();
                return null;
              },
            ),
            _PrevCellIntent: CallbackAction<_PrevCellIntent>(
              onInvoke: (_) {
                _step(-1);
                return null;
              },
            ),
            _LeaveCellIntent: CallbackAction<_LeaveCellIntent>(
              onInvoke: (_) {
                _commitCell();
                _focus.unfocus();
                return null;
              },
            ),
          },
          child: Focus(
            focusNode: FocusNode(skipTraversal: true),
            child: Scaffold(
              appBar: AppBar(
                leading: IconButton(
                  icon: const Icon(Icons.close_rounded),
                  onPressed: _leave,
                ),
                title: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: Text(
                    _picked.isEmpty
                        ? l.t('batchEdit')
                        : l.n(_picked.length, 'rowsOne', 'rowsN'),
                    key: ValueKey(_picked.isEmpty),
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 17,
                    ),
                  ),
                ),
                centerTitle: true,
                actions: [
                  IconButton(
                    tooltip: l.t('undo'),
                    onPressed: _history.isEmpty ? null : _undo,
                    icon: const Icon(Icons.undo_rounded),
                  ),
                  const SizedBox(width: 4),
                ],
              ),
              body: SafeArea(
                top: false,
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 12, 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    l.n(
                                      _rows.length,
                                      'contacts_one',
                                      'contacts_many',
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: p.ink,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 14,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: AnimatedSwitcher(
                                    duration: const Duration(milliseconds: 200),
                                    child: changed == 0
                                        ? Text(
                                            l.t('tapCell'),
                                            key: const ValueKey('hint'),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: p.inkFaint,
                                              fontSize: 13,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          )
                                        : Tag(
                                            l.t('changedN', {'n': changed}),
                                            key: ValueKey(changed),
                                            color: p.accentText,
                                          ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton(
                            key: const ValueKey('batch-pick-all'),
                            onPressed: _rows.isEmpty ? null : _pickAll,
                            style: TextButton.styleFrom(
                              foregroundColor: p.accentText,
                            ),
                            child: Text(
                              _picked.length == _rows.length && _rows.isNotEmpty
                                  ? l.t('clearSel')
                                  : l.t('selectAll'),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Container(
                        margin: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: p.sheet,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: p.hairline),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Scrollbar(
                          controller: _hScroll,
                          child: SingleChildScrollView(
                            controller: _hScroll,
                            scrollDirection: Axis.horizontal,
                            child: SizedBox(
                              width: width,
                              child: Column(
                                children: [
                                  _header(l, p, cols),
                                  Expanded(
                                    child: ListView.builder(
                                      controller: _vScroll,
                                      itemCount: _rows.length,
                                      itemExtent: _rowH,
                                      keyboardDismissBehavior:
                                          ScrollViewKeyboardDismissBehavior
                                              .manual,
                                      padding: const EdgeInsets.only(
                                        bottom: 12,
                                      ),
                                      itemBuilder: (c, i) => _row(p, i, cols),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    AnimatedSize(
                      duration: AppMotion.base,
                      curve: AppMotion.curve,
                      alignment: AlignmentDirectional.bottomEnd,
                      child: _picked.isEmpty
                          ? const SizedBox(width: double.infinity)
                          : Padding(
                              padding: const EdgeInsets.fromLTRB(20, 10, 12, 0),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.table_rows_rounded,
                                    size: 16,
                                    color: p.accentText,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      l.n(_picked.length, 'rowsOne', 'rowsN'),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: p.accentText,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    key: const ValueKey('batch-clear-pick'),
                                    onPressed: _clearPicked,
                                    style: TextButton.styleFrom(
                                      foregroundColor: p.inkSoft,
                                    ),
                                    child: Text(
                                      l.t('clearSel'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                    ),
                    Container(
                      padding: const EdgeInsets.fromLTRB(20, 10, 20, 16),
                      child: Row(
                        children: [
                          GhostButton(
                            label: l.t('operations'),
                            icon: Icons.auto_fix_high_rounded,
                            onTap: _saving ? null : () => _openOps(context),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: PrimaryButton(
                              label: changed == 0
                                  ? l.t('done')
                                  : l.n(changed, 'saveOne', 'saveN'),
                              icon: Icons.check_rounded,
                              busy: _saving,
                              onTap: _save,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _submitFocusOnly() {
    final a = _active;
    if (a == null) return;
    _commitCell();
    final cols = _cols.map((c) => c.col).toList();
    final at = cols.indexOf(a.$2);
    final i = _indexOf(a.$1);
    if (i < 0) return;
    if (at >= 0 && at + 1 < cols.length) {
      _startEdit(_rows[i].id, cols[at + 1]);
    } else if (i + 1 < _rows.length) {
      _startEdit(_rows[i + 1].id, cols.first);
    } else {
      _focus.unfocus();
    }
  }

  void _step(int dir) {
    final a = _active;
    if (a == null) return;
    _commitCell();
    final cols = _cols.map((c) => c.col).toList();
    final at = cols.indexOf(a.$2) + dir;
    final i = _indexOf(a.$1);
    if (i < 0 || at < 0 || at >= cols.length) return;
    _startEdit(_rows[i].id, cols[at]);
  }

  String _title(L l, _Col c) => switch (c) {
    _Col.name => l.t('name'),
    _Col.phone1 => l.t('phone'),
    _Col.phone2 => '${l.t('phone')} 2',
    _Col.company => l.t('company'),
    _Col.note => l.t('note'),
  };

  Widget _header(L l, Palette p, List<_ColDef> cols) {
    return Container(
      height: _headH,
      decoration: BoxDecoration(
        color: p.paper,
        border: Border(bottom: BorderSide(color: p.hairline)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: _numW,
            child: Center(child: Text('#', style: AppText.label(p))),
          ),
          for (final c in cols)
            SizedBox(
              width: c.width,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(
                    _title(l, c.col).toUpperCase(),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppText.label(p),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _row(Palette p, int i, List<_ColDef> cols) {
    final r = _rows[i];
    final picked = _picked.contains(r.id);
    return Container(
      decoration: BoxDecoration(
        color: picked ? p.accentSoft.withValues(alpha: 0.45) : null,
        border: Border(
          bottom: BorderSide(color: p.hairline.withValues(alpha: 0.7)),
        ),
      ),
      child: Row(
        children: [
          _rowNumber(p, i, r, picked),
          for (final c in cols) _cellWidget(p, r, c),
        ],
      ),
    );
  }

  Widget _rowNumber(Palette p, int i, Person r, bool picked) {
    final style = TextStyle(
      fontSize: 12,
      color: picked ? p.accentText : p.inkFaint,
      fontWeight: FontWeight.w700,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Material(
      color: Colors.transparent,
      child: InkWell(
        key: ValueKey('rownum-$i'),
        onTap: () => _toggleRow(r.id),
        onLongPress: () => _pickAll(),
        splashColor: p.accent.withValues(alpha: 0.12),
        highlightColor: p.accent.withValues(alpha: 0.06),
        child: SizedBox(
          width: _numW,
          height: _rowH,
          child: Center(
            child: AnimatedSwitcher(
              duration: AppMotion.fast,
              child: picked
                  ? Icon(
                      Icons.check_rounded,
                      key: const ValueKey('pick'),
                      size: 16,
                      color: p.accentText,
                    )
                  : Text('${i + 1}', key: ValueKey('n$i'), style: style),
            ),
          ),
        ),
      ),
    );
  }

  Widget _cellWidget(Palette p, Person r, _ColDef def) {
    final c = def.col;
    final live = _live && _active == (r.id, c);
    final active = _active == (r.id, c);
    final changed = _cellChanged(r, c);
    final style = TextStyle(
      fontSize: 14.5,
      fontWeight: c == _Col.name ? FontWeight.w700 : FontWeight.w600,
      color: c == _Col.company || c == _Col.note ? p.inkSoft : p.ink,
      fontFeatures: def.phone ? const [FontFeature.tabularFigures()] : null,
    );
    Widget content;
    if (live) {
      content = TextField(
        controller: _cell,
        focusNode: _focus,
        style: style,
        maxLines: 1,
        keyboardType: def.phone ? TextInputType.phone : TextInputType.text,
        textInputAction: TextInputAction.next,
        onSubmitted: (_) => _submit(),
        onTap: () => _cell.selection = TextSelection(
          baseOffset: 0,
          extentOffset: _cell.text.length,
        ),
        decoration: const InputDecoration(
          isCollapsed: true,
          border: InputBorder.none,
        ),
      );
      if (def.phone) {
        content = Directionality(
          textDirection: TextDirection.ltr,
          child: content,
        );
      }
    } else {
      final v = _value(r, c);
      content = Text(
        v.isEmpty ? '—' : v,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textDirection: def.phone ? TextDirection.ltr : null,
        style: v.isEmpty ? style.copyWith(color: p.hairline) : style,
      );
    }
    final bg = live
        ? p.paper
        : changed
        ? p.accentSoft.withValues(alpha: 0.6)
        : Colors.transparent;
    return Material(
      color: bg,
      child: InkWell(
        key: ValueKey('cell-${r.id}-${c.name}'),
        onTap: live ? null : () => _startEdit(r.id, c),
        onLongPress: () => _pickRow(r.id),
        splashColor: p.accent.withValues(alpha: 0.12),
        highlightColor: p.accent.withValues(alpha: 0.05),
        child: AnimatedContainer(
          duration: AppMotion.fast,
          curve: AppMotion.curve,
          width: def.width,
          height: _rowH,
          alignment: AlignmentDirectional.centerStart,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            border: Border.all(
              color: active || live
                  ? p.accent
                  : (changed
                        ? p.accent.withValues(alpha: 0.35)
                        : Colors.transparent),
              width: live ? 1.8 : 1.1,
            ),
          ),
          child: content,
        ),
      ),
    );
  }
}

class _OpDef {
  final String key;
  final IconData icon;
  final String group;
  const _OpDef(this.key, this.icon, this.group);
}

const _ops = [
  _OpDef('opReplaceName', Icons.find_replace_rounded, 'grpNames'),
  _OpDef('opAffix', Icons.text_fields_rounded, 'grpNames'),
  _OpDef('opPattern', Icons.format_list_numbered_rounded, 'grpNames'),
  _OpDef('opCase', Icons.text_format_rounded, 'grpNames'),
  _OpDef('opSwap', Icons.swap_horiz_rounded, 'grpNames'),
  _OpDef('opClean', Icons.cleaning_services_outlined, 'grpNames'),
  _OpDef('opAddAlias', Icons.badge_outlined, 'grpAliases'),
  _OpDef('opKeepAlias', Icons.bookmark_add_outlined, 'grpAliases'),
  _OpDef('opPromoteAlias', Icons.swap_vert_rounded, 'grpAliases'),
  _OpDef('opClearAliases', Icons.layers_clear_outlined, 'grpAliases'),
  _OpDef('opAddCc', Icons.public_rounded, 'grpNumbers'),
  _OpDef('opRemoveCc', Icons.public_off_rounded, 'grpNumbers'),
  _OpDef('opPrefix', Icons.dialpad_rounded, 'grpNumbers'),
  _OpDef('opFormat', Icons.pin_outlined, 'grpNumbers'),
  _OpDef('opDedupeNums', Icons.filter_1_rounded, 'grpNumbers'),
  _OpDef('opLabel', Icons.label_outline_rounded, 'grpNumbers'),
  _OpDef('opCompany', Icons.business_rounded, 'grpOther'),
  _OpDef('opClearField', Icons.backspace_outlined, 'grpOther'),
  _OpDef('opNote', Icons.sticky_note_2_outlined, 'grpOther'),
];

const _groups = ['grpNames', 'grpAliases', 'grpNumbers', 'grpOther'];

class _OpsSheet extends StatefulWidget {
  final List<Person> rows;
  final bool scoped;
  final void Function(BatchOp) onApply;
  const _OpsSheet({
    required this.rows,
    required this.onApply,
    this.scoped = false,
  });

  @override
  State<_OpsSheet> createState() => _OpsSheetState();
}

class _OpsSheetState extends State<_OpsSheet> {
  String? _only;

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final p = context.pal;
    final groups = <String, List<_OpDef>>{};
    for (final o in _ops) {
      if (_only != null && o.group != _only) continue;
      (groups[o.group] ??= []).add(o);
    }
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: _only == null ? 0.8 : 0.66,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (c, scroll) => ListView(
        controller: scroll,
        padding: EdgeInsets.only(
          bottom: 20 + MediaQuery.of(context).padding.bottom,
        ),
        children: [
          const SheetHandle(),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
            child: Text(l.t('operations'), style: AppText.display(p, size: 36)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 0),
            child: Text(
              widget.scoped
                  ? l.n(widget.rows.length, 'rowsOne', 'rowsN')
                  : l.t('opsSub', {'n': widget.rows.length}),
              style: TextStyle(color: p.inkSoft, fontWeight: FontWeight.w600),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                Pill(
                  key: const ValueKey('ops-all'),
                  label: l.t('all'),
                  active: _only == null,
                  onTap: () => setState(() => _only = null),
                ),
                for (final g in _groups)
                  Pill(
                    key: ValueKey('ops-$g'),
                    label: l.t(g),
                    active: _only == g,
                    onTap: () => setState(() => _only = g),
                  ),
              ],
            ),
          ),
          for (final g in groups.entries) ...[
            SectionLabel(l.t(g.key)),
            for (final o in g.value)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 24),
                leading: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: p.paper,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: p.hairline),
                  ),
                  child: Icon(o.icon, size: 20, color: p.ink),
                ),
                title: Text(
                  l.t(o.key),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: p.ink,
                    fontSize: 15,
                  ),
                ),
                subtitle: Text(
                  l.t('${o.key}Sub'),
                  style: TextStyle(color: p.inkSoft, fontSize: 12.5),
                ),
                onTap: () async {
                  final op = await showDialog<BatchOp>(
                    context: context,
                    builder: (_) => _OpDialog(kind: o.key, rows: widget.rows),
                  );
                  if (op != null) widget.onApply(op);
                },
              ),
          ],
        ],
      ),
    );
  }
}

class _OpDialog extends StatefulWidget {
  final String kind;
  final List<Person> rows;
  const _OpDialog({required this.kind, required this.rows});

  @override
  State<_OpDialog> createState() => _OpDialogState();
}

class _OpDialogState extends State<_OpDialog> {
  final _a = TextEditingController();
  final _b = TextEditingController();
  bool _flag = false;
  CaseMode _case = CaseMode.title;
  NumFormat _fmt = NumFormat.e164;
  BlankField _blank = BlankField.name;
  String _label = 'mobile';

  @override
  void initState() {
    super.initState();
    if (widget.kind == 'opPattern') {
      _a.text = '{name}';
      _b.text = '1';
    }
    if (widget.kind == 'opNote') _flag = true;
  }

  @override
  void dispose() {
    _a.dispose();
    _b.dispose();
    super.dispose();
  }

  BatchOp? get _op {
    final a = _a.text;
    final b = _b.text;
    return switch (widget.kind) {
      'opReplaceName' => a.isEmpty ? null : ReplaceInName(a, b),
      'opAffix' => AffixName(prefix: a, suffix: b),
      'opPattern' => TemplateName(
        a,
        start: int.tryParse(b.trim()) ?? 1,
        pad: _flag
            ? (widget.rows.length + (int.tryParse(b) ?? 1)).toString().length
            : 0,
        onlyEmpty: false,
      ),
      'opCase' => CaseName(_case),
      'opSwap' => const SwapName(),
      'opClean' => const CleanName(),
      'opAddAlias' => a.trim().isEmpty ? null : AddAlias(a),
      'opKeepAlias' => const KeepNameAsAlias(),
      'opPromoteAlias' => const PromoteAlias(),
      'opClearAliases' => const ClearAliases(),
      'opAddCc' => a.trim().isEmpty ? null : AddCountryCode(a),
      'opRemoveCc' => a.trim().isEmpty ? null : RemoveCountryCode(a),
      'opPrefix' => a.trim().isEmpty ? null : ReplaceInNumbers(a, b),
      'opFormat' => FormatNumbers(_fmt),
      'opDedupeNums' => const DedupeNumbers(),
      'opLabel' => LabelNumbers(_label),
      'opCompany' => SetCompany(a, onlyEmpty: _flag),
      'opClearField' => ClearField(_blank),
      'opNote' => a.trim().isEmpty ? null : SetNote(a, append: _flag),
      _ => null,
    };
  }

  bool get _numberOp => const {
    'opAddCc',
    'opRemoveCc',
    'opPrefix',
    'opFormat',
    'opDedupeNums',
    'opLabel',
  }.contains(widget.kind);

  String _show(Person p) {
    if (widget.kind == 'opCompany') return p.org.isEmpty ? '—' : p.org;
    if (widget.kind == 'opNote') return p.note.isEmpty ? '—' : p.note;
    if (widget.kind == 'opPromoteAlias') {
      final a = p.cleanAliases;
      return a.isEmpty ? p.name : '${p.name} · ${a.join(', ')}';
    }
    if (const {
      'opAddAlias',
      'opKeepAlias',
      'opClearAliases',
    }.contains(widget.kind)) {
      final a = p.cleanAliases;
      return a.isEmpty ? '—' : a.join(', ');
    }
    if (widget.kind == 'opLabel') {
      return p.phones.map((e) => e.label).join(', ');
    }
    if (_numberOp) {
      return p.phones.isEmpty ? '—' : p.phones.map((e) => e.number).join(', ');
    }
    if (widget.kind == 'opClearField') {
      return switch (_blank) {
        BlankField.name => p.name.isEmpty ? '—' : p.name,
        BlankField.company => p.org.isEmpty ? '—' : p.org,
        BlankField.note => p.note.isEmpty ? '—' : p.note,
        BlankField.both => [
          p.name,
          p.org,
        ].where((s) => s.isNotEmpty).join(' · '),
      };
    }
    return p.name.isEmpty ? '—' : p.name;
  }

  @override
  Widget build(BuildContext context) {
    final l = L.of(context);
    final p = context.pal;
    final op = _op;
    final res = op == null
        ? const <(Person, Person)>[]
        : BatchOp.run(op, widget.rows);
    return AlertDialog(
      title: Text(
        l.t(widget.kind),
        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 19),
      ),
      contentPadding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
      content: SizedBox(
        width: 360,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ..._fields(l, p),
              const SizedBox(height: 14),
              _preview(l, p, res),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.t('cancel')),
        ),
        FilledButton(
          onPressed: res.isEmpty ? null : () => Navigator.pop(context, op),
          child: Text(
            res.isEmpty ? l.t('apply') : l.n(res.length, 'applyOne', 'applyN'),
          ),
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController c,
    String label, {
    String? hint,
    TextInputType? kb,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: TextField(
      controller: c,
      keyboardType: kb,
      onChanged: (_) => setState(() {}),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        isDense: true,
      ),
    ),
  );

  Widget _check(String label) => CheckboxListTile(
    value: _flag,
    dense: true,
    contentPadding: EdgeInsets.zero,
    controlAffinity: ListTileControlAffinity.leading,
    onChanged: (v) => setState(() => _flag = v ?? false),
    title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
  );

  Widget _choices<T>(List<(T, String)> items, T value, void Function(T) on) =>
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (v, label) in items)
            Pill(
              label: label,
              active: v == value,
              onTap: () => setState(() => on(v)),
            ),
        ],
      );

  List<Widget> _fields(L l, Palette p) {
    switch (widget.kind) {
      case 'opReplaceName':
        return [
          _field(_a, l.t('find')),
          _field(_b, l.t('replaceWith'), hint: l.t('leaveEmptyRemove')),
        ];
      case 'opAffix':
        return [
          _field(_a, l.t('prefix'), hint: 'Dr. '),
          _field(_b, l.t('suffix'), hint: ' (Work)'),
        ];
      case 'opPattern':
        return [
          _field(_a, l.t('pattern'), hint: 'Client {n} {name}'),
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              l.t('patternHelp'),
              style: TextStyle(fontSize: 12.5, color: p.inkSoft, height: 1.4),
            ),
          ),
          _field(_b, l.t('startAt'), kb: TextInputType.number),
          _check(l.t('padNumbers')),
        ];
      case 'opCase':
        return [
          _choices(
            [
              (CaseMode.title, 'Title Case'),
              (CaseMode.upper, 'UPPER'),
              (CaseMode.lower, 'lower'),
            ],
            _case,
            (v) => _case = v,
          ),
        ];
      case 'opAddCc':
        return [
          _field(_a, l.t('countryCode'), hint: '+971', kb: TextInputType.phone),
          Text(
            l.t('addCcHelp'),
            style: TextStyle(fontSize: 12.5, color: p.inkSoft, height: 1.4),
          ),
        ];
      case 'opRemoveCc':
        return [
          _field(_a, l.t('countryCode'), hint: '+971', kb: TextInputType.phone),
          Text(
            l.t('removeCcHelp'),
            style: TextStyle(fontSize: 12.5, color: p.inkSoft, height: 1.4),
          ),
        ];
      case 'opPrefix':
        return [
          _field(_a, l.t('oldPrefix'), hint: '050', kb: TextInputType.phone),
          _field(_b, l.t('newPrefix'), hint: '055', kb: TextInputType.phone),
        ];
      case 'opFormat':
        return [
          _choices(
            [
              (NumFormat.e164, '+14155550100'),
              (NumFormat.spaced, '+1 415 555 0100'),
              (NumFormat.digits, '14155550100'),
            ],
            _fmt,
            (v) => _fmt = v,
          ),
        ];
      case 'opLabel':
        return [
          _choices(
            [
              for (final x in const ['mobile', 'work', 'home', 'main', 'other'])
                (x, l.t('labels_$x')),
            ],
            _label,
            (v) => _label = v,
          ),
        ];
      case 'opCompany':
        return [
          _field(_a, l.t('company'), hint: l.t('leaveEmptyRemove')),
          _check(l.t('onlyEmpty')),
        ];
      case 'opClearField':
        return [
          _choices(
            [
              (BlankField.name, l.t('name')),
              (BlankField.company, l.t('company')),
              (BlankField.note, l.t('note')),
              (BlankField.both, l.t('blankBoth')),
            ],
            _blank,
            (v) => _blank = v,
          ),
          const SizedBox(height: 10),
          Text(
            l.t('opClearFieldSub'),
            style: TextStyle(fontSize: 12.5, color: p.inkSoft, height: 1.4),
          ),
        ];
      case 'opNote':
        return [_field(_a, l.t('note')), _check(l.t('appendNote'))];
      case 'opAddAlias':
        return [
          _field(_a, l.t('alias'), hint: l.t('aliasHint')),
          Text(
            l.t('opAddAliasHelp'),
            style: TextStyle(fontSize: 12.5, color: p.inkSoft, height: 1.4),
          ),
        ];
      default:
        return [
          Text(
            l.t('${widget.kind}Sub'),
            style: TextStyle(color: p.inkSoft, height: 1.4),
          ),
        ];
    }
  }

  Widget _preview(L l, Palette p, List<(Person, Person)> res) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.paper,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.hairline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            res.isEmpty
                ? l.t('noChanges')
                : l.t('willChange', {'n': res.length}),
            style: AppText.label(
              p,
            ).copyWith(color: res.isEmpty ? p.inkFaint : p.accentText),
          ),
          for (final (b, a) in res.take(4)) ...[
            const SizedBox(height: 10),
            Text(
              _show(b),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.inkFaint,
                fontSize: 13,
                decoration: TextDecoration.lineThrough,
              ),
            ),
            Text(
              _show(a),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: p.ink,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ],
          if (res.length > 4)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                l.t('andMore', {'n': res.length - 4}),
                style: TextStyle(color: p.inkSoft, fontSize: 12.5),
              ),
            ),
          if (_op case final BatchOp skipOp when skipOp.skipKey != null)
            if (widget.rows.where(skipOp.skips).length case final n when n > 0)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  l.t(skipOp.skipKey!, {'n': n}),
                  style: TextStyle(color: p.inkSoft, fontSize: 12.5),
                ),
              ),
        ],
      ),
    );
  }
}

class _NextCellIntent extends Intent {
  const _NextCellIntent();
}

class _PrevCellIntent extends Intent {
  const _PrevCellIntent();
}

class _LeaveCellIntent extends Intent {
  const _LeaveCellIntent();
}
