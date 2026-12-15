import 'package:url_launcher/url_launcher.dart';

class SoftwareUpdateService {
  Future<bool> openOfficialPage(String? url) async {
    if (url == null || url.trim().isEmpty) return false;
    final uri = Uri.tryParse(url);
    if (uri == null || uri.scheme != 'https' || uri.host.isEmpty) return false;
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}
