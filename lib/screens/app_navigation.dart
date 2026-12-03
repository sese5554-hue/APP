import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/ingredient.dart';
import '../models/recipe.dart';
import '../services/api_service.dart';
import '../services/auth_service.dart';
import 'home_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AuthService.instance,
      builder: (context, _) => AuthService.instance.isSignedIn
          ? const MainNavigationScreen()
          : const AuthScreen(),
    );
  }
}

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSignUp = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate() || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (_isSignUp) {
        await AuthService.instance.signUp(
          email: _emailController.text,
          nickname: _nameController.text,
          password: _passwordController.text,
        );
      } else {
        await AuthService.instance.login(
          email: _emailController.text,
          password: _passwordController.text,
        );
      }
    } catch (error) {
      if (mounted) setState(() => _error = _messageFor(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String _messageFor(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['error'] is String) {
        return data['error'] as String;
      }
      return error.message ?? '서버에 연결할 수 없습니다.';
    }
    return error.toString();
  }

  @override
  Widget build(BuildContext context) {
    final title = _isSignUp ? '회원가입' : '로그인';
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 430),
          child: ListView(
            padding: const EdgeInsets.all(24),
            shrinkWrap: true,
            children: [
              const CircleAvatar(
                radius: 30,
                backgroundColor: Color(0xFF285B43),
                foregroundColor: Color(0xFFF3ECCF),
                child: Icon(Icons.spa_outlined, size: 30),
              ),
              const SizedBox(height: 20),
              const Text(
                'CLEAN PLATE TODAY',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Color(0xFF7D897A),
                  fontSize: 11,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(title,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800)),
              const SizedBox(height: 24),
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('로그인')),
                  ButtonSegment(value: true, label: Text('회원가입')),
                ],
                selected: {_isSignUp},
                onSelectionChanged: (values) => setState(() {
                  _isSignUp = values.first;
                  _error = null;
                }),
              ),
              const SizedBox(height: 20),
              Form(
                key: _formKey,
                child: Column(
                  children: [
                    if (_isSignUp) ...[
                      TextFormField(
                        controller: _nameController,
                        textInputAction: TextInputAction.next,
                        decoration: const InputDecoration(labelText: '이름'),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                                ? '이름을 입력해 주세요.'
                                : null,
                      ),
                      const SizedBox(height: 14),
                    ],
                    TextFormField(
                      controller: _emailController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(labelText: '이메일'),
                      validator: (value) =>
                          value == null || !value.contains('@')
                              ? '이메일을 확인해 주세요.'
                              : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _passwordController,
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      onFieldSubmitted: (_) => _submit(),
                      decoration:
                          const InputDecoration(labelText: '비밀번호 (8자 이상)'),
                      validator: (value) => value == null || value.length < 8
                          ? '비밀번호를 8자 이상 입력해 주세요.'
                          : null,
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 12),
                      Text(_error!, style: const TextStyle(color: Colors.red)),
                    ],
                    const SizedBox(height: 22),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton(
                        onPressed: _busy ? null : _submit,
                        child: _busy
                            ? const SizedBox.square(
                                dimension: 20,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : Text(title),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  int _index = 0;
  late final List<Widget> _pages = [
    const HomeScreen(),
    const RecipesScreen(),
    const ExpiringScreen(),
    const HistoryScreen(),
    const ProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (index) => setState(() {
          _index = index;
          if (index == 1) _pages[index] = RecipesScreen(key: UniqueKey());
          if (index == 2) _pages[index] = ExpiringScreen(key: UniqueKey());
          if (index == 3) _pages[index] = HistoryScreen(key: UniqueKey());
        }),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.kitchen_outlined), label: '식재료'),
          NavigationDestination(
              icon: Icon(Icons.restaurant_menu), label: '레시피'),
          NavigationDestination(icon: Icon(Icons.schedule), label: '임박'),
          NavigationDestination(
              icon: Icon(Icons.history), label: '\uAE30\uB85D'),
          NavigationDestination(
              icon: Icon(Icons.person_outline), label: '내 정보'),
        ],
      ),
    );
  }
}

class RecipesScreen extends StatefulWidget {
  const RecipesScreen({super.key});

  @override
  State<RecipesScreen> createState() => _RecipesScreenState();
}

class _RecipesScreenState extends State<RecipesScreen> {
  late Future<List<Ingredient>> _items;

  @override
  void initState() {
    super.initState();
    _items = ApiService.instance.getAllIngredients();
  }

