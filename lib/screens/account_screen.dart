import 'package:material_ui/material_ui.dart';

import '../services/recipe_api.dart';
import '../widgets/panda_chrome.dart';

Future<bool> ensureRecipeLogin(BuildContext context, RecipeApi api) async {
  if (api.loggedIn) return true;
  await Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => AccountScreen(api: api)));
  return api.loggedIn;
}

class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.api});
  final RecipeApi api;
  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen> {
  final _form = GlobalKey<FormState>();
  final _username = TextEditingController(),
      _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _submit() async {
    final loggingOut = widget.api.loggedIn;
    if (!loggingOut && !_form.currentState!.validate()) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (loggingOut) {
        await widget.api.logout();
      } else {
        await widget.api.login(_username.text, _password.text);
      }
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Akun PandaCrumbs')),
    body: PandaPageBackdrop(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: ListView(
            shrinkWrap: true,
            padding: const EdgeInsets.all(24),
            children: [
              const PandaPageHeading(title: 'Selamat datang'),
              if (widget.api.loggedIn)
                Text(
                  'Masuk sebagai ${widget.api.username ?? 'pengguna PandaCrumbs'}.',
                )
              else
                Form(
                  key: _form,
                  child: Column(
                    children: [
                      const Text(
                        'Gunakan akun yang sama dengan website PandaCrumbs. Resep tetap dapat dibaca tanpa login.',
                      ),
                      const SizedBox(height: 24),
                      TextFormField(
                        controller: _username,
                        enabled: !_busy,
                        autofillHints: const [AutofillHints.username],
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(
                          labelText: 'Username',
                          border: OutlineInputBorder(),
                        ),
                        validator: (s) => s == null || s.trim().isEmpty
                            ? 'Wajib diisi.'
                            : null,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        enabled: !_busy,
                        obscureText: true,
                        autofillHints: const [AutofillHints.password],
                        onFieldSubmitted: (_) {
                          if (!_busy) _submit();
                        },
                        decoration: const InputDecoration(
                          labelText: 'Password',
                          border: OutlineInputBorder(),
                        ),
                        validator: (s) =>
                            s == null || s.isEmpty ? 'Wajib diisi.' : null,
                      ),
                    ],
                  ),
                ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(
                  _busy
                      ? 'Memproses…'
                      : widget.api.loggedIn
                      ? 'Keluar'
                      : 'Masuk',
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
