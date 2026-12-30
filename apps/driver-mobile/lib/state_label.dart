import 'package:material_ui/material_ui.dart';
import 'package:mobile_core/mobile_core.dart';

/// A short state next to a name.
class StateLabel extends StatelessWidget {
  const StateLabel._(this.text, this.colour);

  factory StateLabel.driver(Texts texts, DriverProfile driver) => switch (driver) {
    DriverProfile(state: DriverProfileState.suspended) => StateLabel._(texts.checkSuspended, AppColors.danger),
    DriverProfile(verificationStatus: 'PENDING') => StateLabel._(texts.checkPending, AppColors.orangeText),
    DriverProfile(verificationStatus: 'MORE_INFO') => StateLabel._(texts.checkMoreInfo, AppColors.danger),
    DriverProfile(verificationStatus: 'VERIFIED') => StateLabel._(texts.checkVerified, AppColors.greenText),
    DriverProfile(verificationStatus: 'REJECTED') => StateLabel._(texts.checkRejected, AppColors.danger),
    _ => StateLabel._(texts.checkDraft, AppColors.muted),
  };

  factory StateLabel.paper(Texts texts, Document? paper) => switch (paper?.status) {
    null => StateLabel._(texts.paperNeeded, AppColors.muted),
    DocumentStatus.pending => StateLabel._(texts.paperReceived, AppColors.orangeText),
    DocumentStatus.accepted => StateLabel._(texts.paperAccepted, AppColors.greenText),
    DocumentStatus.rejected => StateLabel._(texts.paperRejected, AppColors.danger),
    DocumentStatus.expired => StateLabel._(texts.paperExpired, AppColors.danger),
  };

  final String text;
  final Color colour;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: colour.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(20)),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      child: Text(text, style: TextStyle(color: colour, fontWeight: FontWeight.w600)),
    ),
  );
}
