abstract final class AppRoutes {
  static const onboarding = '/';
  static const login = '/login';
  static const register = '/register';
  static const roleSelection = '/role-selection';
  static const home = '/home';
  static const classPath = '/classes/:classId';
  static const classNotesPath = '/classes/:classId/notes';
  static const noteReaderPath = '/classes/:classId/notes/:noteId';

  static String classDetail(String classId) => '/classes/$classId';
  static String classNotes(String classId) => '/classes/$classId/notes';
  static String noteReader(String classId, String noteId) =>
      '/classes/$classId/notes/$noteId';
}
