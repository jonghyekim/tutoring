import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_ui_auth/firebase_ui_auth.dart';
import 'package:firebase_ui_oauth_google/firebase_ui_oauth_google.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'firebase_options.dart';
import 'home_screen.dart';
import 'setup_required_screen.dart';

/// Google 로그인용 "웹 클라이언트 ID".
///
/// Firebase 콘솔 > Authentication > Sign-in method > Google > "웹 SDK 구성"
/// 에 있는 "웹 클라이언트 ID" 값을 여기에 붙여 넣으세요.
/// (예: 1234567890-abcdefg.apps.googleusercontent.com)
///
/// - 웹(Chrome)과 macOS 에서 Google 로그인을 하려면 꼭 필요합니다.
/// - Android 와 iOS 는 flutterfire configure 가 만든 설정 파일을 쓰기 때문에
///   이 값이 틀려도 Google 로그인이 됩니다.
const String googleWebClientId =
    '315425349169-b6lcpiv11da03bi23uh62i51tk5jndob.apps.googleusercontent.com';

Future<void> main() async {
  // runApp 보다 먼저 Firebase 같은 네이티브 플러그인을 쓰려면 이 줄이 필요합니다.
  WidgetsFlutterBinding.ensureInitialized();

  // 1) Firebase 에 연결합니다.
  //    firebase_options.dart 는 `flutterfire configure` 명령이 만들어 줍니다.
  //    아직 설정이 없으면 흰 화면 대신 안내 화면을 보여주고 끝냅니다.
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  } catch (error) {
    runApp(SetupRequiredApp(error: error.toString()));
    return;
  }

  // 2) 로그인 화면에 보여줄 로그인 방법을 등록합니다.
  //    여기에 넣은 순서대로 버튼이 나타납니다.
  FirebaseUIAuth.configureProviders([
    EmailAuthProvider(), // 이메일 + 비밀번호
    GoogleProvider(clientId: googleWebClientId, iOSPreferPlist: true), // Google
  ]);

  runApp(const MyApp());
}

/// 화면 이동 규칙 (go_router)
///
///   /                          홈 화면 (home_screen.dart)
///   /sign-in                   로그인 · 회원가입 화면  ← firebase_ui_auth 제공
///   /sign-in/forgot-password   비밀번호 재설정 화면    ← firebase_ui_auth 제공
///   /profile                   내 정보 · 로그아웃 화면 ← firebase_ui_auth 제공
final GoRouter _router = GoRouter(
  routes: [
    GoRoute(
      path: '/',
      builder: (context, state) => const HomeScreen(),
      routes: [
        GoRoute(
          path: 'sign-in',
          builder: (context, state) {
            return SignInScreen(
              actions: [
                // "비밀번호를 잊으셨나요?" 를 누르면 재설정 화면으로 이동
                ForgotPasswordAction((context, email) {
                  final uri = Uri(
                    path: '/sign-in/forgot-password',
                    queryParameters: {if (email != null) 'email': email},
                  );
                  context.push(uri.toString());
                }),

                // 로그인 또는 회원가입이 끝났을 때 실행됩니다.
                AuthStateChangeAction((context, authState) {
                  final user = switch (authState) {
                    SignedIn s => s.user, // 기존 사용자가 로그인
                    UserCreated s => s.credential.user, // 새 사용자가 가입
                    _ => null,
                  };
                  if (user == null) return;

                  // 새로 가입한 사용자는 이메일 앞부분을 표시 이름으로 저장합니다.
                  if (authState is UserCreated) {
                    final email = user.email;
                    if (email != null) {
                      user.updateDisplayName(email.split('@').first);
                    }
                  }

                  // 이메일 인증이 안 된 계정이면 인증 메일을 보냅니다.
                  if (!user.emailVerified) {
                    user.sendEmailVerification();
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('이메일로 보낸 인증 링크를 확인해 주세요.'),
                      ),
                    );
                  }

                  context.go('/'); // 홈으로 돌아가기
                }),
              ],
            );
          },
          routes: [
            GoRoute(
              path: 'forgot-password',
              builder: (context, state) {
                final email = state.uri.queryParameters['email'];
                return ForgotPasswordScreen(email: email, headerMaxExtent: 200);
              },
            ),
          ],
        ),
        GoRoute(
          path: 'profile',
          builder: (context, state) {
            return ProfileScreen(
              providers: const [],
              actions: [
                // 로그아웃 버튼을 누르면 홈으로 이동
                SignedOutAction((context) => context.go('/')),
              ],
            );
          },
        ),
      ],
    ),
  ],
);

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(
      title: 'Tutoring',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
      ),
      routerConfig: _router,
    );
  }
}
