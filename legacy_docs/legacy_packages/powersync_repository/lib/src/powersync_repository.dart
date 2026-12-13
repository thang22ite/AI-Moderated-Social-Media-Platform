import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:env/env.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:powersync/powersync.dart';
import 'package:shared/shared.dart' as shared;
import 'package:supabase_flutter/supabase_flutter.dart';

/// Env value signature that can be used to get an environment value, base
/// on provided [Env].
typedef EnvValue = String Function(Env env);

/// Postgres Response codes that we cannot recover from by retrying.
final List<RegExp> fatalResponseCodes = [
  // Class 22 — Data Exception
  // Examples include data type mismatch.
  RegExp(r'^22...$'),
  // Class 23 — Integrity Constraint Violation.
  // Examples include NOT NULL, FOREIGN KEY and UNIQUE violations.
  RegExp(r'^23...$'),
  // INSUFFICIENT PRIVILEGE - typically a row-level security violation
  RegExp(r'^42501$'),
];

/// Use Supabase for authentication and data upload.
class SupabaseConnector extends PowerSyncBackendConnector {
  /// {@macro supabase_connector}
  SupabaseConnector(this.db, {required this.env});

  /// PowerSync main database.
  final PowerSyncDatabase db;

  /// Environment values.
  final EnvValue env;

  Future<void>? _refreshFuture;

  /// Get a Supabase token to authenticate against the PowerSync instance.
  @override
  Future<PowerSyncCredentials?> fetchCredentials() async {
    if (_refreshFuture != null) {
      try {
        await _refreshFuture;
      } catch (_) {}
      _refreshFuture = null;
    }

    var session = Supabase.instance.client.auth.currentSession;

    if (session == null) {
      shared.logD('Session null');
      return null;
    }

    // Proactively refresh the session if it is expired or expiring in the next 30 seconds
    final expiresAt = session.expiresAt;
    if (expiresAt != null) {
      final expiryDateTime = DateTime.fromMillisecondsSinceEpoch(expiresAt * 1000);
      final now = DateTime.now();
      if (expiryDateTime.difference(now).inSeconds < 30) {
        shared.logD('Session expiring soon or expired, refreshing proactively...');
        try {
          final response = await Supabase.instance.client.auth.refreshSession();
          session = response.session;
        } catch (error) {
          shared.logE('Failed to refresh Supabase session proactively: $error');
        }
      }
    }

    if (session == null) {
      shared.logD('Session null after proactive refresh');
      return null;
    }

    shared.logD(
      'Endpoint: ${env(Env.powerSyncUrl)}',
    );

    return PowerSyncCredentials(
      endpoint: env(Env.powerSyncUrl),
      token: session.accessToken,
      userId: session.user.id,
      expiresAt: session.expiresAt != null
          ? DateTime.fromMillisecondsSinceEpoch(session.expiresAt! * 1000)
          : null,
    );
  }

  @override
  void invalidateCredentials() {
    // Trigger a session refresh if auth fails on PowerSync.
    // Generally, sessions should be refreshed automatically by Supabase.
    // However, in some cases it can be a while before the session refresh is
    // retried. We attempt to trigger the refresh as soon as we get an auth
    // failure on PowerSync.
    //
    // This could happen if the device was offline for a while and the session
    // expired, and nothing else attempt to use the session it in the meantime.
    //
    // Timeout the refresh call to avoid waiting for long retries,
    // and ignore any errors. Errors will surface as expired tokens.
    _refreshFuture = Supabase.instance.client.auth
        .refreshSession()
        .timeout(5.seconds)
        .then((response) => null, onError: (error) => null);
  }

  // Helper to map SQLite types to PostgreSQL types for Supabase compatibility
  Map<String, dynamic> _mapSQLiteToPostgres(Map<String, dynamic> sqliteData) {
    final data = Map<String, dynamic>.of(sqliteData);

    // 1. Convert is_blocked from int to boolean
    if (data.containsKey('is_blocked')) {
      final val = data['is_blocked'];
      if (val is int) {
        data['is_blocked'] = (val == 1);
      } else if (val is bool) {
        // already boolean
      } else {
        data['is_blocked'] = false;
      }
    }

    // 2. Convert moderation_labels from JSON string to List<String>
    if (data.containsKey('moderation_labels')) {
      final val = data['moderation_labels'];
      if (val is String) {
        try {
          final parsed = jsonDecode(val);
          if (parsed is List) {
            data['moderation_labels'] = parsed.map((e) => e.toString()).toList();
          }
        } catch (_) {}
      }
    }

    return data;
  }

