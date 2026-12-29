/// Gzip is unavailable on this platform (web); bodies are sent uncompressed.
List<int>? gzipCompress(List<int> data) => null;
