import 'package:flutter/cupertino.dart';
import '../../services/auth_service.dart';
import '../../theme/brand.dart';
import '../../main.dart' show TaskItem, TaskStatus; // reuse TaskItem for display

class AdminDashboardPage extends StatefulWidget {
  final List<TaskItem> tasksSnapshot;
  final Future<void> Function(TaskItem task) onDeleteTask;
  const AdminDashboardPage({super.key, required this.tasksSnapshot, required this.onDeleteTask});

  @override
  State<AdminDashboardPage> createState() => _AdminDashboardPageState();
}

enum _AdminTab { users, tasks }

class _AdminDashboardPageState extends State<AdminDashboardPage> {
  _AdminTab _tab = _AdminTab.users;
  late List<TaskItem> _tasks;

  @override
  void initState() {
    super.initState();
    _tasks = List<TaskItem>.from(widget.tasksSnapshot);
  }

  @override
  void didUpdateWidget(covariant AdminDashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.tasksSnapshot, widget.tasksSnapshot)) {
      _tasks = List<TaskItem>.from(widget.tasksSnapshot);
    }
  }

  Future<void> _handleDeleteTask(TaskItem task) async {
    final confirmed = await showCupertinoDialog<bool>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: const Text('Delete this task?'),
        content: Text('Are you sure you want to remove "${task.title}"?'),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await widget.onDeleteTask(task);
      if (!mounted) return;
      setState(() {
        _tasks.removeWhere((t) => t.id == task.id);
      });
      if (!mounted) return;
      await showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('Task deleted'),
          content: const Text('The task has been removed.'),
          actions: [
            CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK')),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      await showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('Failed to delete'),
          content: Text(e.toString()),
          actions: [
            CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK')),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemBackground.resolveFrom(context);

    final users = AuthService.instance.listLocalUsers();
    final tasks = _tasks;

    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Admin Dashboard'),
        backgroundColor: BrandColors.navBarBackground,
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: CupertinoSlidingSegmentedControl<_AdminTab>(
                groupValue: _tab,
                children: const {
                  _AdminTab.users: Padding(padding: EdgeInsets.symmetric(vertical: 6, horizontal: 8), child: Text('Users')),
                  _AdminTab.tasks: Padding(padding: EdgeInsets.symmetric(vertical: 6, horizontal: 8), child: Text('Tasks')),
                },
                onValueChanged: (v) => setState(() => _tab = v ?? _AdminTab.users),
                backgroundColor: CupertinoColors.systemGrey5,
                thumbColor: BrandColors.primary,
              ),
            ),
            const SizedBox(height: 8),
            Expanded(
              child: _tab == _AdminTab.users
                  ? _UsersList(users: users)
                  : _TasksList(tasks: tasks, onDelete: _handleDeleteTask),
            )
          ],
        ),
      ),
    );
  }
}

class _UsersList extends StatelessWidget {
  final List<AuthUser> users;
  const _UsersList({required this.users});

  @override
  Widget build(BuildContext context) {
    final fg = CupertinoColors.label.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return ListView.builder(
      itemCount: users.length,
      itemBuilder: (context, i) {
        final u = users[i];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Container(
            decoration: BoxDecoration(
              color: CupertinoColors.systemBackground.resolveFrom(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: CupertinoColors.systemGrey4.resolveFrom(context), width: 0.5),
              boxShadow: [
                BoxShadow(color: CupertinoColors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, 4)),
              ],
            ),
            child: ListTile(
              title: Text(u.email, style: TextStyle(color: fg)),
              subtitle: Text('${u.phone ?? '-'}   •   ${u.role ?? 'student'}', style: TextStyle(color: secondary)),
            ),
          ),
        );
      },
    );
  }
}

class _TasksList extends StatelessWidget {
  final List<TaskItem> tasks;
  final Future<void> Function(TaskItem task) onDelete;
  const _TasksList({required this.tasks, required this.onDelete});

  String _status(TaskStatus s) {
    switch (s) {
      case TaskStatus.posted: return 'Posted';
      case TaskStatus.accepted: return 'Accepted';
      case TaskStatus.inProgress: return 'In progress';
      case TaskStatus.completed: return 'Completed';
    }
  }

  @override
  Widget build(BuildContext context) {
    final fg = CupertinoColors.label.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    if (tasks.isEmpty) {
      return const Center(child: Text('No tasks yet', style: TextStyle(color: CupertinoColors.secondaryLabel)));
    }
    return ListView.builder(
      itemCount: tasks.length,
      itemBuilder: (context, i) {
        final t = tasks[i];
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Container(
            decoration: BoxDecoration(
              color: CupertinoColors.systemBackground.resolveFrom(context),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: CupertinoColors.systemGrey4.resolveFrom(context), width: 0.5),
              boxShadow: [
                BoxShadow(color: CupertinoColors.black.withOpacity(0.06), blurRadius: 10, offset: const Offset(0, 4)),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(t.title, style: TextStyle(color: fg, fontWeight: FontWeight.w600)),
                            const SizedBox(height: 4),
                            Text('${t.category} • ${t.fee}\n${t.from} → ${t.to}', style: TextStyle(color: secondary)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: CupertinoColors.systemGrey5.resolveFrom(context),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(_status(t.status), style: TextStyle(color: fg, fontSize: 12, fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
                Container(
                  height: 1,
                  color: CupertinoColors.systemGrey4.resolveFrom(context).withOpacity(0.4),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                  child: Row(
                    children: [
                      const Spacer(),
                      CupertinoButton(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                        color: CupertinoColors.systemRed.resolveFrom(context),
                        onPressed: () => onDelete(t),
                        child: const Text('Delete task', style: TextStyle(color: CupertinoColors.white)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// Minimal ListTile mimic using Cupertino
class ListTile extends StatelessWidget {
  final Widget? title;
  final Widget? subtitle;
  const ListTile({super.key, this.title, this.subtitle});
  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (title != null) title!,
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            subtitle!,
          ]
        ],
      ),
    );
  }
}
