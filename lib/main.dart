import 'dart:typed_data';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:flutter_map/flutter_map.dart' as fm;
import 'package:latlong2/latlong.dart' as lt;
import 'package:url_launcher/url_launcher.dart';
import 'theme/brand.dart';
import 'features/post_task/post_task_form.dart';
import 'features/map/campus_map.dart';
import 'data/uthm_pois.dart';
import 'services/auth_service.dart';
import 'features/auth/login_page.dart';
import 'features/auth/register_page.dart';
import 'features/auth/auth_gate.dart';
import 'features/admin/admin_dashboard.dart';

void main() {
  runApp(const CampusLinkApp());
}

enum _ActivityType { posted, accepted, completed }

class _TaskActivityEntry {
  final String title;
  final String subtitle;
  final DateTime timestamp;
  final _ActivityType type;

  const _TaskActivityEntry({
    required this.title,
    required this.subtitle,
    required this.timestamp,
    required this.type,
  });
}

class _RecentActivityList extends StatelessWidget {
  final List<_TaskActivityEntry> entries;
  const _RecentActivityList({required this.entries});

  @override
  Widget build(BuildContext context) {
    final Color border = CupertinoColors.systemGrey4.resolveFrom(context).withOpacity(0.6);

    return Column(
      children: [
        for (int i = 0; i < entries.length; i++)
          _RecentActivityTile(
            entry: entries[i],
            showDivider: i != entries.length - 1,
            dividerColor: border,
          ),
      ],
    );
  }
}

class _RecentActivityTile extends StatelessWidget {
  final _TaskActivityEntry entry;
  final bool showDivider;
  final Color dividerColor;

  const _RecentActivityTile({
    required this.entry,
    required this.showDivider,
    required this.dividerColor,
  });

  IconData get _icon {
    switch (entry.type) {
      case _ActivityType.posted:
        return CupertinoIcons.pencil_circle_fill;
      case _ActivityType.accepted:
        return CupertinoIcons.hand_thumbsup_fill;
      case _ActivityType.completed:
        return CupertinoIcons.check_mark_circled_solid;
    }
  }

  Color _iconColor(BuildContext context) {
    switch (entry.type) {
      case _ActivityType.posted:
        return BrandColors.primary.resolveFrom(context);
      case _ActivityType.accepted:
        return CupertinoColors.activeOrange.resolveFrom(context);
      case _ActivityType.completed:
        return BrandColors.accent.resolveFrom(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    final Color timestampColor = CupertinoColors.secondaryLabel.resolveFrom(context);

    return Semantics(
      label: entry.title,
      value: '${entry.subtitle}, ${formatTimestamp(entry.timestamp)}',
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _iconColor(context).withOpacity(0.16),
                  shape: BoxShape.circle,
                ),
                child: Icon(_icon, size: 20, color: _iconColor(context)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.title,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      entry.subtitle,
                      style: TextStyle(color: CupertinoColors.label.resolveFrom(context).withOpacity(0.75)),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  formatTimestamp(entry.timestamp),
                  style: TextStyle(color: timestampColor, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          if (showDivider)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, thickness: 1, color: dividerColor),
            ),
        ],
      ),
    );
  }
}

class CampusLinkApp extends StatelessWidget {
  const CampusLinkApp({super.key});

  @override
  Widget build(BuildContext context) {
    return CupertinoApp(
      debugShowCheckedModeBanner: false,
      title: 'CampusLink',
      theme: const CupertinoThemeData(
        brightness: Brightness.light,
        primaryColor: BrandColors.primary,
        barBackgroundColor: BrandColors.navBarBackground,
        scaffoldBackgroundColor: BrandColors.scaffoldBackground,
      ),
      home: AuthGate(signedIn: (_) => const HomePage()),
    );
  }
}

class _TasksMapView extends StatelessWidget {
  final List<TaskItem> tasks;
  final String? category;
  const _TasksMapView({required this.tasks, this.category});

  @override
  Widget build(BuildContext context) {
    final filtered = category == null
        ? tasks
        : tasks.where((t) => t.category.toLowerCase() == category!.toLowerCase()).toList();

    if (filtered.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(CupertinoIcons.map_pin_slash, size: 48, color: CupertinoColors.inactiveGray),
              SizedBox(height: 12),
              Text('No tasks on the map yet', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              SizedBox(height: 6),
              Text('When tasks include known campus locations they will appear here.'),
            ],
          ),
        ),
      );
    }

    final markers = <fm.Marker>[];
    int idx = 0;
    for (final task in filtered) {
      final from = resolvePlaceToLatLng(task.from);
      final to = resolvePlaceToLatLng(task.to);
      final color = idx % 2 == 0 ? BrandColors.primary.resolveFrom(context) : BrandColors.accent.resolveFrom(context);
      if (from != null) {
        markers.add(_taskMarker(task: task, coord: from, color: color, isFrom: true));
      }
      if (to != null) {
        markers.add(_taskMarker(task: task, coord: to, color: color, isFrom: false));
      }
      idx++;
    }

    if (markers.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: const [
              Icon(CupertinoIcons.map_pin_ellipse, size: 48, color: CupertinoColors.inactiveGray),
              SizedBox(height: 12),
              Text('No mapped locations', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
              SizedBox(height: 6),
              Text('These tasks do not match our campus location list yet.'),
            ],
          ),
        ),
      );
    }

    final avgLat = markers.map((m) => m.point.latitude).reduce((a, b) => a + b) / markers.length;
    final avgLng = markers.map((m) => m.point.longitude).reduce((a, b) => a + b) / markers.length;

    return ClipRRect(
      borderRadius: BorderRadius.circular(24),
      child: fm.FlutterMap(
        options: fm.MapOptions(
          initialCenter: lt.LatLng(avgLat, avgLng),
          initialZoom: 15,
          interactionOptions: const fm.InteractionOptions(
            flags: fm.InteractiveFlag.all & ~fm.InteractiveFlag.rotate,
          ),
        ),
        children: [
          fm.TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.example.testv1',
          ),
          fm.MarkerLayer(markers: markers),
        ],
      ),
    );
  }

  fm.Marker _taskMarker({required TaskItem task, required LatLng coord, required Color color, required bool isFrom}) {
    return fm.Marker(
      point: lt.LatLng(coord.latitude, coord.longitude),
      width: 140,
      height: 64,
      alignment: Alignment.topCenter,
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: CupertinoColors.systemGrey6.withOpacity(0.95),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(color: color.withOpacity(0.35), blurRadius: 10, offset: const Offset(0, 4)),
              ],
            ),
            child: Text(
              '${isFrom ? 'From' : 'To'}: ${task.title}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: color),
            ),
          ),
          const SizedBox(height: 4),
          Icon(CupertinoIcons.location_solid, color: color, size: 22),
        ],
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

enum ActiveTab { available, ongoing, myPosted, map }
enum PaymentMethod { cod, online }
enum TaskStatus { posted, accepted, inProgress, completed }

// Result returned by TaskDetailsPage to inform the Home of actions taken
class DetailsActionResult {
  final String action; // 'accept' | 'cancel' | 'duplicate' | 'none'
  final PostTaskResult? newPost; // used when action == 'duplicate'
  const DetailsActionResult(this.action, {this.newPost});
}

String formatTimestamp(DateTime dt) {
  final now = DateTime.now();
  final local = dt.toLocal();
  String day;
  if (local.year == now.year && local.month == now.month && local.day == now.day) {
    day = 'Today';
  } else if (local.year == now.year && local.month == now.month && local.day == now.day - 1) {
    day = 'Yesterday';
  } else {
    day = '${local.day}/${local.month}/${local.year}';
  }
  int h = local.hour % 12; if (h == 0) h = 12; final m = local.minute.toString().padLeft(2, '0');
  final suffix = local.hour >= 12 ? 'PM' : 'AM';
  return '$day, $h:$m $suffix';
}

