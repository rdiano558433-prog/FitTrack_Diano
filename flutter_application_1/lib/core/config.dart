/// Public (non-secret) runtime configuration for FitTrack.
///
/// Secrets (PayMongo secret key, Cloudinary API secret) are NEVER stored in
/// the app. PayMongo keys live in Cloud Functions Secret Manager; Cloudinary
/// uploads use a restricted *unsigned* upload preset.
class AppConfig {
  static const String appName = 'FitTrack';
  static const String functionsRegion = 'asia-southeast1';

  /// Cloudinary cloud name (public) from the existing Cloudinary account.
  static const String cloudinaryCloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
    defaultValue: 'jytmaxdi',
  );

  /// Unsigned upload preset restricted to images in the `fittrack/` folder.
  static const String cloudinaryUploadPreset = String.fromEnvironment(
    'CLOUDINARY_UPLOAD_PRESET',
    defaultValue: 'fittrack_unsigned',
  );

  static const String googleServerClientId = String.fromEnvironment(
    'GOOGLE_SERVER_CLIENT_ID',
  );

  /// Defaults to local-only demo payments; set false to use the PayMongo flow.
  static const bool temporaryPayments = bool.fromEnvironment(
    'TEMPORARY_PAYMENTS',
    defaultValue: true,
  );

  static const int cancelCutoffHours = 2;
  static const int holdMinutes = 30;
}
