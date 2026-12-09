import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app/platform.dart';
import '../terminal/terminal_providers.dart';
import '../ui/links.dart';
import 'device_files.dart';
import 'files_service.dart';
import 'ios_device_files.dart';
import 'linux_device_files.dart';
import 'pdf_pages.dart';
import 'sftp_fs.dart';
import 'transfer_notice.dart';

/// Opens the SFTP connection (tests: a fake desktop).
final filesDialerProvider = Provider<FilesDialer>(
  (ref) => const SftpFilesDialer(),
);

/// Downloads/Delve and other apps (tests: a fake). The phone: MediaStore;
/// the Linux app: the folder itself; the iPhone and the iPad: the app's own
/// folders (I0).
final deviceFilesProvider = Provider<DeviceFiles>(
  (ref) => switch (ref.watch(platformCapsProvider).deviceFiles) {
    DeviceFilesKind.mediaStore => const ChannelDeviceFiles(),
    DeviceFilesKind.folder => LinuxDeviceFiles(
      open: ref.watch(linkOpenerProvider),
    ),
    DeviceFilesKind.appDocuments => IosDeviceFiles(),
  },
);

/// Where the downloads land, as the texts name it: `Downloads/Delve` on
/// Android and Linux; on the iPhone and the iPad the app's folder in the
/// Files app (I2).
final downloadFolderProvider = Provider<String>((ref) {
  final caps = ref.watch(platformCapsProvider);
  return switch (caps.deviceFiles) {
    DeviceFilesKind.appDocuments =>
      caps.kind == DeviceKind.tablet
          ? kIpadDownloadFolder
          : kIphoneDownloadFolder,
    DeviceFilesKind.mediaStore || DeviceFilesKind.folder => kDownloadFolder,
  };
});

/// The PDF preview's pages (tests: a fake).
final pdfPagesProvider = Provider<PdfPages>(
  (ref) => ref.watch(platformCapsProvider).pdfPreview
      ? const ChannelPdfPages()
      : const NoPdfPages(),
);

/// The transfers' background service and notification (F3b; tests: a fake).
final transferNoticeProvider = Provider<TransferNotice>(
  (ref) => ref.watch(platformCapsProvider).backgroundService
      ? ChannelTransferNotice()
      : const NoTransferNotice(),
);

/// The transfers notification's Open asked for the Transfers sheet:
/// TransfersHost sets it, the Files tab shows the sheet and clears it.
final transfersWantedProvider = Provider<ValueNotifier<bool>>((ref) {
  final wanted = ValueNotifier(false);
  ref.onDispose(wanted.dispose);
  return wanted;
});

final filesTimingProvider = Provider<FilesTiming>((ref) => const FilesTiming());

/// The app's one Files tab (it shares the terminal's key, host and lock).
final filesServiceProvider = Provider<FilesService>((ref) {
  final service = FilesService(
    terminal: ref.watch(terminalServiceProvider),
    dialer: ref.watch(filesDialerProvider),
    device: ref.watch(deviceFilesProvider),
    timing: ref.watch(filesTimingProvider),
    notice: ref.watch(transferNoticeProvider),
    downloadFolder: ref.watch(downloadFolderProvider),
  );
  ref.onDispose(service.dispose);
  return service;
});
