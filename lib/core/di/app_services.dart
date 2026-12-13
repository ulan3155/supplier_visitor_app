import '../config/app_config.dart';
import '../theme/theme_controller.dart';
import '../../repositories/auth_repository.dart';
import '../../repositories/image_storage_repository.dart';
import '../../repositories/suspicious_report_repository.dart';
import '../../repositories/visit_repository.dart';
import '../../repositories/visitor_card_repository.dart';
import '../../repositories/visitor_repository.dart';

class AppServices {
  AppServices({
    required this.themeController,
    required this.authRepository,
    required this.visitorCardRepository,
    required this.visitRepository,
    required this.visitorRepository,
    required this.suspiciousReportRepository,
    required this.imageStorageRepository,
  });

  final ThemeController themeController;
  final AuthRepository authRepository;
  final VisitorCardRepository visitorCardRepository;
  final VisitRepository visitRepository;
  final VisitorRepository visitorRepository;
  final SuspiciousReportRepository suspiciousReportRepository;
  final ImageStorageRepository imageStorageRepository;

  factory AppServices.create({required ThemeController themeController}) {
    final useSupabaseDb = AppConfig.isSupabaseDbActive;
    final hasSupabase = AppConfig.hasSupabaseConfig;

    return AppServices(
      themeController: themeController,
      authRepository: AuthRepository(),
      visitorCardRepository: useSupabaseDb
          ? SupabaseVisitorCardRepository()
          : FirestoreVisitorCardRepository(),
      visitRepository: useSupabaseDb
          ? SupabaseVisitRepository()
          : FirestoreVisitRepository(),
      visitorRepository: VisitorRepository(),
      suspiciousReportRepository: SuspiciousReportRepository(),
      imageStorageRepository: hasSupabase
          ? SupabaseImageStorageRepository()
          : LocalPreviewStorageRepository(),
    );
  }
}
