import 'dart:async';
import 'dart:io';
import 'package:cross_file/cross_file.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:gal/gal.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:share_plus/share_plus.dart';
import 'package:video_player/video_player.dart';
import '../services/video_download_policy.dart';
import '../services/api_client.dart';

class HomeScreen extends StatefulWidget { const HomeScreen({super.key}); @override State<HomeScreen> createState()=>_HomeScreenState(); }
class _HomeScreenState extends State<HomeScreen> {
  final url=TextEditingController(); final api=ApiClient(); DubJob? job; bool busy=false; String? error; Timer? timer;
  double? downloadProgress;
  @override void dispose(){timer?.cancel();url.dispose();super.dispose();}
  Future<void> start({String? path}) async {
    setState(() { busy=true; error=null; });
    try { final j=path==null?await api.submitUrl(url.text.trim()):await api.upload(path); setState(()=>job=j); timer?.cancel(); timer=Timer.periodic(const Duration(seconds:3), (_) async { try { final next=await api.getJob(j.id); if(mounted)setState(()=>job=next); if(['completed','failed','cancelled'].contains(next.status))timer?.cancel(); } catch (_) {} }); }
    catch(e){setState(()=>error=_friendlyError(e));}
    finally{setState(()=>busy=false);}
  }
  Future<void> importVideo() async { if(!ApiClient.isConfigured)return; final f=await ImagePicker().pickVideo(source:ImageSource.gallery); if(f!=null) await start(path:f.path); }
  Future<void> downloadToPhotos() async {
    setState(() { busy=true; error=null; downloadProgress=null; });
    File? temp;
    try {
      final uri=Uri.tryParse(url.text.trim());
      final uriProblem=VideoDownloadPolicy.validateUri(uri);
      if(uriProblem!=null) throw Exception(uriProblem);
      final videoUri=uri!;
      final client=http.Client();
      String? detectedMime;
      try {
        final request=http.Request('GET',videoUri);
        final response=await client.send(request).timeout(const Duration(seconds:45));
        if(response.statusCode<200 || response.statusCode>=300) throw Exception('تعذر تنزيل الفيديو من الرابط (${response.statusCode}).');
        final mime=response.headers['content-type']?.split(';').first.trim().toLowerCase();
        detectedMime=mime;
        final disposition=response.headers['content-disposition']??'';
        final filenameParam=disposition.split(';').map((part)=>part.trim()).firstWhere((part)=>part.toLowerCase().startsWith('filename*=') || part.toLowerCase().startsWith('filename='),orElse:()=> '');
        var headerName=filenameParam.isEmpty?'':filenameParam.substring(filenameParam.indexOf('=')+1).trim().replaceAll('"','');
        if(headerName.toLowerCase().startsWith("utf-8''")) headerName=headerName.substring(7);
        final urlExt=videoUri.pathSegments.isEmpty?'':VideoDownloadPolicy.extensionOf(videoUri.pathSegments.last);
        final headerExt=headerName.isEmpty?'':VideoDownloadPolicy.extensionOf(Uri.decodeComponent(headerName.trim()));
        final sourceExt=urlExt.isNotEmpty?urlExt:headerExt;
        if(!VideoDownloadPolicy.isVideoResponse(mime,sourceExt)) throw Exception('الرابط لا يعيد ملف فيديو يمكن تنزيله مباشرة. استخدم رابط ملف فيديو عام أو اختره من الصور.');
        final length=response.contentLength;
        if(length!=null && length>1024*1024*1024) throw Exception('حجم الفيديو أكبر من الحد المسموح (1 غيغابايت).');
        final ext=VideoDownloadPolicy.extensionFor(mime, sourceExt);
        temp=File('${Directory.systemTemp.path}/arabic-dub-${DateTime.now().microsecondsSinceEpoch}$ext');
        final sink=temp.openWrite(); var received=0;
        try {
          await for(final chunk in response.stream.timeout(const Duration(seconds:60))){
            received+=chunk.length;
            if(received>1024*1024*1024) throw Exception('حجم الفيديو أكبر من الحد المسموح (1 غيغابايت).');
            sink.add(chunk);
            if(length!=null && mounted) setState(()=>downloadProgress=received/length);
          }
          await sink.flush();
        } finally { await sink.close(); }
      } finally { client.close(); }
      final videoFile=temp!;
      try {
        await Gal.putVideo(videoFile.path);
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم تنزيل الفيديو إلى تطبيق الصور. اختره بعد ذلك لبدء الدبلجة.')));
      } catch (_) {
        await SharePlus.instance.share(ShareParams(files:[XFile(videoFile.path,mimeType:detectedMime)],title:'حفظ ملف الفيديو',text:'تعذّر حفظ هذه الصيغة مباشرة في الصور. اختر «حفظ في الملفات» من القائمة.'));
        if(mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('تم تنزيل الفيديو. إذا لم تقبله الصور، اختر «حفظ في الملفات» من قائمة المشاركة.')));
      }
    } catch(e) {
      if(mounted) setState(()=>error=_friendlyError(e));
    }
    finally { if(temp!=null && await temp.exists()) await temp.delete(); if(mounted) setState(() { busy=false; downloadProgress=null; }); }
  }
  String _friendlyError(Object error) {
    if(error is SocketException || error is HttpException || error is HandshakeException || error is TimeoutException || error is http.ClientException) return 'تعذر الاتصال بالخادم أو انقطع التنزيل. تحقق من الإنترنت وحاول مرة أخرى.';
    return error.toString().replaceFirst('Exception: ','');
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('عربي دَب AI'),centerTitle:true,leading:const Icon(Icons.graphic_eq_rounded,color:Color(0xffbd9cff))),body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
    const SizedBox(height:24), const Icon(Icons.translate_rounded,size:56,color:Color(0xffbd9cff)), const SizedBox(height:16), const Text('دبلج فيديوهاتك إلى العربية',textAlign:TextAlign.center,style:TextStyle(fontSize:25,fontWeight:FontWeight.bold)), const SizedBox(height:8), const Text('نزّل رابط فيديو مباشر إلى الصور، أو اختر فيديو من مكتبتك',textAlign:TextAlign.center,style:TextStyle(color:Colors.white60)),
    const SizedBox(height:28), TextField(controller:url,textDirection:TextDirection.ltr,decoration:InputDecoration(hintText:'https://example.com/video.mp4',prefixIcon:const Icon(Icons.link),suffixIcon:IconButton(icon:const Icon(Icons.content_paste),onPressed:()async{url.text=(await Clipboard.getData('text/plain'))?.text??'';}))),
    const SizedBox(height:14), FilledButton.icon(onPressed:busy?null:downloadToPhotos,icon:busy?const SizedBox(width:18,height:18,child:CircularProgressIndicator(strokeWidth:2)):const Icon(Icons.download_rounded),label:Text(busy?'جارٍ تنزيل الفيديو…':'تنزيل الفيديو إلى الصور'),style:FilledButton.styleFrom(minimumSize:const Size.fromHeight(54))),
    if(busy && downloadProgress!=null) Padding(padding:const EdgeInsets.only(top:10),child:LinearProgressIndicator(value:downloadProgress)),
    const SizedBox(height:10), OutlinedButton.icon(onPressed:busy||!ApiClient.isConfigured?null:importVideo,icon:const Icon(Icons.video_library_outlined),label:Text(ApiClient.isConfigured?'اختر فيديو من الصور وابدأ الدبلجة':'الدبلجة تحتاج ربط خادم المعالجة'),style:OutlinedButton.styleFrom(minimumSize:const Size.fromHeight(52))),
    if(!ApiClient.isConfigured) _notice('تقدر تنزيل الفيديو إلى الصور الآن. الدبلجة ستتوفر بعد ربط خادم المعالجة وإصدار تحديث للتطبيق.',const Color(0xffbd9cff)),
    if(error!=null) _notice(error!,Colors.redAccent), if(job!=null) _jobCard(),
    const SizedBox(height:26), const Text('طريقة العمل',style:TextStyle(fontSize:18,fontWeight:FontWeight.bold)), const SizedBox(height:12), const _Step(icon:Icons.graphic_eq,label:'تفريغ الكلام وتحديد المتحدثين'),const _Step(icon:Icons.translate,label:'ترجمة الحوار إلى العربية'),const _Step(icon:Icons.record_voice_over,label:'توليد صوت عربي متزامن'),
    const SizedBox(height:24), const Text('التنزيل يقبل رابط HTTPS مباشر يعيد ملف فيديو، مهما كان امتداده. روابط صفحات YouTube والمنصات الاجتماعية لا تُنزّل داخل التطبيق. الدبلجة تتطلب اتصالاً بخادم المعالجة.',style:TextStyle(color:Colors.white54,fontSize:12)),
  ])));
  Widget _jobCard(){final j=job!; final done=j.status=='completed'; return Card(color:const Color(0xff1d1c24),margin:const EdgeInsets.only(top:18),child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Text(j.status=='failed'?'تعذرت معالجة الفيديو':done?'اكتملت الدبلجة':'جارٍ تجهيز الدبلجة',style:const TextStyle(fontSize:17,fontWeight:FontWeight.bold)),const SizedBox(height:8),Text(j.message,style:const TextStyle(color:Colors.white70)),const SizedBox(height:12),LinearProgressIndicator(value:j.progress/100),const SizedBox(height:6),Text('${j.progress}% • ${j.id}',style:const TextStyle(color:Colors.white54,fontSize:11)),if(done&&j.resultUrl!=null)TextButton.icon(onPressed:()=>Navigator.push(context,MaterialPageRoute(builder:(_)=>PreviewScreen(url:'${ApiClient.base}${j.resultUrl}'))),icon:const Icon(Icons.play_arrow),label:const Text('معاينة الفيديو'))])));}
  Widget _notice(String msg,Color color)=>Container(margin:const EdgeInsets.only(top:14),padding:const EdgeInsets.all(12),decoration:BoxDecoration(color:color.withOpacity(.12),borderRadius:BorderRadius.circular(12)),child:Text(msg,style:TextStyle(color:color)));
}
class _Step extends StatelessWidget {const _Step({required this.icon,required this.label});final IconData icon;final String label;@override Widget build(BuildContext context)=>ListTile(dense:true,contentPadding:EdgeInsets.zero,leading:Icon(icon,color:const Color(0xffbd9cff)),title:Text(label));}
class PreviewScreen extends StatefulWidget {const PreviewScreen({super.key,required this.url});final String url;@override State<PreviewScreen> createState()=>_PreviewScreenState();}
class _PreviewScreenState extends State<PreviewScreen>{VideoPlayerController? controller;@override void initState(){super.initState();controller=VideoPlayerController.networkUrl(Uri.parse(widget.url))..initialize().then((_){if(mounted)setState((){});});}@override void dispose(){controller?.dispose();super.dispose();}@override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('معاينة الفيديو')),body:Center(child:controller?.value.isInitialized==true?Column(mainAxisSize:MainAxisSize.min,children:[AspectRatio(aspectRatio:controller!.value.aspectRatio,child:VideoPlayer(controller!)),IconButton(onPressed:()=>setState(()=>controller!.value.isPlaying?controller!.pause():controller!.play()),icon:Icon(controller!.value.isPlaying?Icons.pause:Icons.play_arrow))]):const CircularProgressIndicator()));}