// Admin contact configuration — replace with your real contact info
const String kAdminEmail = 'zaffhaziq0@gmail.com';
const String kAdminPhone = '+60194906087';

class _HomePageState extends State<HomePage> {
  late List<TaskItem> _tasks;
  final ScrollController _availableScrollController = ScrollController();
  final ScrollController _ongoingScrollController = ScrollController();
  final ScrollController _myPostedScrollController = ScrollController();
  String get _me => AuthService.instance.currentUser?.id ?? 'me';
  ActiveTab _activeTab = ActiveTab.available;
  String? _activeCategoryFilter; // null means no filter

  List<TaskItem> get _available {
    // Show all posted tasks, including my own, in Available (accepting own tasks is still blocked elsewhere)
    return _tasks.where((t) => t.status == TaskStatus.posted).toList();
  }

  List<TaskItem> get _ongoing {
    return _tasks.where((t) => t.assigneeId == _me && t.status != TaskStatus.completed).toList();
  }

  List<TaskItem> get _myPosted {
    return _tasks.where((t) => t.ownerId == _me).toList();
  }

  int get _jobsAcceptedCount {
    return _tasks.where((t) => t.assigneeId == _me && t.status != TaskStatus.posted).length;
  }

  double get _totalEarnings {
    return _tasks
        .where((t) => t.assigneeId == _me && t.status == TaskStatus.completed)
        .fold(0.0, (sum, task) => sum + _parseFee(task.fee));
  }

  double _parseFee(String fee) {
    final match = RegExp(r'(\d+)(?:[.,](\d+))?').firstMatch(fee);
    if (match == null) return 0.0;
    final whole = match.group(1);
    final fractional = match.group(2);
    final value = '${whole ?? '0'}${fractional != null ? '.${fractional.padRight(2, '0')}' : ''}';
    return double.tryParse(value) ?? 0.0;
  }

  List<_TaskActivityEntry> get _recentActivities {
    final List<_TaskActivityEntry> entries = [];

    for (final task in _tasks) {
      if (task.ownerId == _me) {
        entries.add(
          _TaskActivityEntry(
            title: 'Posted "${task.title}"',
            subtitle: task.fee.isNotEmpty ? 'Fee ${task.fee}' : 'No fee set',
            timestamp: task.createdAt,
            type: _ActivityType.posted,
          ),
        );
      }

      if (task.assigneeId == _me) {
        if (task.acceptedAt != null) {
          entries.add(
            _TaskActivityEntry(
              title: 'Accepted "${task.title}"',
              subtitle: 'Due ${task.timeWindow}',
              timestamp: task.acceptedAt!,
              type: _ActivityType.accepted,
            ),
          );
        }
        if (task.completedAt != null) {
          entries.add(
            _TaskActivityEntry(
              title: 'Completed "${task.title}"',
              subtitle: 'Earned ${task.fee}',
              timestamp: task.completedAt!,
              type: _ActivityType.completed,
            ),
          );
        }
      }
    }

    entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return entries.take(5).toList();
  }

  List<TaskItem> _applyCategoryFilter(List<TaskItem> base) {
    if (_activeCategoryFilter == null) return base;
    final key = _activeCategoryFilter!.toLowerCase();
    return base.where((t) => t.category.toLowerCase() == key).toList();
  }

  @override
  void initState() {
    super.initState();
    _tasks = List<TaskItem>.from(_sampleTasks);
  }