  // Upload pending changes to Supabase.
  @override
  Future<void> uploadData(PowerSyncDatabase database) async {
    // This function is called whenever there is data to upload, whether the
    // device is online or offline.
    // If this call throws an error, it is retried periodically.
    final transaction = await database.getNextCrudTransaction();
    if (transaction == null) {
      return;
    }

    final rest = Supabase.instance.client.rest;
    CrudEntry? lastOp;
    try {
      // Note: If transactional consistency is important, use database functions
      // or edge functions to process the entire transaction in a single call.
      for (final op in transaction.crud) {
        lastOp = op;

        final table = rest.from(op.table);
        if (op.op == UpdateType.put) {
          final data = _mapSQLiteToPostgres(op.opData!);
          data['id'] = op.id;
          await table.upsert(data);
        } else if (op.op == UpdateType.patch) {
          final data = _mapSQLiteToPostgres(op.opData!);
          await table.update(data).eq('id', op.id);
        } else if (op.op == UpdateType.delete) {
          await table.delete().eq('id', op.id);
        }
      }

      // All operations successful.
      await transaction.complete();
    } on PostgrestException catch (e) {
      if (e.code != null &&
          fatalResponseCodes.any((re) => re.hasMatch(e.code!))) {
        /// Instead of blocking the queue with these errors,
        /// discard the (rest of the) transaction.
        ///
        /// Note that these errors typically indicate a bug in the application.
        /// If protecting against data loss is important, save the failing
        /// records
        /// elsewhere instead of discarding, and/or notify the user.
        shared.logE('Data upload error - discarding $lastOp. POSTGRES_ERROR: [Code: ${e.code}] [Msg: ${e.message}] [Details: ${e.details}] [Hint: ${e.hint}]', error: e);
        await transaction.complete();
      } else {
        /// Error may be retryable - e.g. network error or temporary server
        /// error. Throwing an error here causes this call to be retried after
        /// a delay.
        rethrow;
      }
    }
  }
}

/// {@template power_sync_repository}
/// A package that manages connection to the PowerSync cloud service and
/// database.
///
/// The [PowerSyncRepository] class is responsible for managing the local
/// database and interacting with the Supabase client.
/// {@endtemplate}
class PowerSyncRepository {
  /// Initializes a new instance of the [PowerSyncRepository] class.
  PowerSyncRepository({required this.env});

  /// Environment values.
  final EnvValue env;

  bool _isInitialized = false;

  late final PowerSyncDatabase _db;

  /// The Supabase client.
  late final SupabaseClient supabase = Supabase.instance.client;

  /// Initializes the local database and opens a new instance of the database.
  Future<void> initialize({bool offlineMode = false}) async {
    if (!_isInitialized) {
      await _openDatabase();
      _isInitialized = true;
    }
  }

  /// Returns the PowerSync database instance.
  PowerSyncDatabase db() {
    if (!_isInitialized) {
      throw Exception(
        'PowerSyncDatabase not initialized. Call initialize() first.',
      );
    }
    return _db;
  }

  /// Checks if a user is logged in.
  bool isLoggedIn() {
    return supabase.auth.currentSession?.accessToken != null;
  }

  /// Returns the relative directory of the local database.
  Future<String> getDatabasePath() async {
    if (kIsWeb) {
      return 'flutter-instagram-offline-first.db';
    }
    final dir = await getApplicationSupportDirectory();
    return join(dir.path, 'flutter-instagram-offline-first.db');
  }

  /// Loads the Supabase client with the provided environment values.
  Future<void> _loadSupabase() async {
    await Supabase.initialize(
      url: env(Env.supabaseUrl),
      anonKey: env(Env.supabaseAnonKey),
      authOptions: const FlutterAuthClientOptions(
        authFlowType: AuthFlowType.implicit,
      ),
    );
  }

  /// Opens the local database, initializes the Supabase client, and connects
  /// to the database if the user is logged in.
  Future<void> _openDatabase() async {
    shared.logD('1. Open database');

    _db = PowerSyncDatabase(
      schema: shared.schema,
      path: await getDatabasePath(),
    );

    await _db.initialize();
    shared.logD('2. Database initialized');

    await _loadSupabase();
    shared.logD('3. Supabase initialized');

    shared.logD(
      'PowerSync URL: ${env(Env.powerSyncUrl)}',
    );

    // Listen to Supabase auth state changes to connect/disconnect PowerSync automatically
    supabase.auth.onAuthStateChange.listen((data) async {
      final event = data.event;
      final session = data.session;

      if (event == AuthChangeEvent.signedIn) {
        shared.logD('PowerSync: AuthChangeEvent.signedIn. Connecting database...');
        try {
          await _db.connect(
            connector: SupabaseConnector(
              _db,
              env: env,
            ),
          );
        } catch (e) {
          shared.logE('PowerSync connection error on sign in: $e');
        }
      } else if (event == AuthChangeEvent.signedOut) {
        shared.logD('PowerSync: AuthChangeEvent.signedOut. Disconnecting database...');
        try {
          await _db.disconnect();
        } catch (e) {
          shared.logE('PowerSync disconnection error on sign out: $e');
        }
      }
    });

    if (isLoggedIn()) {
      shared.logD('4. Connecting PowerSync');

      try {
        await _db.connect(
          connector: SupabaseConnector(
            _db,
            env: env,
          ),
        );

        shared.logD('5. PowerSync connected');
      } catch (e) {
        shared.logE('PowerSync Error: $e');
      }
    } else {
      shared.logD('No login session');
    }
  }

  /// Returns a stream of authentication state changes from the Supabase client.
  Stream<AuthState> authStateChanges() =>
      supabase.auth.onAuthStateChange.asBroadcastStream();

  /// Updates the user app metadata.
  Future<void> updateUser({
    String? email,
    String? phone,
    String? password,
    String? nonce,
    Object? data,
  }) => supabase.auth.updateUser(
    UserAttributes(
      email: email,
      phone: phone,
      password: password,
      nonce: nonce,
      data: data,
    ),
  );

  /// Sends a password reset email to the specified email address.
  Future<void> resetPassword({
    required String email,
    String? redirectTo,
  }) => supabase.auth.resetPasswordForEmail(email, redirectTo: redirectTo);

  /// Verifies the OTP token for password recovery.
  Future<void> verifyOTP({
    required String token,
    required String email,
  }) => supabase.auth.verifyOTP(
    email: email,
    token: token,
    type: OtpType.recovery,
  );
}
