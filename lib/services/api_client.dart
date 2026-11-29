import 'dart:convert';
import 'package:http/http.dart' as http;

class DubJob {
  final String id, status, message;
  final int progress;
  final String? resultUrl;
  DubJob.fromJson(Map<String, dynamic> j): id=j['id'], status=j['status'], message=j['message'] ?? '', progress=j['progress'] ?? 0, resultUrl=j['result_url'];
}

class ApiClient {
  // Configure with --dart-define=API_BASE_URL=https://your-api.example
  static const base = String.fromEnvironment('API_BASE_URL');
  static const token = String.fromEnvironment('API_TOKEN');
  static bool get isConfigured => base.isNotEmpty && !base.contains('example.com');
  Map<String,String> get headers => {'Authorization':'Bearer $token'};
  void _requireBackend() { if(!isConfigured) throw Exception('خدمة الدبلجة لم تُربط بخادم بعد. يمكنك تنزيل الفيديو وحفظه في الصور، لكن الدبلجة تحتاج إعداد الخادم أولاً.'); }
  Future<DubJob> submitUrl(String url) async {
    _requireBackend();
    final r = await http.post(Uri.parse('$base/v1/jobs'), headers: {...headers,'Content-Type':'application/json'}, body: jsonEncode({'video_url':url}));
    if (r.statusCode != 202) throw Exception(_message(r));
    return DubJob.fromJson(jsonDecode(r.body));
  }
  Future<DubJob> upload(String path) async {
    _requireBackend();
    final request = http.MultipartRequest('POST', Uri.parse('$base/v1/jobs/upload'))..headers.addAll(headers)..files.add(await http.MultipartFile.fromPath('file',path));
    final response = await request.send(); final r=await http.Response.fromStream(response);
    if (r.statusCode != 202) throw Exception(_message(r)); return DubJob.fromJson(jsonDecode(r.body));
  }
  Future<DubJob> getJob(String id) async { _requireBackend(); final r=await http.get(Uri.parse('$base/v1/jobs/$id'),headers:headers); if(r.statusCode!=200) throw Exception(_message(r)); return DubJob.fromJson(jsonDecode(r.body)); }
  String _message(http.Response r) { try { return jsonDecode(r.body)['detail'] ?? 'تعذرت معالجة الطلب'; } catch (_) { return 'تعذرت معالجة الطلب (${r.statusCode})'; } }
}
