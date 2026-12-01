// The on-device assistant engine: the real one on phones (dart.library.io), and a stub on web.
export 'edge_llm_stub.dart' if (dart.library.io) 'edge_llm.dart';
