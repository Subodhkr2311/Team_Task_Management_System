import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/common.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isLogin = true;
  final _formKey = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _name = TextEditingController();
  bool _busy = false;
  bool _googleBusy = false;
  bool _obscure = true;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _name.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    final auth = context.read<AuthProvider>();
    try {
      if (_isLogin) {
        await auth.service.signIn(_email.text, _password.text);
      } else {
        await auth.service.signUp(_email.text, _password.text, _name.text);
      }
    } catch (e) {
      if (mounted) showAppSnack(context, auth.service.prettyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _signInWithGoogle() async {
    setState(() => _googleBusy = true);
    final auth = context.read<AuthProvider>();
    try {
      await auth.service.signInWithGoogle();
    } catch (e) {
      if (mounted) showAppSnack(context, auth.service.prettyError(e), isError: true);
    } finally {
      if (mounted) setState(() => _googleBusy = false);
    }
  }

  Future<void> _resetPassword() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      showAppSnack(context, 'Enter your email first', isError: true);
      return;
    }
    final auth = context.read<AuthProvider>();
    try {
      await auth.service.sendPasswordReset(email);
      if (mounted) showAppSnack(context, 'Password reset email sent.');
    } catch (e) {
      if (mounted) showAppSnack(context, auth.service.prettyError(e), isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(-0.4, -0.5),
            radius: 1.4,
            colors: [
              Color(0xFFFBF5EA),
              Color(0xFFF7F8FA),
            ],
            stops: [0.0, 1.0],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Container(
                  padding: const EdgeInsets.all(36),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: AppColors.border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0A000000),
                        blurRadius: 30,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    alignment: Alignment.topCenter,
                    child: _formCard(context, t),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _formCard(BuildContext context, TextTheme t) {
    return Form(
      key: _formKey,
      child: Column(
        key: ValueKey(_isLogin),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(Icons.workspaces_outline, color: Colors.white, size: 20),
              ),
              const SizedBox(width: 12),
              Text(
                'Tasklane',
                style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700, letterSpacing: -0.4),
              ),
            ],
          ),
          const SizedBox(height: 28),
          Text(
            _isLogin ? 'Welcome back' : 'Create your account',
            style: t.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _isLogin
                ? 'Sign in to manage your team and tasks.'
                : 'Get started in seconds — no credit card required.',
            style: t.bodyMedium?.copyWith(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 24),
          if (!_isLogin) ...[
            TextFormField(
              controller: _name,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Display name',
                prefixIcon: Icon(Icons.person_outline),
              ),
              validator: (v) {
                if (!_isLogin && (v == null || v.trim().length < 2)) {
                  return 'Enter your name (2+ characters)';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
          ],
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.alternate_email),
            ),
            validator: (v) {
              final value = (v ?? '').trim();
              if (value.isEmpty) return 'Enter your email';
              if (!value.contains('@') || !value.contains('.')) {
                return 'Enter a valid email';
              }
              return null;
            },
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: _password,
            obscureText: _obscure,
            textInputAction: TextInputAction.done,
            onFieldSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: 'Password',
              prefixIcon: const Icon(Icons.lock_outline),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                  size: 20,
                ),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
            validator: (v) {
              if (v == null || v.length < 6) return 'At least 6 characters';
              return null;
            },
          ),
          if (_isLogin)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _busy ? null : _resetPassword,
                child: const Text('Forgot password?'),
              ),
            ),
          const SizedBox(height: 12),
          SizedBox(
            height: 52,
            child: ElevatedButton(
              onPressed: (_busy || _googleBusy) ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2.4, color: Colors.white),
                    )
                  : Text(_isLogin ? 'Sign in' : 'Create account'),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Expanded(child: Divider(color: AppColors.border)),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Text(
                  'or continue with',
                  style: t.bodySmall?.copyWith(color: AppColors.textMuted),
                ),
              ),
              const Expanded(child: Divider(color: AppColors.border)),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 52,
            child: OutlinedButton.icon(
              onPressed: (_busy || _googleBusy) ? null : _signInWithGoogle,
              icon: _googleBusy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const _GoogleGlyph(),
              label: const Text(
                'Continue with Google',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.textPrimary,
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.borderStrong),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Center(
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  _isLogin ? "Don't have an account?" : 'Already have an account?',
                  style: t.bodyMedium?.copyWith(color: AppColors.textSecondary),
                ),
                TextButton(
                  onPressed: _busy
                      ? null
                      : () => setState(() {
                            _isLogin = !_isLogin;
                            _formKey.currentState?.reset();
                          }),
                  child: Text(_isLogin ? 'Sign up' : 'Sign in'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Authentic Google "G" logo.
/// Four colored arcs (red top, yellow right, green bottom, blue left)
/// plus a horizontal blue bar that's the cross-stroke of the G.
class _GoogleGlyph extends StatelessWidget {
  const _GoogleGlyph();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 22,
      height: 22,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  static const _blue = Color(0xFF4285F4);
  static const _green = Color(0xFF34A853);
  static const _yellow = Color(0xFFFBBC05);
  static const _red = Color(0xFFEA4335);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;
    final outerR = math.min(w, h) / 2;
    final strokeWidth = outerR * 0.32;
    final radius = outerR - strokeWidth / 2;

    final rect = Rect.fromCircle(center: Offset(cx, cy), radius: radius);

    Paint stroke(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;

    // Convert degrees → radians, with 0° at 3-o'clock (Flutter default)
    double deg(double d) => d * math.pi / 180;

    // Red: top arc (from ~205° going clockwise to ~310°) — i.e., top-left to top-right
    canvas.drawArc(rect, deg(-130), deg(85), false, stroke(_red));
    // Yellow: top-right to bottom-right
    canvas.drawArc(rect, deg(-45), deg(85), false, stroke(_yellow));
    // Green: bottom-right to lower (~70° sweep, ending where blue starts)
    canvas.drawArc(rect, deg(40), deg(50), false, stroke(_green));
    // Blue: from ~90° (bottom) sweeping back up the left side
    canvas.drawArc(rect, deg(90), deg(140), false, stroke(_blue));

    // Blue horizontal bar — the G's cross-stroke
    final barTop = cy - strokeWidth / 2;
    final barLeft = cx;
    final barRight = cx + radius + strokeWidth / 2;
    canvas.drawRect(
      Rect.fromLTRB(barLeft, barTop, barRight, barTop + strokeWidth),
      Paint()..color = _blue,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