  Future<void> _openPostForm() async {
    final result = await Navigator.of(context).push<PostTaskResult>(
      CupertinoPageRoute(builder: (_) => const PostTaskFormPage()),
    );
    if (result != null) {
      final id = DateTime.now().millisecondsSinceEpoch.toString();
      setState(() {
        _tasks.insert(
          0,
          TaskItem(
            id: id,
            ownerId: _me,
            title: result.title,
            category: result.category,
            from: result.from,
            to: result.to,
            fee: result.fee,
            timeWindow: result.timeWindow,
            status: TaskStatus.posted,
          ),
        );
        _activeTab = ActiveTab.myPosted; // focus My posted after adding
      });
      await Future<void>.delayed(const Duration(milliseconds: 50));
      final controller = _myPostedScrollController;
      if (controller.hasClients) {
        controller.animateTo(
          0,
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
        );
      }
      if (!mounted) return;
      showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('Task posted'),
          content: const Text('Your task has been added to My posted.'),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  Future<void> _openTaskDetails(TaskItem task, {required bool canAccept}) async {
    final result = await Navigator.of(context).push<DetailsActionResult>(
      CupertinoPageRoute(
        builder: (_) => TaskDetailsPage(task: task, canAccept: canAccept, me: _me),
      ),
    );

    if (result == null) return;

    switch (result.action) {
      case 'accept':
        if (canAccept) {
          setState(() {
            task.status = TaskStatus.accepted;
            task.assigneeId = _me;
            task.acceptedAt = DateTime.now();
          });
          if (!mounted) return;
          showCupertinoDialog(
            context: context,
            builder: (ctx) => CupertinoAlertDialog(
              title: const Text('Task accepted'),
              content: const Text('The task is now in your Ongoing list.'),
              actions: [
                CupertinoDialogAction(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('OK'),
                ),
                CupertinoDialogAction(
                  onPressed: () {
                    Navigator.of(ctx).pop();
                    setState(() => _activeTab = ActiveTab.ongoing);
                  },
                  isDefaultAction: true,
                  child: const Text('View Ongoing'),
                ),
              ],
            ),
          );
        }
        break;
      case 'cancel':
        // Remove the task entirely when canceled as per preference
        setState(() {
          _tasks.removeWhere((t) => t.id == task.id);
        });
        if (!mounted) return;
        await showCupertinoDialog(
          context: context,
          builder: (ctx) => CupertinoAlertDialog(
            title: const Text('Task canceled'),
            content: const Text('The task has been removed.'),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK')),
            ],
          ),
        );
        break;
      case 'duplicate':
        if (result.newPost != null) {
          final id = DateTime.now().millisecondsSinceEpoch.toString();
          final np = result.newPost!;
          setState(() {
            _tasks.insert(
              0,
              TaskItem(
                id: id,
                ownerId: _me,
                title: np.title,
                category: np.category,
                from: np.from,
                to: np.to,
                fee: np.fee,
                timeWindow: np.timeWindow,
                status: TaskStatus.posted,
              ),
            );
            _activeTab = ActiveTab.myPosted;
          });
        }
        break;
      default:
        break;
    }
  }

  // ===== Support (Contact Admin) =====
  Future<void> _openSupportSheet() async {
    await showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Need help?'),
        message: const Text('Contact the admin for support.'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () { Navigator.of(ctx).pop(); _emailAdmin(); },
            child: const Text('Email Admin'),
          ),
          CupertinoActionSheetAction(
            onPressed: () { Navigator.of(ctx).pop(); _callAdmin(); },
            child: const Text('Call Admin'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  bool _isPlaceholderContact() {
    return kAdminEmail == 'admin@uthm.edu.my' || kAdminPhone.contains('XXXX');
  }

  Future<void> _ensureConfiguredOr(VoidCallback proceed) async {
    if (_isPlaceholderContact()) {
      await showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('Configure admin contact'),
          content: const Text('Admin contact is using placeholder values. Please set the real email/phone in code.'),
          actions: [
            CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK')),
          ],
        ),
      );
      return;
    }
    proceed();
  }

  Future<void> _emailAdmin() async {
    await _ensureConfiguredOr(() async {
      final subject = Uri.encodeComponent('CampusLink Support');
      final body = Uri.encodeComponent('Hello Admin,\n\nI need help with...');
      final uri = Uri.parse('mailto:$kAdminEmail?subject=$subject&body=$body');
      await _launch(uri);
    });
  }


  Future<void> _callAdmin() async {
    await _ensureConfiguredOr(() async {
      final uri = Uri.parse('tel:$kAdminPhone');
      await _launch(uri);
    });
  }

  Future<void> _adminDeleteTask(TaskItem task) async {
    setState(() {
      _tasks.removeWhere((t) => t.id == task.id);
    });
  }

  Future<void> _launch(Uri uri) async {
    try {
      if (await canLaunchUrl(uri)) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        await showCupertinoDialog(
          context: context,
          builder: (ctx) => CupertinoAlertDialog(
            title: const Text('Cannot open'),
            content: Text('No application can handle this action:\n${uri.toString()}'),
            actions: [
              CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK')),
            ],
          ),
        );
      }
    } catch (e) {
      await showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('Error'),
          content: Text('Failed to launch:\n$e'),
          actions: [
            CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK')),
          ],
        ),
      );
    }
  }

  // ===== Account sheet (show email, logout) =====
  Future<void> _openAccountSheet() async {
    final email = AuthService.instance.currentEmail ?? 'Not signed in';
    await showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Account'),
        message: Text(email),
        actions: [
          if (AuthService.instance.currentUser?.role == 'admin')
            CupertinoActionSheetAction(
              onPressed: () {
                Navigator.of(ctx).pop();
                Navigator.of(context).push(
                  CupertinoPageRoute(
                    builder: (_) => AdminDashboardPage(
                      tasksSnapshot: List<TaskItem>.from(_tasks),
                      onDeleteTask: _adminDeleteTask,
                    ),
                  ),
                );
              },
              child: const Text('Admin dashboard'),
            ),
          if (AuthService.instance.currentUser != null)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () async {
                Navigator.of(ctx).pop();
                await AuthService.instance.logout();
              },
              child: const Text('Log out'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.of(context).padding.top;
    final int jobsAccepted = _jobsAcceptedCount;
    final double totalEarnings = _totalEarnings;
    final List<_TaskActivityEntry> activities = _recentActivities;

    return CupertinoPageScaffold(
      child: Stack(
        children: [
          // Decorative gradient background for the hero area
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            child: IgnorePointer(
              child: Container(
                height: safeTop + 140,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      BrandColors.primary.resolveFrom(context).withOpacity(0.08),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 1000),
            switchInCurve: Curves.easeInOut,
            switchOutCurve: Curves.easeInOut,
            transitionBuilder: (child, animation) {
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween<Offset>(
                    begin: const Offset(0.03, 0),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              );
            },
            child: CustomScrollView(
              key: ValueKey(_activeTab),
              controller: _activeTab == ActiveTab.available
                  ? _availableScrollController
                  : (_activeTab == ActiveTab.ongoing
                  ? _ongoingScrollController
                  : (_activeTab == ActiveTab.myPosted ? _myPostedScrollController : _availableScrollController)),            slivers: [
              CupertinoSliverNavigationBar(
                largeTitle: const _BrandTitle(),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: _openPostForm,
                      child: const Icon(CupertinoIcons.add_circled_solid, size: 26, color: BrandColors.primary),
                    ),
                    const SizedBox(width: 6),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: _openSupportSheet,
                      child: const Icon(CupertinoIcons.question_circle_fill, size: 24, color: BrandColors.primary),
                    ),
                    const SizedBox(width: 6),
                    CupertinoButton(
                      padding: EdgeInsets.zero,
                      onPressed: _openAccountSheet,
                      child: const _Avatar(),
                    ),
                  ],
                ),
                stretch: true,
                border: null,
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: _HomeStatsRow(
                    jobsAccepted: jobsAccepted,
                    totalEarnings: totalEarnings,
                  ),
                ),
              ),
              if (activities.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Recent activity',
                          style: TextStyle(
                            color: CupertinoColors.label.resolveFrom(context),
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                        const SizedBox(height: 10),
                        _RecentActivityList(entries: activities),
                      ],
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(16, safeTop > 0 ? 0 : 8, 16, 8),
                  child: const _SearchBar(),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: _activeTab == ActiveTab.map
                      ? const SizedBox.shrink()
                      : _CategoriesRow(
                          selectedLabel: _activeCategoryFilter,
                          onSelected: (label) {
                            setState(() {
                              _activeCategoryFilter = (_activeCategoryFilter == label) ? null : label;
                            });
                          },
                        ),
                ),
              ),
              if (_activeTab != ActiveTab.map)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: _SectionHeader(
                      title: _activeTab == ActiveTab.available
                          ? 'Available tasks${_activeCategoryFilter != null ? ' — ${_activeCategoryFilter}' : ''}'
                          : (_activeTab == ActiveTab.ongoing
                              ? 'Ongoing tasks${_activeCategoryFilter != null ? ' — ${_activeCategoryFilter}' : ''}'
                              : 'My posted${_activeCategoryFilter != null ? ' — ${_activeCategoryFilter}' : ''}'),
                    ),
                  ),
                ),
              if (_activeTab != ActiveTab.map)
                SliverToBoxAdapter(
                  child: Builder(
                    builder: (context) {
                      final base = _activeTab == ActiveTab.available ? _available : (_activeTab == ActiveTab.ongoing ? _ongoing : _myPosted);
                      final list = _applyCategoryFilter(base);
                      if (list.isNotEmpty) return const SizedBox.shrink();
                      final (title, message) = () {
                        if (_activeTab == ActiveTab.available) {
                          return (
                            'No available tasks',
                            _activeCategoryFilter == null
                                ? 'New tasks will appear here as they are posted.'
                                : 'No tasks in ${_activeCategoryFilter} right now.',
                          );
                        } else if (_activeTab == ActiveTab.ongoing) {
                          return (
                            'No ongoing tasks',
                            _activeCategoryFilter == null
                                ? 'Tasks you accept will appear here.'
                                : 'No tasks in ${_activeCategoryFilter} right now.',
                          );
                        } else {
                          return (
                            'No posted tasks',
                            _activeCategoryFilter == null
                                ? 'Use the + button to post your first task.'
                                : 'No tasks in ${_activeCategoryFilter} right now.',
                          );
                        }
                      }();
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(32, 32, 32, 48),
                        child: _EmptyState(
                          title: title,
                          message: message,
                        ),
                      );
                    },
                  ),
                ),
              if (_activeTab != ActiveTab.map)
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final base = _activeTab == ActiveTab.available ? _available : (_activeTab == ActiveTab.ongoing ? _ongoing : _myPosted);
                      final list = _applyCategoryFilter(base);
                      final task = list[index];
                      final canAccept = (_activeTab == ActiveTab.available) && task.status == TaskStatus.posted && task.ownerId != _me;
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => _openTaskDetails(task, canAccept: canAccept),
                          child: TaskCard(
                            task: task,
                            onDetails: () => _openTaskDetails(task, canAccept: canAccept),
                            showCompletedDot: _activeTab == ActiveTab.myPosted && task.status == TaskStatus.completed,
                            ownerLabel: task.ownerId == _me ? 'by You' : 'by ${task.ownerId}',
                          ),
                        ),
                      );
                    },
                    childCount: () {
                      final base = _activeTab == ActiveTab.available ? _available : (_activeTab == ActiveTab.ongoing ? _ongoing : _myPosted);
                      final list = _applyCategoryFilter(base);
                      return list.length;
                    }(),
                  ),
                ),
              // Bottom spacer so content isn't hidden behind the nav pill
              const SliverToBoxAdapter(child: SizedBox(height: 110)),
            ],
          ),
    ),
          if (_activeTab == ActiveTab.map)
            Positioned.fill(
              child: _TasksMapView(tasks: _available, category: _activeCategoryFilter),
            ),
          if (_activeTab == ActiveTab.map)
            Positioned(
              top: safeTop + 12,
              left: 16,
              right: 16,
              child: Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      decoration: BoxDecoration(
                        color: CupertinoColors.systemGrey6.resolveFrom(context).withOpacity(0.95),
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(color: CupertinoColors.black.withOpacity(0.08), blurRadius: 12, offset: const Offset(0, 4)),
                        ],
                      ),
                      child: Row(
                        children: [
                          Icon(CupertinoIcons.slider_horizontal_3, size: 18, color: BrandColors.primary.resolveFrom(context)),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _activeCategoryFilter == null ? 'All categories' : 'Filter: ${_activeCategoryFilter}',
                              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          if (_activeCategoryFilter != null)
                            CupertinoButton(
                              padding: EdgeInsets.zero,
                              onPressed: () => setState(() => _activeCategoryFilter = null),
                              child: const Text('Clear'),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    color: BrandColors.primary.resolveFrom(context),
                    onPressed: () => setState(() => _activeTab = ActiveTab.available),
                    child: const Text('View list', style: TextStyle(color: CupertinoColors.white)),
                  ),
                ],
              ),
            ),
          // Bottom navigation pill
          Positioned(
            left: 0,
            right: 0,
            bottom: MediaQuery.of(context).padding.bottom + 12,
            child: _BottomNavPill(
              active: _activeTab,
              onTab: (tab) => setState(() => _activeTab = tab),
            ),
          ),
        ],
      ),
    );
  }
}

