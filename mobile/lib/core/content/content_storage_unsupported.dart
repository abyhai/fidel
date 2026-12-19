import 'content_repository.dart';

Future<ContentStorage> openContentStorage() =>
    Future.error(UnsupportedError('Content storage is unavailable'));
