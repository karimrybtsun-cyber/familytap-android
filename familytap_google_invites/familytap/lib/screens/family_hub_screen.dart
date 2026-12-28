import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/family_repository.dart';
import '../services/firebase_bootstrap.dart';
import '../services/google_auth_service.dart';
import '../services/invite_link.dart';
import '../services/task_store.dart';

class FamilyHubScreen extends StatefulWidget {
  const FamilyHubScreen({super.key, required this.store});
  final TaskStore store;

  @override
  State<FamilyHubScreen> createState() => _FamilyHubScreenState();
}

class _FamilyHubScreenState extends State<FamilyHubScreen> {
  late final _auth = GoogleAuthService();
  late final _families = FamilyRepository();
  final _appLinks = AppLinks();
  StreamSubscription<Uri>? _linkSubscription;
  bool _busy = false;
  String? _pendingInvite;

  @override
  void initState() {
    super.initState();
    if (FirebaseBootstrap.isInitialized) {
      _listenForLinks();
    }
  }

  Future<void> _listenForLinks() async {
    try {
      final initial = await _appLinks.getInitialLink();
      if (initial != null) _handleUri(initial);
      _linkSubscription = _appLinks.uriLinkStream.listen(_handleUri);
    } catch (error) {
      debugPrint('Invite link handling failed: $error');
    }
  }