class _BottomNavPill extends StatelessWidget {
  final ActiveTab active;
  final ValueChanged<ActiveTab> onTab;
  const _BottomNavPill({required this.active, required this.onTab});

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoDynamicColor.resolve(BrandColors.primary, context).withOpacity(0.95);
    final shadow = CupertinoColors.black.withOpacity(0.2);
    final highlightColor = CupertinoDynamicColor.resolve(CupertinoColors.white, context).withOpacity(0.18);
    final unselectedColor = CupertinoDynamicColor.resolve(CupertinoColors.white, context).withOpacity(0.7);
    const tabs = [
      (ActiveTab.available, CupertinoIcons.list_bullet, 'Available'),
      (ActiveTab.ongoing, CupertinoIcons.arrow_2_circlepath, 'Ongoing'),
      (ActiveTab.myPosted, CupertinoIcons.square_list, 'My posted'),
      (ActiveTab.map, CupertinoIcons.map, 'Map'),
    ];

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(color: shadow, blurRadius: 16, offset: const Offset(0, 8)),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final itemWidth = constraints.maxWidth / tabs.length;
          final activeIndex = tabs.indexWhere((tab) => tab.$1 == active).clamp(0, tabs.length - 1);
          final duration = const Duration(milliseconds: 260);

          return SizedBox(
            height: 56,
            child: Stack(
              children: [
                AnimatedPositioned(
                  duration: duration,
                  curve: Curves.easeOutCubic,
                  left: activeIndex * itemWidth,
                  width: itemWidth,
                  top: 2,
                  bottom: 2,
                  child: AnimatedContainer(
                    duration: duration,
                    curve: Curves.easeOutCubic,
                    decoration: BoxDecoration(
                      color: highlightColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                  ),
                ),
                Row(
                  children: tabs.map((tab) {
                    final selected = tab.$1 == active;
                    final icon = tab.$2;
                    final label = tab.$3;
                    final color = selected ? CupertinoColors.white : unselectedColor;

                    return Expanded(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => onTab(tab.$1),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(icon, color: color, size: 22),
                              const SizedBox(height: 4),
                              AnimatedDefaultTextStyle(
                                duration: duration,
                                curve: Curves.easeOutCubic,
                                style: TextStyle(
                                  color: color,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                                child: Text(label),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BrandTitle extends StatelessWidget {
  const _BrandTitle();

  @override
  Widget build(BuildContext context) {
    final fg = CupertinoDynamicColor.resolve(CupertinoColors.label, context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Use the provided logo as the brand mark in the large title
        SizedBox(
          height: 40,
          child: Image.asset(
            'assets/CAMPUSLINK-Photoroom.png',
            fit: BoxFit.contain,
            filterQuality: FilterQuality.high,
            semanticLabel: 'CampusLink logo',
            excludeFromSemantics: false,
          ),
        ),
        const SizedBox(width: 4),
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: CampusLinkHeading(baseColor: fg),
          ),
        ),
      ],
    );
  }
}

class _HomeStatsRow extends StatelessWidget {
  final int jobsAccepted;
  final double totalEarnings;
  const _HomeStatsRow({required this.jobsAccepted, required this.totalEarnings});

  @override
  Widget build(BuildContext context) {
    final Color cardBg = CupertinoColors.systemGrey5.resolveFrom(context);
    final Color label = CupertinoColors.secondaryLabel.resolveFrom(context);
    final Color primary = BrandColors.primary.resolveFrom(context);
    final Color accent = BrandColors.accent.resolveFrom(context);
    final double width = MediaQuery.sizeOf(context).width;
    final bool shouldWrap = width < 360;

    Widget card({required IconData icon, required String labelText, required String value, required Color accentColor}) {
      final cardContent = Semantics(
          label: labelText,
          value: value,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: accentColor.withOpacity(0.18),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, size: 22, color: accentColor),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(labelText, style: TextStyle(color: label, fontSize: 13, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 4),
                    Text(value, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700)),
                  ],
                ),
              ],
            ),
          ),
        );

      if (shouldWrap) {
        return SizedBox(width: double.infinity, child: cardContent);
      }

      return Expanded(child: cardContent);
    }

    final String earningsLabel = totalEarnings == 0
        ? 'RM 0'
        : 'RM ${totalEarnings.toStringAsFixed(totalEarnings.truncateToDouble() == totalEarnings ? 0 : 2)}';

    final children = [
      card(
        icon: CupertinoIcons.briefcase_fill,
        labelText: 'Jobs accepted',
        value: jobsAccepted.toString(),
        accentColor: primary,
      ),
      SizedBox(width: shouldWrap ? 0 : 14, height: shouldWrap ? 12 : 0),
      card(
        icon: CupertinoIcons.money_dollar_circle_fill,
        labelText: 'Total earning',
        value: earningsLabel,
        accentColor: accent,
      ),
    ];

    if (shouldWrap) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      );
    }

    return Row(children: children);
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.asset(
        'assets/universiti_tun_hussein_onn_malaysia_uthm_5.jpg',
        width: 32,
        height: 32,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.high,
      ),
    );
  }
}

class _SearchBar extends StatelessWidget {
  const _SearchBar();

  @override
  Widget build(BuildContext context) {
    return const CupertinoSearchTextField(
      placeholder: 'Search tasks or places',
      suffixIcon: Icon(CupertinoIcons.mic, color: CupertinoColors.inactiveGray),
    );
  }
}

class _CategoriesRow extends StatelessWidget {
  final String? selectedLabel;
  final ValueChanged<String> onSelected;
  const _CategoriesRow({required this.selectedLabel, required this.onSelected});

