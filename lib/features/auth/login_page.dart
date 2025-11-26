import 'package:flutter/cupertino.dart';
import '../../theme/brand.dart';
import '../../services/auth_service.dart';
import 'register_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailCtrl = TextEditingController();
  final _pwCtrl = TextEditingController();
  bool _secure = true;
  bool _submitting = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _pwCtrl.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    if (_submitting) return;
    final email = _emailCtrl.text.trim();
    final pw = _pwCtrl.text;
    if (email.isEmpty || pw.isEmpty) {
      await _alert('Missing information', 'Please enter your email and password.');
      return;
    }
    setState(() => _submitting = true);
    try {
      await AuthService.instance.login(email: email, password: pw);
      // AuthGate will pick up the state change and navigate to Home.
    } on AuthException catch (e) {
      await _alert('Login failed', e.message);
    } catch (e) {
      await _alert('Error', e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _loginAdmin() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      _emailCtrl.text = 'cb230204@student.uthm.edu.my';
      _pwCtrl.text = 'admin';
      await AuthService.instance.loginAdminQuick();
    } on AuthException catch (e) {
      await _alert('Admin login failed', e.message);
    } catch (e) {
      await _alert('Error', e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _alert(String title, String msg) async {
    await showCupertinoDialog(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(title),
        content: Text(msg),
        actions: [
          CupertinoDialogAction(onPressed: () => Navigator.of(ctx).pop(), child: const Text('OK')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = CupertinoColors.systemBackground.resolveFrom(context);
    return CupertinoPageScaffold(
      navigationBar: const CupertinoNavigationBar(
        middle: Text('Sign in'),
        backgroundColor: BrandColors.navBarBackground,
      ),
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(top: 8),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      SizedBox(
                        height: 40,
                        child: Image.asset('assets/CAMPUSLINK-Photoroom.png', fit: BoxFit.contain),
                      ),
                      const SizedBox(width: 8),
                      const CampusLinkHeading(fontSize: 28, letterSpacing: -0.4),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text('Use your UTHM email to sign in', style: TextStyle(color: CupertinoColors.secondaryLabel)),
                ],
              ),
            ),
            CupertinoFormSection.insetGrouped(
              backgroundColor: bg,
              header: const Text('Your account'),
              children: [
                CupertinoTextFormFieldRow(
                  controller: _emailCtrl,
                  placeholder: 'name@uthm.edu.my',
                  prefix: const Text('Email'),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                ),
                CupertinoFormRow(
                  prefix: const Text('Password'),
                  child: Row(
                    children: [
                      Expanded(
                        child: CupertinoTextField(
                          controller: _pwCtrl,
                          placeholder: 'Password',
                          obscureText: _secure,
                          textInputAction: TextInputAction.done,
                        ),
                      ),
                      CupertinoButton(
                        padding: EdgeInsets.zero,
                        onPressed: () => setState(() => _secure = !_secure),
                        child: Icon(_secure ? CupertinoIcons.eye_solid : CupertinoIcons.eye_slash_fill, size: 18),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: SizedBox(
                width: double.infinity,
                child: CupertinoButton(
                  color: BrandColors.primary,
                  borderRadius: BorderRadius.circular(12),
                  onPressed: _submitting ? null : _login,
                  child: _submitting
                      ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                      : const Text('Sign in', style: TextStyle(color: CupertinoColors.white)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
              child: SizedBox(
                width: double.infinity,
                child: CupertinoButton(
                  color: CupertinoColors.systemGrey5,
                  borderRadius: BorderRadius.circular(12),
                  onPressed: _submitting ? null : _loginAdmin,
                  child: _submitting
                      ? const CupertinoActivityIndicator()
                      : const Text(
                          'Quick admin login',
                          style: TextStyle(color: BrandColors.primary, fontWeight: FontWeight.w600),
                        ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text("New user?", style: TextStyle(color: CupertinoColors.secondaryLabel)),
                  CupertinoButton(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    onPressed: () {
                      Navigator.of(context).push(CupertinoPageRoute(builder: (_) => const RegisterPage()));
                    },
                    child: const Text('Create account'),
                  )
                ],
              ),
            )
          ],
        ),
      ),
    );
  }
}
