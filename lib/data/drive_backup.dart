import 'dart:convert';

import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

class DriveConflict implements Exception {
  const DriveConflict();
}

class DriveBackup {
  static const scopes = [drive.DriveApi.driveAppdataScope];
  static const filename = 'adne-backup-v1.json';
  Future<void>? _initialization;
  GoogleSignInAccount? account;
  final _signIn = GoogleSignIn.instance;

  Future<void> _initialize() {
    const client = String.fromEnvironment('GOOGLE_SERVER_CLIENT_ID');
    return _initialization ??= _signIn.initialize(
      serverClientId: client.isEmpty ? null : client,
    );
  }

  Future<GoogleSignInAccount> connect() async {
    await _initialize();
    final authenticated = await _signIn.authenticate(scopeHint: scopes);
    await authenticated.authorizationClient.authorizeScopes(scopes);
    account = authenticated;
    return authenticated;
  }

  Future<void> resume(String email) async {
    await _initialize();
    final authenticated = await _signIn.attemptLightweightAuthentication();
    if (authenticated?.email.toLowerCase() == email.toLowerCase()) {
      account = authenticated;
    }
  }

  Future<void> disconnect() async {
    account = null;
    await _signIn.signOut();
  }

  Future<T> _withApi<T>(
    Future<T> Function(drive.DriveApi) action, {
    bool interactive = false,
  }) async {
    final user = account;
    if (user == null) {
      throw const FormatException('Vuelve a conectar tu cuenta de Google.');
    }
    final authorization = user.authorizationClient;
    final headers = await authorization.authorizationHeaders(
      scopes,
      promptIfNecessary: interactive,
    );
    if (headers == null) {
      throw const FormatException(
        'Autoriza Google Drive para usar el respaldo.',
      );
    }
    final client = _AuthorizedClient(headers);
    try {
      return await action(
        drive.DriveApi(client),
      ).timeout(const Duration(seconds: 35));
    } finally {
      client.close();
    }
  }

  Future<drive.File?> _find(drive.DriveApi api) async {
    final result = await api.files.list(
      spaces: 'appDataFolder',
      q: "name = '$filename' and trashed = false",
      orderBy: 'modifiedTime desc',
      $fields: 'files(id,modifiedTime)',
      pageSize: 1,
    );
    return result.files?.firstOrNull;
  }

  Future<({String body, DateTime? modified})?> download() =>
      _withApi((api) async {
        final found = await _find(api);
        if (found?.id == null) return null;
        final media =
            await api.files.get(
                  found!.id!,
                  downloadOptions: drive.DownloadOptions.fullMedia,
                )
                as drive.Media;
        return (
          body: await utf8.decoder.bind(media.stream).join(),
          modified: found.modifiedTime,
        );
      }, interactive: true);

  Future<DateTime> upload(
    String body, {
    required DateTime? expectedModified,
    bool overwrite = false,
    bool interactive = false,
  }) => _withApi((api) async {
    final found = await _find(api);
    if (!overwrite && found?.modifiedTime != expectedModified) {
      throw const DriveConflict();
    }
    final bytes = utf8.encode(body);
    final media = drive.Media(
      Stream<List<int>>.value(bytes),
      bytes.length,
      contentType: 'application/json',
    );
    final metadata = drive.File()..name = filename;
    final saved = found?.id == null
        ? await api.files.create(
            metadata..parents = ['appDataFolder'],
            uploadMedia: media,
            $fields: 'modifiedTime',
          )
        : await api.files.update(
            metadata,
            found!.id!,
            uploadMedia: media,
            $fields: 'modifiedTime',
          );
    return saved.modifiedTime ?? DateTime.now();
  }, interactive: interactive);
}

class _AuthorizedClient extends http.BaseClient {
  _AuthorizedClient(this.headers);

  final Map<String, String> headers;
  final _client = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers.addAll(headers);
    return _client.send(request);
  }

  @override
  void close() {
    _client.close();
    super.close();
  }
}
