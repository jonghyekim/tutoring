import 'package:tutoring/features/auth/domain/entities/auth_user.dart';
import 'package:tutoring/features/auth/domain/entities/user_profile.dart';
import 'package:tutoring/features/auth/domain/entities/user_role.dart';

abstract interface class AuthRepository {
  Stream<AuthUser?> watchAuthState();

  Future<AuthUser> signInWithEmail({
    required String email,
    required String password,
  });

  Future<AuthUser> signUpWithEmail({
    required String email,
    required String password,
  });

  Future<AuthUser> signInWithGoogle();

  Future<AuthUser> signInWithApple();

  Future<void> sendPasswordResetEmail(String email);

  Future<UserProfile?> getProfile(String uid);

  Future<void> saveRole({required String uid, required UserRole role});

  Future<void> signOut();
}
