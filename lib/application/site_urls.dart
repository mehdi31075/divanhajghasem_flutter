/// Resolve stored media links after a site migration without changing the HTML.
class SiteUrls {
  const SiteUrls._();

  static Uri media(Uri uri, Uri endpoint) {
    if (!['http', 'https'].contains(uri.scheme)) return uri;
    if ({
      'divanhajghasem.ir',
      'www.divanhajghasem.ir',
      'divanansar.ir',
      'www.divanansar.ir',
      'localhost',
      '127.0.0.1',
    }.contains(uri.host)) {
      return Uri(
        scheme: endpoint.scheme,
        host: endpoint.host,
        port: endpoint.hasPort ? endpoint.port : null,
        path: uri.path.replaceAll('/index.php/upload/', '/upload/'),
        query: uri.hasQuery ? uri.query : null,
        fragment: uri.hasFragment ? uri.fragment : null,
      );
    }
    return uri;
  }
}
