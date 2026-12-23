import 'dart:io';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

// ─────────────────────────────────────────────────────────────────────────────
// SETUP REQUIRED:
// 1. Go to https://console.cloud.google.com/
// 2. Create a project → Enable "Google Drive API"
// 3. Go to APIs & Services → Credentials → Create OAuth 2.0 Client ID
//    - Application type: Web application  → copy "Client ID"
//    - Application type: Android → Package: com.abdinet.app → add SHA-1
// 4. Replace the placeholder below with your Web Client ID:
const String _kGoogleWebClientId =
    'YOUR_WEB_CLIENT_ID.apps.googleusercontent.com';
// ─────────────────────────────────────────────────────────────────────────────

enum DriveError {
  notSignedIn,
  noInternet,
  noBackupFound,
  uploadFailed,
  downloadFailed,
  unknown,
}

class DriveResult<T> {
  DriveResult._({this.data, this.error, this.errorMessage});

  factory DriveResult.ok(T data) => DriveResult._(data: data);

  factory DriveResult.fail(DriveError error, [String? message]) =>
      DriveResult._(error: error, errorMessage: message);

  final T? data;
  final DriveError? error;
  final String? errorMessage;

  bool get isOk => error == null;

  String get arabicMessage {
    switch (error) {
      case DriveError.notSignedIn:
        return 'يرجى تسجيل الدخول بحساب Google أولاً';
      case DriveError.noInternet:
        return 'تحقق من اتصال الإنترنت وحاول مرة أخرى';
      case DriveError.noBackupFound:
        return 'لا توجد نسخة احتياطية على Google Drive';
      case DriveError.uploadFailed:
        return 'فشل الرفع إلى Google Drive';
      case DriveError.downloadFailed:
        return 'فشل تحميل النسخة من Google Drive';
      case DriveError.unknown:
        return errorMessage ?? 'حدث خطأ غير متوقع';
      default:
        return 'تم بنجاح';
    }
  }
}

class _GoogleAuthClient extends http.BaseClient {
  _GoogleAuthClient(this._headers);

  final Map<String, String> _headers;
  final http.Client _client = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    return _client.send(request..headers.addAll(_headers));
  }
}

class GoogleDriveBackupService {
  GoogleDriveBackupService._();

  static final GoogleDriveBackupService instance = GoogleDriveBackupService._();

  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: <String>[drive.DriveApi.driveFileScope],
    // Works without google-services.json when serverClientId is supplied.
    serverClientId:
        _kGoogleWebClientId == 'YOUR_WEB_CLIENT_ID.apps.googleusercontent.com'
        ? null
        : _kGoogleWebClientId,
  );

  /// Returns signed-in account or null.
  Future<GoogleSignInAccount?> _getAccount() async {
    // 1. already signed in
    GoogleSignInAccount? account = _googleSignIn.currentUser;
    if (account != null) return account;

    // 2. silent sign-in (restores previous session)
    try {
      account = await _googleSignIn.signInSilently();
    } catch (_) {}
    if (account != null) return account;

    // 3. interactive sign-in
    try {
      account = await _googleSignIn.signIn();
    } catch (_) {}

    return account;
  }

  Future<drive.DriveApi?> _getDriveApi() async {
    final GoogleSignInAccount? account = await _getAccount();
    if (account == null) return null;

    final GoogleSignInAuthentication auth = await account.authentication;
    final String? token = auth.accessToken;
    if (token == null) return null;

    final Map<String, String> headers = <String, String>{
      'Authorization': 'Bearer $token',
      'Content-Type': 'application/json',
    };

    return drive.DriveApi(_GoogleAuthClient(headers));
  }

  /// Upload backup file to Drive. Returns DriveResult with file ID on success.
  Future<DriveResult<String>> uploadBackupFile(File localFile) async {
    try {
      final drive.DriveApi? api = await _getDriveApi();
      if (api == null) {
        return DriveResult.fail(DriveError.notSignedIn);
      }

      final String folderId = await _ensureAppFolder(api);
      const String fileName = 'debt_backup.json';
      await _deleteOldBackup(api, folderId, fileName);

      final drive.File fileMetadata = drive.File()
        ..name = fileName
        ..parents = <String>[folderId];

      final drive.Media media = drive.Media(
        localFile.openRead(),
        await localFile.length(),
        contentType: 'application/json',
      );

      final drive.File uploaded = await api.files.create(
        fileMetadata,
        uploadMedia: media,
      );

      if (uploaded.id == null) {
        return DriveResult.fail(DriveError.uploadFailed);
      }

      return DriveResult.ok(uploaded.id!);
    } on SocketException {
      return DriveResult.fail(DriveError.noInternet);
    } catch (e) {
      return DriveResult.fail(DriveError.unknown, e.toString());
    }
  }

  /// Download latest backup from Drive.
  Future<DriveResult<File>> downloadLatestBackup(File outputFile) async {
    try {
      final drive.DriveApi? api = await _getDriveApi();
      if (api == null) {
        return DriveResult.fail(DriveError.notSignedIn);
      }

      final String folderId = await _ensureAppFolder(api);

      final drive.FileList list = await api.files.list(
        q: "'$folderId' in parents and name='debt_backup.json' and trashed=false",
        orderBy: 'modifiedTime desc',
        pageSize: 1,
        $fields: 'files(id,name,modifiedTime)',
      );

      if (list.files == null || list.files!.isEmpty) {
        return DriveResult.fail(DriveError.noBackupFound);
      }

      final String fileId = list.files!.first.id!;

      final drive.Media media =
          await api.files.get(
                fileId,
                downloadOptions: drive.DownloadOptions.fullMedia,
              )
              as drive.Media;

      final List<int> dataBytes = <int>[];
      await for (final List<int> chunk in media.stream) {
        dataBytes.addAll(chunk);
      }

      await outputFile.writeAsBytes(dataBytes);
      return DriveResult.ok(outputFile);
    } on SocketException {
      return DriveResult.fail(DriveError.noInternet);
    } catch (e) {
      return DriveResult.fail(DriveError.downloadFailed, e.toString());
    }
  }

  Future<String> _ensureAppFolder(drive.DriveApi api) async {
    final drive.FileList result = await api.files.list(
      q: "mimeType='application/vnd.google-apps.folder' and name='DebtAppBackup' and trashed=false",
      $fields: 'files(id)',
    );

    if (result.files != null && result.files!.isNotEmpty) {
      return result.files!.first.id!;
    }

    final drive.File folder = drive.File()
      ..name = 'DebtAppBackup'
      ..mimeType = 'application/vnd.google-apps.folder';

    final drive.File created = await api.files.create(folder);
    return created.id!;
  }

  Future<void> _deleteOldBackup(
    drive.DriveApi api,
    String folderId,
    String fileName,
  ) async {
    try {
      final drive.FileList list = await api.files.list(
        q: "'$folderId' in parents and name='$fileName' and trashed=false",
        $fields: 'files(id)',
      );
      for (final drive.File f in list.files ?? <drive.File>[]) {
        await api.files.delete(f.id!);
      }
    } catch (_) {}
  }

  /// Returns true if currently signed in.
  Future<bool> get isSignedIn => _googleSignIn.isSignedIn();

  /// Returns current account display name/email or null.
  GoogleSignInAccount? get currentAccount => _googleSignIn.currentUser;

  Future<void> signOut() async {
    await _googleSignIn.disconnect();
  }
}
