import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../api/api.dart';
import '../session/session.dart';
import '../widgets/common.dart';
import '../widgets/language_sheet.dart';
import '../widgets/sama_logo.dart';
import 'commun.dart';

/// Première page après le choix de la langue : créer un compte ou se connecter.
class ConnexionEcran extends ConsumerStatefulWidget {
  const ConnexionEcran({super.key});

  @override
  ConsumerState<ConnexionEcran> createState() => _ConnexionEcranState();
}

class _ConnexionEcranState extends ConsumerState<ConnexionEcran> {
  final _form = GlobalKey<FormState>();
  final _nom = TextEditingController();
  final _telephone = TextEditingController();
  final _motDePasse = TextEditingController();
  bool _inscription = false;
  bool _cache = true;
  bool _enCours = false;
  Panne? _panne;

  @override
  void dispose() {
    _nom.dispose();
    _telephone.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  static String _numero(String s) =>
      chiffresLatins(s).replaceAll(RegExp(r'[\s.\-]'), '');

  Future<void> _valider() async {
    if (_enCours || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _enCours = true;
      _panne = null;
    });
    final s = ref.read(sessionProvider.notifier);
    final tel = _numero(_telephone.text);
    try {
      // En cas de succès, le routeur quitte cette page tout seul.
      _inscription
          ? await s.inscrire(_nom.text.trim(), tel, _motDePasse.text)
          : await s.connecter(tel, _motDePasse.text);
    } on Object catch (e) {
      if (mounted) setState(() => _panne = panneDe(e));
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  void _changer() => setState(() {
    _inscription = !_inscription;
    _panne = null;
  });

  @override
  Widget build(BuildContext context) {
    final t = trOf(ref);
    InputDecoration champ(String cle, IconData icone) => InputDecoration(
      labelText: t(cle),
      counterText: '',
      errorMaxLines: 3,
      prefixIcon: Icon(icone),
      filled: true,
      fillColor: const Color(0xED081E13),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
    );

    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Flexible(child: SamaLogo(height: 34)),
                    Flexible(
                      child: TextButton.icon(
                        style: TextButton.styleFrom(
                          backgroundColor: const Color(0xbb041009),
                        ),
                        label: Text(t('change_language')),
                        onPressed: () => showLanguageSheet(context, ref),
                        icon: const Icon(Icons.translate),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 88),
                SamaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          t(_inscription ? 'creer_compte' : 'se_connecter'),
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                      const SizedBox(height: 16),

                      if (ref.watch(sessionExpireeProvider) &&
                          _panne == null) ...[
                        Avis(t('session_finie'), icone: Icons.lock_clock),
                        const SizedBox(height: 16),
                      ],
                      if (_inscription) ...[
                        TextFormField(
                          key: const Key('nom'),
                          controller: _nom,
                          maxLength: 100,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.name],
                          decoration: champ('nom', Icons.person_outline),
                          validator: (v) =>
                              (v ?? '').trim().isEmpty ? t('nom_vide') : null,
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        key: const Key('telephone'),
                        controller: _telephone,
                        keyboardType: TextInputType.phone,
                        // Un numéro se lit de gauche à droite, même en arabe.
                        textDirection: TextDirection.ltr,
                        textInputAction: TextInputAction.next,
                        autofillHints: const [AutofillHints.telephoneNumber],
                        decoration: champ('telephone', Icons.phone_outlined),
                        validator: (v) =>
                            RegExp(r'^\+?[0-9]{9,15}$')
                                .hasMatch(_numero(v ?? ''))
                            ? null
                            : t('tel_faux'),
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        key: const Key('motDePasse'),
                        controller: _motDePasse,
                        obscureText: _cache,
                        maxLength: 100,
                        autofillHints: [
                          _inscription
                              ? AutofillHints.newPassword
                              : AutofillHints.password,
                        ],
                        onFieldSubmitted: (_) => _valider(),
                        decoration: champ('mot_de_passe', Icons.lock_outline)
                            .copyWith(
                              helperText: _inscription ? t('mdp_aide') : null,
                              suffixIcon: IconButton(
                                tooltip: t(_cache ? 'mdp_voir' : 'mdp_cacher'),
                                onPressed: () =>
                                    setState(() => _cache = !_cache),
                                icon: Icon(
                                  _cache
                                      ? Icons.visibility
                                      : Icons.visibility_off,
                                ),
                              ),
                            ),
                        validator: (v) =>
                            (v ?? '').length < 6 ? t('mdp_court') : null,
                      ),
                      const SizedBox(height: 20),
                      if (_panne != null) ...[
                        Avis(
                          t('err_${_panne!.name}'),
                          icone: Icons.error_outline,
                          alerte: true,
                        ),
                        const SizedBox(height: 16),
                      ],
                      FilledButton.icon(
                        key: const Key('valider'),
                        onPressed: _enCours ? null : _valider,
                        icon: _enCours
                            ? const SizedBox.square(
                                dimension: 22,
                                child: CircularProgressIndicator(
                                  strokeWidth: 3,
                                ),
                              )
                            : Icon(
                                _inscription ? Icons.person_add : Icons.login,
                              ),
                        label: Text(
                          t(
                            _enCours
                                ? 'attente'
                                : _inscription
                                ? 'creer_compte'
                                : 'se_connecter',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        key: const Key('changer'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(56),
                          shape: const StadiumBorder(),
                        ),
                        onPressed: _enCours ? null : _changer,
                        child: Text(
                          t(_inscription ? 'deja_compte' : 'pas_de_compte'),
                          style: const TextStyle(fontSize: 16),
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
    );
  }
}
