import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// 홈 화면. 로그인 상태에 따라 다른 내용을 보여줍니다.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // authStateChanges() 는 로그인/로그아웃이 일어날 때마다 새 값을 보내는 스트림입니다.
    // StreamBuilder 가 그 값을 받아서 화면을 다시 그립니다.
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        final user = snapshot.data; // null 이면 로그아웃 상태

        return Scaffold(
          appBar: AppBar(
            title: const Text('Tutoring'),
            actions: [
              if (user != null)
                IconButton(
                  tooltip: '내 정보',
                  icon: const Icon(Icons.person),
                  onPressed: () => context.push('/profile'),
                ),
            ],
          ),
          body: Center(
            child: user == null
                ? const _SignedOutView()
                : _SignedInView(user: user),
          ),
        );
      },
    );
  }
}

/// 로그아웃 상태일 때 보이는 내용
class _SignedOutView extends StatelessWidget {
  const _SignedOutView();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.lock_outline, size: 64),
        const SizedBox(height: 16),
        const Text('로그인이 필요합니다', style: TextStyle(fontSize: 20)),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => context.push('/sign-in'),
          child: const Text('로그인 / 회원가입'),
        ),
      ],
    );
  }
}

/// 로그인 상태일 때 보이는 내용
class _SignedInView extends StatelessWidget {
  const _SignedInView({required this.user});

  final User user;

  @override
  Widget build(BuildContext context) {
    final name = user.displayName ?? user.email ?? '사용자';
    final photoUrl = user.photoURL;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        CircleAvatar(
          radius: 40,
          backgroundImage: photoUrl != null ? NetworkImage(photoUrl) : null,
          child: photoUrl == null ? const Icon(Icons.person, size: 40) : null,
        ),
        const SizedBox(height: 16),
        Text('안녕하세요, $name 님', style: const TextStyle(fontSize: 20)),
        if (user.email != null) Text(user.email!),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () => context.push('/profile'),
          child: const Text('내 정보 보기'),
        ),
        TextButton(
          onPressed: () => FirebaseAuth.instance.signOut(),
          child: const Text('로그아웃'),
        ),
      ],
    );
  }
}