  void _handleUri(Uri uri) {
    final code = inviteCodeFromUri(uri);
    if (code == null) return;
    setState(() => _pendingInvite = code);
    if (_auth.currentUser != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _join(code));
    }
  }

  @override
  void dispose() {
    _linkSubscription?.cancel();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_friendlyError(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _friendlyError(Object error) {
    if (error is FirebaseAuthException) {
      if (error.code == 'account-exists-with-different-credential') {
        return 'Этот адрес уже зарегистрирован другим способом.';
      }
      return error.message ?? 'Ошибка авторизации (${error.code}).';
    }
    return error.toString().replaceFirst('Bad state: ', '');
  }

  Future<void> _signIn() => _run(() async {
    await _auth.signIn();
    if (widget.store.activeFamilyId != null) {
      await widget.store.selectFamily(widget.store.activeFamilyId);
    }
    if (_pendingInvite != null) await _join(_pendingInvite!, fromRun: true);
  });

  Future<void> _join(String code, {bool fromRun = false}) async {
    Future<void> action() async {
      await _families.joinWithInvite(code, memberName: _auth.currentUser?.displayName ?? 'Участник');
      if (mounted) {
        setState(() => _pendingInvite = null);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Вы вступили в семейную группу.')));
      }
    }
    if (fromRun) {
      await action();
    } else {
      await _run(action);
    }
  }

  Future<void> _createFamily() async {
    final controller = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Новая семья'),
        content: TextField(controller: controller, autofocus: true, decoration: const InputDecoration(labelText: 'Название семьи')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Отмена')),
          FilledButton(onPressed: () => Navigator.pop(context, controller.text.trim()), child: const Text('Создать')),
        ],
      ),
    );
    controller.dispose();
    if (name == null || name.trim().isEmpty) return;
    await _run(() async {
      await _families.createFamily(name: name, memberName: _auth.currentUser?.displayName ?? 'Организатор');
    });
  }

  Future<void> _createInvite(String familyId) async {
    await _run(() async {
      final code = await _families.createInvite(familyId);
      final link = 'https://familytap-75685.web.app/join/$code';
      await Clipboard.setData(ClipboardData(text: link));
      if (mounted) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Ссылка скопирована'),
            content: SelectableText('$link\n\nСсылка действует 24 часа и используется один раз. Откройте её на телефоне с FamilyTap или отправьте участнику семьи.'),
            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Готово'))],
          ),
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!FirebaseBootstrap.isInitialized) {
      return const Center(child: Padding(
        padding: EdgeInsets.all(24),
        child: Text('Firebase пока не настроен. Проверьте google-services.json и подключение Android-приложения.'),
      ));
    }
    return StreamBuilder<User?>(
      stream: _auth.authStateChanges(),
      initialData: _auth.currentUser,
      builder: (context, authSnapshot) {
        final user = authSnapshot.data;
        if (user == null) return _signedOutView();
        return _signedInView(user);
      },
    );
  }

  Widget _signedOutView() => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      const Text('Семья', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
      const SizedBox(height: 8),
      const Text('Войдите через Google, чтобы создать семейную группу или принять приглашение. SMS и номер телефона не нужны.'),
      if (_pendingInvite != null) ...[
        const SizedBox(height: 16),
        Card(child: ListTile(leading: const Icon(Icons.link), title: const Text('Приглашение получено'), subtitle: Text('Код: $_pendingInvite'))),
      ],
      const SizedBox(height: 18),
      FilledButton.icon(
        onPressed: _busy ? null : _signIn,
        icon: const Icon(Icons.login),
        label: Text(_busy ? 'Выполняется вход…' : 'Войти через Google'),
      ),
      if (_busy) const LinearProgressIndicator(),
    ],
  );

  Widget _signedInView(User user) => ListView(
    padding: const EdgeInsets.all(20),
    children: [
      Row(children: [
        CircleAvatar(backgroundImage: user.photoURL == null ? null : NetworkImage(user.photoURL!), child: user.photoURL == null ? const Icon(Icons.person) : null),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(user.displayName ?? 'Пользователь', style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(user.email ?? '', style: Theme.of(context).textTheme.bodySmall),
        ])),
        IconButton(tooltip: 'Выйти', onPressed: _busy ? null : () => _run(_auth.signOut), icon: const Icon(Icons.logout)),
      ]),
      const SizedBox(height: 22),
      const Text('Ваши семьи', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800)),
      const SizedBox(height: 12),
      StreamBuilder<List<FamilySummary>>(
        stream: _families.watchMyFamilies(),
        builder: (context, snapshot) {
          if (snapshot.hasError) return Text('Не удалось загрузить семьи: ${_friendlyError(snapshot.error!)}');
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          if (snapshot.data!.isEmpty) return const Text('Пока нет семей. Создайте свою или откройте приглашение.');
          return Column(children: snapshot.data!.map((family) => Card(
            child: ListTile(
              leading: const Icon(Icons.family_restroom),
              title: Text(family.name),
              subtitle: Text('${family.role == 'owner' ? 'Администратор' : 'Участник'} · ${widget.store.activeFamilyId == family.id ? 'Задачи этой семьи подключены' : 'Нажмите, чтобы открыть задачи семьи'}'),
              onTap: _busy ? null : () => _run(() => widget.store.selectFamily(family.id)),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if (widget.store.activeFamilyId == family.id) const Icon(Icons.check_circle, color: Colors.green),
                IconButton(
                  tooltip: 'Пригласить участника',
                  onPressed: _busy ? null : () => _createInvite(family.id),
                  icon: const Icon(Icons.person_add_alt_1),
                ),
              ]),
            ),
          )).toList());
        },
      ),
      const SizedBox(height: 8),
      if (widget.store.activeFamilyId != null) TextButton.icon(onPressed: _busy ? null : () => _run(() => widget.store.selectFamily(null)), icon: const Icon(Icons.link_off), label: const Text('Отключить общие задачи')),
      const SizedBox(height: 14),
      OutlinedButton.icon(onPressed: _busy ? null : _createFamily, icon: const Icon(Icons.add), label: const Text('Создать семью')),
      if (_pendingInvite != null) ...[
        const SizedBox(height: 12),
        FilledButton.icon(onPressed: _busy ? null : () => _join(_pendingInvite!), icon: const Icon(Icons.group_add), label: const Text('Принять приглашение')),
      ],
      if (_busy) const LinearProgressIndicator(),
    ],
  );
}
