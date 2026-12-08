import 'package:flutter/material.dart';

import '../services/recipe_api.dart';
import '../theme/panda_theme.dart';

Future<bool> ensureRecipeLogin(BuildContext context, RecipeApi api) async {
  if (api.loggedIn) return true;
  await Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => AccountScreen(api: api)));
  return api.loggedIn;
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({
    super.key,
    required this.api,
    this.initialLogin = false,
    this.message,
  });

  final RecipeApi api;
  final bool initialLogin;
  final String? message;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  static const _green = Color(0xFF3D5337);
  static const _border = Color(0xFFCDD5BE);
  static const _textMuted = Color(0xFF59634F);

  final _form = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  bool _registering = false;
  bool _busy = false;
  bool _hidePassword = true;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _error = widget.message;
  }

  void _changeMode({required bool registering, String? notice}) {
    final username = _username.text.trim();
    _form.currentState?.reset();
    _username.text = username;
    _password.clear();
    _confirmation.clear();
    setState(() {
      _registering = registering;
      _hidePassword = true;
      _error = null;
      _notice = notice;
    });
  }

  Future<void> _submit() async {
    if (_busy) return;
    final loggingOut = widget.api.loggedIn;
    if (!loggingOut && !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      if (_registering) {
        await widget.api.register(
          _username.text,
          _password.text,
          _confirmation.text,
        );
        if (mounted) {
          _changeMode(
            registering: false,
            notice: 'Akun berhasil dibuat. Masuk dengan kata sandimu.',
          );
        }
        return;
      }
      if (loggingOut) {
        await widget.api.logout();
      } else {
        await widget.api.login(_username.text, _password.text);
      }
      if (mounted && !widget.initialLogin) Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    _confirmation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final loggedIn = widget.api.loggedIn;
    final action = loggedIn ? 'Keluar' : (_registering ? 'Daftar' : 'Masuk');

    return Scaffold(
      backgroundColor: const Color(0xFFF6F2E8),
      appBar: widget.initialLogin
          ? null
          : AppBar(title: const Text('Akun PandaCrumbs')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              shrinkWrap: true,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
              children: [
                if (!loggedIn) ...[
                  const _AccountBanner(),
                  const SizedBox(height: 18),
                ],
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: PandaColors.paper,
                    borderRadius: BorderRadius.circular(25),
                    border: Border.all(color: _border),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x0B233323),
                        blurRadius: 14,
                        offset: Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        loggedIn
                            ? 'Profil akun'
                            : (_registering ? 'Buat akun' : 'Masuk'),
                        style: const TextStyle(
                          fontFamily: 'Gloock',
                          fontSize: 29,
                          height: 1.15,
                          color: PandaColors.ink,
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        loggedIn
                            ? 'Masuk sebagai ${widget.api.username ?? 'pengguna PandaCrumbs'}.'
                            : _registering
                            ? 'Buat akun untuk menyimpan catatanmu.'
                            : 'Buka catatan dapurmu dan fitur lainnya.',
                        style: const TextStyle(color: _textMuted, fontSize: 14),
                      ),
                      if (!loggedIn) ...[
                        const SizedBox(height: 20),
                        _accountForm(),
                      ],
                      if (_error != null || _notice != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 14),
                          child: Semantics(
                            liveRegion: true,
                            child: Text(
                              _error ?? _notice!,
                              style: TextStyle(
                                color: _error != null
                                    ? Theme.of(context).colorScheme.error
                                    : _green,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 20),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: _green,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 49),
                          shape: const StadiumBorder(),
                        ),
                        child: Text(_busy ? 'Memproses…' : action),
                      ),
                      if (!loggedIn)
                        Wrap(
                          alignment: WrapAlignment.center,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              _registering
                                  ? 'Sudah punya akun?'
                                  : 'Belum punya akun?',
                              style: const TextStyle(color: _textMuted),
                            ),
                            TextButton(
                              onPressed: _busy
                                  ? null
                                  : () =>
                                        _changeMode(registering: !_registering),
                              style: TextButton.styleFrom(
                                foregroundColor: _green,
                              ),
                              child: Text(
                                _registering
                                    ? 'Kembali ke Masuk'
                                    : 'Daftar akun',
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _accountForm() => AutofillGroup(
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _field(
            label: 'Nama pengguna',
            controller: _username,
            hints: const [AutofillHints.username],
            validator: (value) {
              final username = value?.trim() ?? '';
              if (username.isEmpty) return 'Nama pengguna wajib diisi.';
              if (_registering &&
                  (username.length > 150 || RegExp(r'\s').hasMatch(username))) {
                return 'Maksimal 150 karakter dan tanpa spasi.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          _field(
            label: 'Kata sandi',
            controller: _password,
            hints: [
              _registering ? AutofillHints.newPassword : AutofillHints.password,
            ],
            secret: true,
            last: !_registering,
            validator: (value) {
              if (value == null || value.isEmpty)
                return 'Kata sandi wajib diisi.';
              if (_registering && value.length < 8)
                return 'Gunakan minimal 8 karakter.';
              return null;
            },
          ),
          if (_registering) ...[
            const SizedBox(height: 12),
            _field(
              label: 'Ulangi kata sandi',
              controller: _confirmation,
              hints: const [AutofillHints.newPassword],
              secret: true,
              last: true,
              validator: (value) => value == _password.text
                  ? null
                  : 'Kedua kata sandi harus sama.',
            ),
          ],
        ],
      ),
    ),
  );

  Widget _field({
    required String label,
    required TextEditingController controller,
    required List<String> hints,
    required FormFieldValidator<String> validator,
    bool secret = false,
    bool last = false,
  }) {
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(13),
      borderSide: const BorderSide(color: _border),
    );
    return TextFormField(
      controller: controller,
      autofillHints: hints,
      enabled: !_busy,
      obscureText: secret && _hidePassword,
      autocorrect: false,
      enableSuggestions: !secret,
      textInputAction: last ? TextInputAction.done : TextInputAction.next,
      onFieldSubmitted: last ? (_) => _submit() : null,
      validator: validator,
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(color: _textMuted),
        filled: true,
        fillColor: PandaColors.sagePale,
        border: border,
        enabledBorder: border,
        focusedBorder: border.copyWith(
          borderSide: const BorderSide(color: _green, width: 2),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 14,
        ),
        suffixIcon: secret && controller == _password
            ? IconButton(
                tooltip: _hidePassword
                    ? 'Tampilkan kata sandi'
                    : 'Sembunyikan kata sandi',
                onPressed: () => setState(() => _hidePassword = !_hidePassword),
                icon: Icon(
                  _hidePassword
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                ),
              )
            : null,
      ),
    );
  }
}

class _AccountBanner extends StatelessWidget {
  const _AccountBanner();

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(25),
    child: DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFE4EDDA), Color(0xFFF6D7BB)],
        ),
      ),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Positioned(
            right: 17,
            bottom: 23,
            child: Opacity(
              opacity: 0.08,
              child: Image.asset(
                'assets/images/panda_logo.png',
                width: 96,
                excludeFromSemantics: true,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 23),
            child: Column(
              children: [
                Image.asset(
                  'assets/images/panda_logo.png',
                  width: 72,
                  height: 72,
                  excludeFromSemantics: true,
                ),
                const SizedBox(height: 10),
                const Text(
                  'PandaCrumbs',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Gloock',
                    fontSize: 32,
                    color: Color(0xFF233D2F),
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'Kurangi makanan terbuang, mulai dari dapurmu.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.4,
                    color: Color(0xFF344C3C),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
