import 'package:flutter/cupertino.dart';
import '../../theme/brand.dart';
import '../../services/auth_service.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _pwCtrl = TextEditingController();
  final _pw2Ctrl = TextEditingController();
  bool _secure = true;
  bool _submitting = false;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _pwCtrl.dispose();
    _pw2Ctrl.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (_submitting) return;
    final email = _emailCtrl.text.trim();
    final phone = _phoneCtrl.text.trim();
    final pw = _pwCtrl.text;
    final pw2 = _pw2Ctrl.text;
    if (email.isEmpty || pw.isEmpty || pw2.isEmpty) {
      await _alert('Missing information', 'Please enter your UTHM email, phone number, and choose a password.');
      return;
    }
    if (pw != pw2) {
      await _alert('Passwords do not match', 'Please re-enter your password.');
      return;
    }
    // Basic phone sanity (allow + and digits, length >= 9)
    final phoneOk = RegExp(r'^[+0-9]{9,}$').hasMatch(phone);
    if (!phoneOk) {
      await _alert('Invalid phone', 'Please enter a valid phone number (use +60… if possible).');
      return;
    }
    setState(() => _submitting = true);
    try {
      await AuthService.instance.register(email: email, password: pw, phone: phone);
      if (mounted) Navigator.of(context).pop();
    } on AuthException catch (e) {
      await _alert('Cannot create account', e.message);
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
        middle: Text('Create account'),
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
                children: const [
                  Text('Welcome to CampusLink', style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700)),
                  SizedBox(height: 8),
                  Text('Use your UTHM email (…@uthm.edu.my). Your account will be saved on this device for now.',
                      style: TextStyle(color: CupertinoColors.secondaryLabel)),
                ],
              ),
            ),
            CupertinoFormSection.insetGrouped(
              backgroundColor: bg,
              header: const Text('New user'),
              children: [
                CupertinoTextFormFieldRow(
                  controller: _emailCtrl,
                  placeholder: 'name@uthm.edu.my',
                  prefix: const Text('Email'),
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                ),
                CupertinoTextFormFieldRow(
                  controller: _phoneCtrl,
                  placeholder: '+60…',
                  prefix: const Text('Phone'),
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                ),
                CupertinoFormRow(
                  prefix: const Text('Password'),
                  child: Row(
                    children: [
                      Expanded(
                        child: CupertinoTextField(
                          controller: _pwCtrl,
                          placeholder: 'Password (min 6 characters)',
                          obscureText: _secure,
                          textInputAction: TextInputAction.next,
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
                CupertinoFormRow(
                  prefix: const Text('Confirm'),
                  child: CupertinoTextField(
                    controller: _pw2Ctrl,
                    placeholder: 'Confirm password',
                    obscureText: _secure,
                    textInputAction: TextInputAction.done,
                    onEditingComplete: _register,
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
                  onPressed: _submitting ? null : _register,
                  child: _submitting
                      ? const CupertinoActivityIndicator(color: CupertinoColors.white)
                      : const Text('Create account', style: TextStyle(color: CupertinoColors.white)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
