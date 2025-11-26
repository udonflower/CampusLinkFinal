import 'dart:async';
import 'package:flutter/cupertino.dart';
import '../../services/auth_service.dart';
import 'login_page.dart';
import '../../theme/brand.dart';

class AuthGate extends StatefulWidget {
  final WidgetBuilder signedIn;
  const AuthGate({super.key, required this.signedIn});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  bool _ready = false;
  late StreamSubscription _sub;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await AuthService.instance.init();
    if (!mounted) return;
    setState(() => _ready = true);
    _sub = AuthService.instance.onAuthStateChanged.listen((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _sub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const CupertinoPageScaffold(
        navigationBar: CupertinoNavigationBar(
          middle: Text('CampusLink'),
          backgroundColor: BrandColors.navBarBackground,
        ),
        child: Center(child: CupertinoActivityIndicator()),
      );
    }

    final user = AuthService.instance.currentUser;
    if (user == null) {
      return const LoginPage();
    }
    return widget.signedIn(context);
  }
}
