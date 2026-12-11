import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Adds the bundled fonts' Open Font License texts to the app's licence page.
void registerFontLicenses() {
  LicenseRegistry.addLicense(() async* {
    final orbitron =
        await rootBundle.loadString('assets/fonts/OFL-Orbitron.txt');
    yield LicenseEntryWithLineBreaks(const ['Orbitron font'], orbitron);
    final inter = await rootBundle.loadString('assets/fonts/OFL-Inter.txt');
    yield LicenseEntryWithLineBreaks(const ['Inter font'], inter);
    final hindi =
        await rootBundle.loadString('assets/fonts/OFL-NotoSansDevanagari.txt');
    yield LicenseEntryWithLineBreaks(
        const ['Noto Sans Devanagari font'], hindi);
    final mono =
        await rootBundle.loadString('assets/fonts/OFL-JetBrainsMono.txt');
    yield LicenseEntryWithLineBreaks(const ['JetBrains Mono font'], mono);
  });
}