  Future<void> _showRecipes(Ingredient item) async {
    try {
      final recipes = await ApiService.instance.recommendRecipes(item.name);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (_) => FractionallySizedBox(
          heightFactor: 0.82,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(item.name,
                  style: const TextStyle(
                      fontSize: 22, fontWeight: FontWeight.bold)),
              const SizedBox(height: 16),
              for (final recipe in recipes) _recipeCard(recipe),
            ],
          ),
        ),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('레시피를 불러오지 못했습니다: $error')),
        );
      }
    }
  }

  Widget _recipeCard(Recipe recipe) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(recipe.title,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(recipe.ingredients),
              const SizedBox(height: 10),
              Text(recipe.instructions),
            ],
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('레시피')),
        body: FutureBuilder<List<Ingredient>>(
          future: _items,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('식재료를 불러오지 못했습니다.'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.data!.isEmpty) {
              return const Center(child: Text('먼저 식재료를 등록해 주세요.'));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: snapshot.data!.length,
              itemBuilder: (context, index) {
                final item = snapshot.data![index];
                return Card(
                  child: ListTile(
                    title: Text(item.name),
                    subtitle: Text(
                        '유통기한 ${item.expireDate.toString().substring(0, 10)}'),
                    trailing: IconButton(
                      tooltip: '레시피 추천',
                      icon: const Icon(Icons.restaurant_menu),
                      onPressed: () => _showRecipes(item),
                    ),
                  ),
                );
              },
            );
          },
        ),
      );
}

class ExpiringScreen extends StatefulWidget {
  const ExpiringScreen({super.key});

  @override
  State<ExpiringScreen> createState() => _ExpiringScreenState();
}

class _ExpiringScreenState extends State<ExpiringScreen> {
  late Future<List<Ingredient>> _items;

  @override
  void initState() {
    super.initState();
    _items = ApiService.instance.getAllIngredients();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('유통기한 임박')),
        body: FutureBuilder<List<Ingredient>>(
          future: _items,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('식재료를 불러오지 못했습니다.'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final items =
                snapshot.data!.where((item) => item.dDay <= 3).toList();
            if (items.isEmpty) {
              return const Center(child: Text('3일 이내에 만료되는 식재료가 없습니다.'));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                final item = items[index];
                final status = item.dDay < 0
                    ? '기한 지남'
                    : item.dDay == 0
                        ? '오늘 만료'
                        : 'D-${item.dDay}';
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.warning_amber_rounded,
                        color: Color(0xFFAD7732)),
                    title: Text(item.name),
                    subtitle: Text(
                        '${item.expireDate.toString().substring(0, 10)} · $status'),
                  ),
                );
              },
            );
          },
        ),
      );
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  late Future<List<Ingredient>> _history;

  @override
  void initState() {
    super.initState();
    _history = ApiService.instance.getConsumedHistory();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('먹은 기록')),
        body: FutureBuilder<List<Ingredient>>(
          future: _history,
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return const Center(child: Text('먹은 기록을 불러오지 못했습니다.'));
            }
            if (!snapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.data!.isEmpty) {
              return const Center(child: Text('아직 먹은 식재료가 없습니다.'));
            }
            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: snapshot.data!.length,
              itemBuilder: (context, index) {
                final item = snapshot.data![index];
                final consumedAt = DateTime.tryParse(item.consumedAt ?? '');
                final date = consumedAt == null
                    ? '날짜 정보 없음'
                    : DateFormat('yyyy-MM-dd HH:mm')
                        .format(consumedAt.toLocal());
                return Card(
                  child: ListTile(
                    leading: const Icon(Icons.check_circle_outline,
                        color: Color(0xFF5D784B)),
                    title: Text(item.name),
                    subtitle: Text('${item.storageType} · $date'),
                  ),
                );
              },
            );
          },
        ),
      );
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = AuthService.instance.user;
    return Scaffold(
      appBar: AppBar(title: const Text('내 정보')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          const CircleAvatar(
            radius: 34,
            backgroundColor: Color(0xFFE8EDDF),
            child:
                Icon(Icons.person_outline, size: 34, color: Color(0xFF285B43)),
          ),
          const SizedBox(height: 16),
          Text(user?['nickname']?.toString() ?? '',
              textAlign: TextAlign.center,
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(user?['email']?.toString() ?? '',
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF7D8479))),
          const SizedBox(height: 28),
          const Card(
            child: ListTile(
              leading: Icon(Icons.notifications_outlined),
              title: Text('유통기한 알림'),
              subtitle: Text('유통기한 3일 전과 하루 전에 알려드려요.'),
            ),
          ),
          const SizedBox(height: 18),
          OutlinedButton.icon(
            onPressed: () => AuthService.instance.signOut(),
            icon: const Icon(Icons.logout),
            label: const Text('로그아웃'),
          ),
        ],
      ),
    );
  }
}
