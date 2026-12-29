import 'dart:io';

/// Gzip-compresses [data] with `dart:io`.
List<int>? gzipCompress(List<int> data) => gzip.encode(data);