  @override
  Widget build(BuildContext context) {
    final categories = const [
      ('Food', CupertinoIcons.cart),
      ('Documents', CupertinoIcons.doc_plaintext),
      ('Parcel', CupertinoIcons.cube_box),
      ('Store', CupertinoIcons.bag),
      ('Other', CupertinoIcons.ellipsis_circle),
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          const SizedBox(width: 4),
          for (final (label, icon) in categories)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: _CategoryChip(
                label: label,
                icon: icon,
                selected: selectedLabel == label,
                onTap: () => onSelected(label),
              ),
            ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;
  const _CategoryChip({required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoDynamicColor.resolve(CupertinoColors.systemGrey5, context);
    final fg = CupertinoDynamicColor.resolve(CupertinoColors.label, context);
    final Color chipBg = selected ? BrandColors.primary : bg;
    final Color textColor = selected ? CupertinoColors.white : fg;
    final Color iconColor = selected ? CupertinoColors.white : fg.withOpacity(0.8);

    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container
        (
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: chipBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 18, color: iconColor),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: textColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  final String? actionText;
  final VoidCallback? onAction;
  const _SectionHeader({
    required this.title,
    this.actionText,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    final fg = CupertinoDynamicColor.resolve(CupertinoColors.label, context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: TextStyle(
            color: fg,
            fontSize: 20,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
        if (actionText != null)
          CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: onAction,
            child: Text(
              actionText!,
              style: TextStyle(
                fontSize: 15,
                color: BrandColors.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class TaskItem {
  final String id;
  String ownerId; // who posted
  String? assigneeId; // who accepted
  TaskStatus status;
  DateTime createdAt;
  DateTime? acceptedAt;
  DateTime? startedAt;
  DateTime? completedAt;

  // Proof photos (local memory for MVP)
  final List<Uint8List> proofPhotos;

  // Existing descriptive fields
  String title;
  String category;
  String from;
  String to;
  String fee;
  String timeWindow;

  TaskItem({
    required this.id,
    required this.ownerId,
    this.assigneeId,
    this.status = TaskStatus.posted,
    DateTime? createdAt,
    this.acceptedAt,
    this.startedAt,
    this.completedAt,
    List<Uint8List>? proofPhotos,
    // Existing required
    required this.title,
    required this.category,
    required this.from,
    required this.to,
    required this.fee,
    required this.timeWindow,
  })  : createdAt = createdAt ?? DateTime.now(),
        proofPhotos = proofPhotos ?? <Uint8List>[];
}

final List<TaskItem> _sampleTasks = <TaskItem>[
  TaskItem(
    id: 't1',
    ownerId: 'u_alice',
    title: 'Deliver documents to FKEE Office',
    category: 'Documents',
    from: 'Registrar\'s Office',
    to: 'Faculty of Electrical and Electronic Engineering (FKEE)',
    fee: 'RM8',
    timeWindow: 'By 3:00 PM',
  ),
  TaskItem(
    id: 't2',
    ownerId: 'me',
    title: 'Collect references from Tunku Tun Aminah Library',
    category: 'Documents',
    from: 'Tunku Tun Aminah Library',
    to: 'Faculty of Computer Science and Information Technology (FSKTM)',
    fee: 'RM6',
    timeWindow: 'By 2:00 PM',
  ),
  TaskItem(
    id: 't3',
    ownerId: 'u_bob',
    title: 'Submit health form at University Health Centre',
    category: 'Other',
    from: 'Faculty of Technology Management and Business (FPTP)',
    to: 'University Health Centre',
    fee: 'RM5',
    timeWindow: 'Before 2:15 PM',
  ),
  TaskItem(
    id: 't4',
    ownerId: 'me',
    title: 'Deliver parcel to Kolej Kediaman Tun Dr. Ismail',
    category: 'Parcel',
    from: 'Office of Auxiliary Police and Security Management',
    to: 'Kolej Kediaman Tun Dr. Ismail',
    fee: 'RM7',
    timeWindow: 'After 5:00 PM',
  ),
];

class TaskCard extends StatelessWidget {
  final TaskItem task;
  final VoidCallback? onDetails;
  final bool showCompletedDot;
  final String? ownerLabel; // e.g., "by You" or "by Alice"
  const TaskCard({super.key, required this.task, this.onDetails, this.showCompletedDot = false, this.ownerLabel});

  Color _statusColor(BuildContext context) {
    switch (task.status) {
      case TaskStatus.posted:
        return CupertinoColors.systemGrey4.resolveFrom(context);
      case TaskStatus.accepted:
        return BrandColors.primary.resolveFrom(context);
      case TaskStatus.inProgress:
        return CupertinoColors.activeOrange.resolveFrom(context);
      case TaskStatus.completed:
        return BrandColors.accent.resolveFrom(context);
    }
  }

  String _statusLabel() {
    switch (task.status) {
      case TaskStatus.posted:
        return 'Posted';
      case TaskStatus.accepted:
        return 'Accepted';
      case TaskStatus.inProgress:
        return 'In progress';
      case TaskStatus.completed:
        return 'Completed';
    }
  }

  @override
  Widget build(BuildContext context) {
    final cardBg = CupertinoDynamicColor.resolve(CupertinoColors.systemBackground, context);
    final shadow = CupertinoDynamicColor.resolve(CupertinoColors.systemGrey3, context);
    final label = CupertinoDynamicColor.resolve(CupertinoColors.secondaryLabel, context);

    return Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            boxShadow: [
              BoxShadow(
                color: shadow.withOpacity(0.25),
                blurRadius: 16,
                offset: const Offset(0, 6),
              )
            ],
            border: Border.all(color: shadow.withOpacity(0.25), width: 0.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    _CategoryPill(text: task.category),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: _statusColor(context).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        _statusLabel(),
                        style: TextStyle(
                          color: _statusColor(context),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Spacer(),
                    Text(
                      task.fee,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: BrandColors.accent,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  task.title,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (ownerLabel != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    ownerLabel!,
                    style: TextStyle(
                      fontSize: 13,
                      color: CupertinoColors.secondaryLabel.resolveFrom(context),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Row(
                  children: [
                    const Icon(CupertinoIcons.location, size: 18, color: CupertinoColors.inactiveGray),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        '${task.from} → ${task.to}',
                        style: TextStyle(color: label, fontSize: 15),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(CupertinoIcons.time, size: 18, color: CupertinoColors.inactiveGray),
                    const SizedBox(width: 6),
                    Text(
                      task.timeWindow,
                      style: TextStyle(color: label, fontSize: 15),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
              ],
            ),
          ),
        ),
        if (showCompletedDot)
          Positioned(
            top: 6,
            right: 6,
            child: Semantics(
              label: 'Completed',
              child: Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: CupertinoColors.destructiveRed,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _CategoryPill extends StatelessWidget {
  final String text;
  const _CategoryPill({required this.text});

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoDynamicColor.resolve(CupertinoColors.systemGrey5, context);
    final fg = CupertinoDynamicColor.resolve(CupertinoColors.label, context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: fg,
          fontSize: 13,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.1,
        ),
      ),
    );
  }
}



class _TaskTabsSegment extends StatelessWidget {
  final ActiveTab value;
  final ValueChanged<ActiveTab> onChanged;
  const _TaskTabsSegment({required this.value, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemGrey5.resolveFrom(context);
    final label = CupertinoColors.label.resolveFrom(context);
    final selectedTextColor = CupertinoColors.white;

    Widget tabLabel(String text, bool selected) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: selected ? selectedTextColor : label,
            ),
          ),
        );

    return CupertinoSlidingSegmentedControl<ActiveTab>(
      groupValue: value,
      backgroundColor: bg,
      thumbColor: BrandColors.primary,
      children: {
        ActiveTab.available: tabLabel('Available', value == ActiveTab.available),
        ActiveTab.ongoing: tabLabel('Ongoing', value == ActiveTab.ongoing),
        ActiveTab.myPosted: tabLabel('My posted', value == ActiveTab.myPosted),
      },
      onValueChanged: (v) {
        if (v != null) onChanged(v);
      },
    );
  }
}

class _EmptyState extends StatelessWidget {
  final String title;
  final String message;
  const _EmptyState({required this.title, required this.message});

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    final fg = CupertinoColors.label.resolveFrom(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(CupertinoIcons.tray, size: 42, color: CupertinoColors.inactiveGray),
        const SizedBox(height: 10),
        Text(title, style: TextStyle(color: fg, fontSize: 17, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(color: secondary, fontSize: 15),
        ),
      ],
    );
  }
}


// ================= Task Details Page =================
class TaskDetailsPage extends StatefulWidget {
  final TaskItem task;
  final bool canAccept;
  final String me;
  const TaskDetailsPage({super.key, required this.task, required this.canAccept, required this.me});

  @override
  State<TaskDetailsPage> createState() => _TaskDetailsPageState();
}

class _TaskDetailsPageState extends State<TaskDetailsPage> {
  // Payment state
  PaymentMethod _payment = PaymentMethod.cod;
  String? _selectedBank;
  final TextEditingController _accountController = TextEditingController();
  ImageProvider? _qrImage;

  bool _accepting = false;
  bool _pickingQr = false;
  bool _completing = false;
  bool _starting = false;
  bool _addingProof = false;

  bool get _isOwner => widget.task.ownerId == widget.me;
  bool get _isAssignee => widget.task.assigneeId == widget.me;

  Future<void> _openOwnerActions() async {
    await showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Manage task'),
        message: const Text('Edit, duplicate, or cancel this task'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.of(ctx).pop();
              // Open edit form with initial values
              final res = await Navigator.of(context).push<PostTaskResult>(
                CupertinoPageRoute(
                  builder: (_) => PostTaskFormPage(
                    isEditing: true,
                    initialTitle: widget.task.title,
                    initialCategory: widget.task.category,
                    initialFrom: widget.task.from,
                    initialTo: widget.task.to,
                    initialFee: widget.task.fee,
                    initialDue: DateTime.now().add(const Duration(hours: 1)),
                  ),
                ),
              );
              if (res != null) {
                setState(() {
                  widget.task.title = res.title;
                  widget.task.category = res.category;
                  widget.task.from = res.from;
                  widget.task.to = res.to;
                  widget.task.fee = res.fee;
                  widget.task.timeWindow = res.timeWindow;
                });
                await showCupertinoDialog(
                  context: context,
                  builder: (dctx) => CupertinoAlertDialog(
                    title: const Text('Task updated'),
                    content: const Text('Your changes have been saved.'),
                    actions: [
                      CupertinoDialogAction(onPressed: () => Navigator.of(dctx).pop(), child: const Text('OK')),
                    ],
                  ),
                );
              }
            },
            child: const Text('Edit'),
          ),
          CupertinoActionSheetAction(
            onPressed: () async {
              Navigator.of(ctx).pop();
              // Duplicate: prefill form; on save, return to Home with a duplicate action
              final res = await Navigator.of(context).push<PostTaskResult>(
                CupertinoPageRoute(
                  builder: (_) => PostTaskFormPage(
                    initialTitle: widget.task.title,
                    initialCategory: widget.task.category,
                    initialFrom: widget.task.from,
                    initialTo: widget.task.to,
                    initialFee: widget.task.fee,
                    initialDue: DateTime.now().add(const Duration(hours: 1)),
                  ),
                ),
              );
              if (!mounted) return;
              if (res != null) {
                Navigator.of(context).pop(DetailsActionResult('duplicate', newPost: res));
              }
            },
            child: const Text('Duplicate'),
          ),
          CupertinoActionSheetAction(
            isDestructiveAction: true,
            onPressed: () async {
              Navigator.of(ctx).pop();
              final confirm = await showCupertinoDialog<bool>(
                context: context,
                builder: (cctx) => CupertinoAlertDialog(
                  title: const Text('Cancel this task?'),
                  content: const Text('This cannot be undone.'),
                  actions: [
                    CupertinoDialogAction(onPressed: () => Navigator.of(cctx).pop(false), child: const Text('No')),
                    CupertinoDialogAction(isDestructiveAction: true, onPressed: () => Navigator.of(cctx).pop(true), child: const Text('Yes, cancel')),
                  ],
                ),
              );
              if (confirm == true && mounted) {
                Navigator.of(context).pop(const DetailsActionResult('cancel'));
              }
            },
            child: const Text('Cancel task'),
          ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Close'),
        ),
      ),
    );
  }

  Future<void> _contactRequester() async {
    final t = widget.task;
    final subject = Uri.encodeComponent('Task contact: ${t.title}');
    final body = Uri.encodeComponent('Task ID: ${t.id}\nOwner: ${t.ownerId}\nAssignee: ${t.assigneeId ?? '-'}\nStatus: ${t.status}\nFrom: ${t.from}\nTo: ${t.to}\nTime: ${t.timeWindow}');
    final uri = Uri.parse('mailto:$kAdminEmail?subject=$subject&body=$body');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } else {
      if (!mounted) return;
      await showCupertinoDialog(
        context: context,
        builder: (ctx) => const CupertinoAlertDialog(
          title: Text('Cannot open email'),
          content: Text('No email app available.'),
        ),
      );
    }
  }

  @override
  void dispose() {
    _accountController.dispose();
    super.dispose();
  }

  bool get _isPaymentValid {
    if (_payment == PaymentMethod.cod) return true;
    final digits = _accountController.text.replaceAll(RegExp(r'[^0-9]'), '');
    return (_selectedBank != null && _selectedBank!.isNotEmpty) && digits.length >= 5;
  }

  Future<void> _openBankPicker() async {
    final banks = <String>[
      'Maybank', 'CIMB', 'Public Bank', 'RHB', 'Hong Leong', 'AmBank', 'Bank Islam', 'Bank Rakyat', 'BSN', 'OCBC', 'UOB', 'Standard Chartered'
    ];
    String temp = _selectedBank ?? banks.first;
    await showCupertinoModalPopup(
      context: context,
      builder: (ctx) => Container(
        height: 300,
        color: CupertinoColors.systemBackground.resolveFrom(context),
        child: Column(
          children: [
            SizedBox(
              height: 44,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    onPressed: () => Navigator.of(ctx).pop(),
                    child: const Text('Cancel'),
                  ),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    onPressed: () {
                      setState(() => _selectedBank = temp);
                      Navigator.of(ctx).pop();
                    },
                    child: const Text('Done', style: TextStyle(fontWeight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
            Container(height: 0.5, color: CupertinoColors.systemGrey4.resolveFrom(context)),
            Expanded(
              child: CupertinoPicker(
                itemExtent: 36,
                scrollController: FixedExtentScrollController(initialItem: _selectedBank == null ? 0 : banks.indexOf(_selectedBank!).clamp(0, banks.length - 1)),
                onSelectedItemChanged: (i) { temp = banks[i]; },
                children: [for (final b in banks) Center(child: Text(b))],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _pickQrImage() async {
    final picker = ImagePicker();

    Future<void> pick(ImageSource source) async {
      try {
        setState(() => _pickingQr = true);
        final XFile? file = await picker.pickImage(
          source: source,
          maxWidth: 1200,
          maxHeight: 1200,
          imageQuality: 85,
        );
        if (file != null) {
          final Uint8List bytes = await file.readAsBytes();
          if (!mounted) return;
          setState(() {
            _qrImage = MemoryImage(bytes);
          });
        }
      } on PlatformException catch (e) {
        if (!mounted) return;
        showCupertinoDialog(
          context: context,
          builder: (ctx) => CupertinoAlertDialog(
            title: const Text('Could not access'),
            content: Text(
              source == ImageSource.camera
                  ? 'Camera access is unavailable or denied. Please enable it in Settings and try again.\n\n(${e.code})'
                  : 'Photos access is unavailable or denied. Please enable it in Settings and try again.\n\n(${e.code})',
            ),
            actions: [
              CupertinoDialogAction(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('OK'),
              ),
            ],
          ),
        );
      } catch (_) {
        // Ignore other errors silently for now.
      } finally {
        if (mounted) setState(() => _pickingQr = false);
      }
    }

    await showCupertinoModalPopup(
      context: context,
      builder: (ctx) => CupertinoActionSheet(
        title: const Text('Attach QR code'),
        message: const Text('Choose how to attach your bank QR code'),
        actions: [
          CupertinoActionSheetAction(
            onPressed: () { Navigator.of(ctx).pop(); pick(ImageSource.camera); },
            child: const Text('Take Photo'),
          ),
          CupertinoActionSheetAction(
            onPressed: () { Navigator.of(ctx).pop(); pick(ImageSource.gallery); },
            child: const Text('Choose from Library'),
          ),
          if (_qrImage != null)
            CupertinoActionSheetAction(
              isDestructiveAction: true,
              onPressed: () { setState(() => _qrImage = null); Navigator.of(ctx).pop(); },
              child: const Text('Remove attached image'),
            ),
        ],
        cancelButton: CupertinoActionSheetAction(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
      ),
    );
  }

  Future<void> _accept() async {
    if (_accepting) return;
    if (!_isPaymentValid) {
      showCupertinoDialog(
        context: context,
        builder: (ctx) => CupertinoAlertDialog(
          title: const Text('Payment details required'),
          content: const Text('Please select a bank and enter an account number to accept with Online transfer.'),
          actions: [
            CupertinoDialogAction(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    setState(() => _accepting = true);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    Navigator.of(context).pop(const DetailsActionResult('accept'));
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final bg = CupertinoColors.systemBackground.resolveFrom(context);
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    // Try to resolve UTHM coordinates for the task's From/To labels
    final LatLng? fromCoord = resolvePlaceToLatLng(task.from);
    final LatLng? toCoord = resolvePlaceToLatLng(task.to);

    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: const Text('Task details'),
        backgroundColor: BrandColors.navBarBackground,
        trailing: (_isOwner && widget.task.status == TaskStatus.posted)
            ? CupertinoButton(
                padding: EdgeInsets.zero,
                onPressed: _openOwnerActions,
                child: const Icon(CupertinoIcons.ellipsis_circle, size: 24),
              )
            : null,
      ),
      child: SafeArea(
        bottom: false,
        child: ListView(
          children: [
            const SizedBox(height: 8),
            CupertinoFormSection.insetGrouped(
              backgroundColor: bg,
              header: const Text('Summary'),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              task.title,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                            ),
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                _CategoryPill(text: task.category),
                                const SizedBox(width: 10),
                                Text(
                                  task.timeWindow,
                                  style: TextStyle(color: secondary),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Text(
                        task.fee,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: BrandColors.accent,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            CupertinoFormSection.insetGrouped(
              backgroundColor: bg,
              header: const Text('Route'),
              children: [
                _IconTextTile(icon: CupertinoIcons.location_solid, label: 'From', value: task.from),
                if (resolvePlaceToPoi(task.from) != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(48, 0, 16, 10),
                    child: Text('Mapped: ${resolvePlaceToPoi(task.from)!.name}', style: TextStyle(color: secondary, fontSize: 13)),
                  ),
                _IconTextTile(icon: CupertinoIcons.location, label: 'To', value: task.to),
                if (resolvePlaceToPoi(task.to) != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(48, 0, 16, 10),
                    child: Text('Mapped: ${resolvePlaceToPoi(task.to)!.name}', style: TextStyle(color: secondary, fontSize: 13)),
                  ),
              ],
            ),
            if (fromCoord != null && toCoord != null)
              CupertinoFormSection.insetGrouped(
                backgroundColor: bg,
                header: const Text('Map'),
                children: [
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: CampusMap(from: fromCoord!, to: toCoord!),
                  ),
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Text(
                      'Distance shown is straight-line (approx.).',
                      style: TextStyle(color: CupertinoColors.secondaryLabel, fontSize: 13),
                    ),
                  ),
                ],
              ),
            // Notes placeholder for future wiring
            CupertinoFormSection.insetGrouped(
              backgroundColor: bg,
              header: const Text('Notes'),
              children: const [
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Text(
                    'No additional notes provided.',
                    style: TextStyle(color: CupertinoColors.secondaryLabel),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            // Payment section
            CupertinoFormSection.insetGrouped(
              backgroundColor: bg,
              header: const Text('Payment'),
              children: [
                // Method selector
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  child: Row(
                    children: [
                      const SizedBox(width: 4),
                      Expanded(
                        child: CupertinoSlidingSegmentedControl<PaymentMethod>(
                          groupValue: _payment,
                          backgroundColor: CupertinoColors.systemGrey5,
                          thumbColor: BrandColors.primary,
                          children: const {
                            PaymentMethod.cod: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              child: Text('COD'),
                            ),
                            PaymentMethod.online: Padding(
                              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                              child: Text('Online transfer'),
                            ),
                          },
                          onValueChanged: (v) => setState(() => _payment = v ?? PaymentMethod.cod),
                        ),
                      ),
                      const SizedBox(width: 4),
                    ],
                  ),
                ),
                if (_payment == PaymentMethod.online)
                  Padding(
                    padding: const EdgeInsets.only(left: 0, right: 0, top: 0, bottom: 8),
                    child: Column(
                      children: [
                        // Bank picker row
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                          child: SizedBox(
                            height: 44,
                            child: Row(
                              children: [
                                const SizedBox(width: 4),
                                const SizedBox(width: 96, child: Text('Bank')),
                                Expanded(
                                  child: CupertinoButton(
                                    padding: EdgeInsets.zero,
                                    alignment: Alignment.centerLeft,
                                    onPressed: _openBankPicker,
                                    child: Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          _selectedBank ?? 'Select bank',
                                          style: TextStyle(
                                            color: (_selectedBank == null)
                                                ? CupertinoColors.placeholderText.resolveFrom(context)
                                                : CupertinoColors.secondaryLabel.resolveFrom(context),
                                          ),
                                        ),
                                        const Icon(CupertinoIcons.chevron_right, size: 18, color: CupertinoColors.inactiveGray),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                              ],
                            ),
                          ),
                        ),
                        // Account number
                        CupertinoTextFormFieldRow(
                          controller: _accountController,
                          placeholder: 'e.g., 123456789',
                          prefix: const Text('Account No.'),
                          keyboardType: const TextInputType.numberWithOptions(signed: false, decimal: false),
                          onChanged: (_) => setState(() {}),
                        ),
                        // QR code attach
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const SizedBox(width: 4),
                              const SizedBox(width: 96, child: Text('QR Code')),
                              GestureDetector(
                                onTap: _pickQrImage,
                                child: Container(
                                  width: 56,
                                  height: 56,
                                  decoration: BoxDecoration(
                                    color: CupertinoColors.systemGrey5.resolveFrom(context),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: _qrImage == null
                                      ? const Icon(CupertinoIcons.qrcode, color: CupertinoColors.inactiveGray)
                                      : Image(image: _qrImage!, fit: BoxFit.cover),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: CupertinoButton(
                                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                  color: CupertinoColors.systemGrey5,
                                  borderRadius: BorderRadius.circular(10),
                                  onPressed: _pickQrImage,
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(CupertinoIcons.photo_on_rectangle, size: 18, color: CupertinoColors.label),
                                      SizedBox(width: 6),
                                      Text('Attach QR image', style: TextStyle(color: CupertinoColors.label)),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            // Tracking section
            CupertinoFormSection.insetGrouped(
              backgroundColor: bg,
              header: const Text('Tracking'),
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        const Text('Status'),
                        const SizedBox(width: 12),
                        _StatusBadge(status: task.status),
                      ]),
                      const SizedBox(height: 8),
                      Text('Posted:  ' + formatTimestamp(task.createdAt)),
                      if (task.acceptedAt != null) Text('Accepted: ' + formatTimestamp(task.acceptedAt!)),
                      if (task.startedAt != null) Text('In progress: ' + formatTimestamp(task.startedAt!)),
                      if (task.completedAt != null) Text('Completed: ' + formatTimestamp(task.completedAt!)), 
                    ],
                  ),
                ),
              ],
            ),
            // Proofs section
            CupertinoFormSection.insetGrouped(
              backgroundColor: bg,
              header: const Text('Proof of completion'),
              children: [
                if (task.proofPhotos.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    child: Text('No proof uploaded yet.', style: TextStyle(color: CupertinoColors.secondaryLabel)),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                    child: _ProofGrid(photos: task.proofPhotos),
                  ),
              ],
            ),
            // Contextual actions for Tasker
            if (_isAssignee && task.status == TaskStatus.accepted)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Column(
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: CupertinoButton(
                        color: CupertinoColors.systemGrey5,
                        borderRadius: BorderRadius.circular(12),
                        onPressed: _contactRequester,
                        child: const Text('Contact requester'),
                      ),
                    ),
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: CupertinoButton(
                        color: BrandColors.primary,
                        borderRadius: BorderRadius.circular(12),
                        onPressed: _starting ? null : () async {
                          setState(() => _starting = true);
                          await Future<void>.delayed(const Duration(milliseconds: 200));
                          setState(() {
                            task.status = TaskStatus.inProgress;
                            task.startedAt = DateTime.now();
                            _starting = false;
                          });
                        },
                        child: _starting
                            ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                            : const Text('Start task', style: TextStyle(color: CupertinoColors.white)),
                      ),
                    ),
                  ],
                ),
              ),
            if (_isAssignee && task.status == TaskStatus.inProgress)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                child: Row(
                  children: [
                    Expanded(
                      child: CupertinoButton(
                        color: CupertinoColors.systemGrey5,
                        borderRadius: BorderRadius.circular(12),
                        onPressed: _addingProof ? null : () async {
                          setState(() => _addingProof = true);
                          // Use gallery to add a proof; reuse image_picker
                          final picker = ImagePicker();
                          try {
                            final XFile? file = await picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, maxHeight: 1600, imageQuality: 85);
                            if (file != null) {
                              final bytes = await file.readAsBytes();
                              setState(() {
                                task.proofPhotos.add(bytes);
                              });
                            }
                          } finally {
                            if (mounted) setState(() => _addingProof = false);
                          }
                        },
                        child: _addingProof
                            ? const CupertinoActivityIndicator()
                            : const Text('Add proof photo'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: CupertinoButton(
                        color: BrandColors.accent,
                        borderRadius: BorderRadius.circular(12),
                        onPressed: _completing || task.proofPhotos.isEmpty ? null : () async {
                          setState(() => _completing = true);
                          await Future<void>.delayed(const Duration(milliseconds: 200));
                          setState(() {
                            task.status = TaskStatus.completed;
                            task.completedAt = DateTime.now();
                            _completing = false;
                          });
                        },
                        child: _completing
                            ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                            : const Text('Mark as completed', style: TextStyle(color: CupertinoColors.white)),
                      ),
                    ),
                  ],
                ),
              ),
            if (widget.canAccept)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: SizedBox(
                  width: double.infinity,
                  child: CupertinoButton(
                    color: BrandColors.primary,
                    borderRadius: BorderRadius.circular(12),
                    onPressed: _accepting ? null : _accept,
                    child: _accepting
                        ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                        : const Text(
                            'Accept task',
                            style: TextStyle(color: CupertinoColors.white),
                          ),
                  ),
                ),
              ),
            const SizedBox(height: 12),
          ],
        ),
      ),
    );
  }
}

class _IconTextTile extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _IconTextTile({required this.icon, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final secondary = CupertinoColors.secondaryLabel.resolveFrom(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: CupertinoColors.inactiveGray),
          const SizedBox(width: 10),
          SizedBox(width: 64, child: Text(label)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              style: TextStyle(color: secondary),
            ),
          ),
        ],
      ),
    );
  }
}


// ===== Status badge for details and cards =====
class _StatusBadge extends StatelessWidget {
  final TaskStatus status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color color;
    String label;
    switch (status) {
      case TaskStatus.posted:
        color = CupertinoColors.systemGrey4.resolveFrom(context);
        label = 'Posted';
        break;
      case TaskStatus.accepted:
        color = BrandColors.primary.resolveFrom(context);
        label = 'Accepted';
        break;
      case TaskStatus.inProgress:
        color = CupertinoColors.activeOrange.resolveFrom(context);
        label = 'In progress';
        break;
      case TaskStatus.completed:
        color = BrandColors.accent.resolveFrom(context);
        label = 'Completed';
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(label, style: TextStyle(color: color, fontWeight: FontWeight.w600, fontSize: 12)),
    );
  }
}

// ===== Proof thumbnails grid =====
class _ProofGrid extends StatelessWidget {
  final List<Uint8List> photos;
  const _ProofGrid({required this.photos});

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: photos.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 3,
        crossAxisSpacing: 8,
        mainAxisSpacing: 8,
      ),
      itemBuilder: (context, index) {
        return GestureDetector(
          onTap: () {
            Navigator.of(context).push(CupertinoPageRoute(
              builder: (_) => _ProofViewer(photos: photos, initialIndex: index),
            ));
          },
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.memory(photos[index], fit: BoxFit.cover),
          ),
        );
      },
    );
  }
}

class _ProofViewer extends StatefulWidget {
  final List<Uint8List> photos;
  final int initialIndex;
  const _ProofViewer({required this.photos, this.initialIndex = 0});

  @override
  State<_ProofViewer> createState() => _ProofViewerState();
}

class _ProofViewerState extends State<_ProofViewer> {
  late final PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.photos.length - 1);
    _controller = PageController(initialPage: _index);
  }

  @override
  Widget build(BuildContext context) {
    return CupertinoPageScaffold(
      navigationBar: CupertinoNavigationBar(
        middle: Text('${_index + 1} / ${widget.photos.length}'),
        trailing: CupertinoButton(
          padding: EdgeInsets.zero,
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('Close'),
        ),
      ),
      child: SafeArea(
        child: PageView.builder(
          controller: _controller,
          onPageChanged: (i) => setState(() => _index = i),
          itemCount: widget.photos.length,
          itemBuilder: (context, i) {
            return InteractiveViewer(
              child: Center(
                child: Image.memory(widget.photos[i], fit: BoxFit.contain),
              ),
            );
          },
        ),
      ),
    );
  }
}




