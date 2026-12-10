import 'dart:async';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:flutter_whisper_ggml/flutter_whisper.dart';
import 'package:record/record.dart';

Future<String?> voiceInput(BuildContext context,String language) =>
  showDialog<String>(context:context,barrierDismissible:false,builder:(_)=>_VoiceDialog(language:language));

class _VoiceDialog extends StatefulWidget {
  final String language;
  const _VoiceDialog({required this.language});
  @override State<_VoiceDialog> createState()=>_VoiceDialogState();
}
class _VoiceDialogState extends State<_VoiceDialog>{
  final recorder=AudioRecorder();
  final transcript=TextEditingController();
  String? modelPath,error;
  Directory? temp;
  Timer? limit;
  bool busy=false, recording=false;
  String t(String en,String ru,String uz)=>widget.language=='ru'?ru:widget.language=='uz'?uz:en;
  Future<void> model() async {
    setState(()=>busy=true);
    try{
      final f=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['bin'],withData:false);
      if(f==null||!mounted)return;
      final picked=f.files.single;
      if(picked.path==null||picked.size<1000000||picked.size>800000000)throw const FormatException('Model size');
      setState(()=>modelPath=picked.path);
    }catch(_){if(mounted)setState(()=>error='Model file unavailable');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> transcribe(String audio) async {
    final session=await FlutterWhisper.load(modelPath:modelPath!,config:const WhisperModelConfig(useGpu:false));
    try{
      final result=await session.transcribeFile(audio);
      if(mounted)setState(()=>transcript.text=result.text);
    }finally{await session.dispose();}
  }
  Future<void> fromFile() async {
    if(busy||recording||modelPath==null)return;
    setState(()=>busy=true);
    try{
      final f=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['wav','mp3'],withData:false);
      if(f==null)return;
      final picked=f.files.single;
      if(picked.path==null||picked.size>20000000)throw const FormatException('Audio size');
      await transcribe(picked.path!);
    }catch(_){if(mounted)setState(()=>error='Local transcription failed');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> start() async {
    if(busy||recording||modelPath==null)return;
    setState(()=>busy=true);
    try{
      if(!await recorder.hasPermission())throw StateError('Microphone permission');
      temp??=await Directory.systemTemp.createTemp('ingenium_voice_');
      await recorder.start(const RecordConfig(encoder:AudioEncoder.wav,sampleRate:16000,numChannels:1),path:'${temp!.path}/dictation.wav');
      if(mounted){setState(()=>recording=true);limit=Timer(const Duration(seconds:60),()=>unawaited(stop()));}
    }catch(_){if(mounted)setState(()=>error='Microphone unavailable');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> stop() async {
    if(busy||!recording)return;
    limit?.cancel();
    setState(()=>busy=true);
    try{
      final path=await recorder.stop();
      if(mounted)setState(()=>recording=false);
      if(path!=null)await transcribe(path);
    }catch(_){if(mounted)setState(()=>error='Recording or transcription failed');}
    finally{
      try{if(temp!=null&&await temp!.exists())await temp!.delete(recursive:true);}catch(_){}
      temp=null;
      if(mounted)setState(()=>busy=false);
    }
  }
  @override void dispose(){
    limit?.cancel();
    final dir=temp;
    unawaited(() async {try{await recorder.dispose();}finally{if(dir!=null&&await dir.exists())await dir.delete(recursive:true);}}().catchError((Object _){}));
    transcript.dispose();super.dispose();
  }
  @override Widget build(BuildContext context)=>PopScope(canPop:!busy&&!recording,child:AlertDialog(
    title:Text(t('Offline voice input','Офлайн голосовой ввод','Oflayn ovozli kiritish')),
    content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text(t('Choose a local multilingual Whisper GGML .bin model. No audio upload.','Выберите локальную многоязычную модель Whisper GGML .bin. Аудио не отправляется.','Mahalliy Whisper GGML .bin modelini tanlang. Audio yuborilmaydi.')),
      OutlinedButton(onPressed:busy||recording?null:model,child:Text(modelPath==null?'GGML model':modelPath!.split(Platform.pathSeparator).last)),
      FilledButton.icon(onPressed:busy||modelPath==null?null:recording?stop:start,icon:Icon(recording?Icons.stop:Icons.mic),label:Text(recording?t('Stop (60 s max)','Стоп (до 60 с)','To‘xtatish (60 s)'):t('Record','Записать','Yozish'))),
      TextButton(onPressed:busy||recording||modelPath==null?null:fromFile,child:const Text('WAV / MP3')),
      if(busy)const LinearProgressIndicator(),
      if(error!=null)Text(error!),
      TextField(controller:transcript,enabled:!busy&&!recording,maxLines:4),
    ])),
    actions:[
      TextButton(onPressed:busy||recording?null:()=>Navigator.pop(context),child:Text(t('Cancel','Отмена','Bekor qilish'))),
      FilledButton(onPressed:busy||recording?null:()=>Navigator.pop(context,transcript.text.trim()),child:Text(t('Use text','Вставить текст','Matnni qo‘llash'))),
    ],
  ));
}

class SpeakText extends StatefulWidget {
  final String text,language;
  const SpeakText({super.key,required this.text,required this.language});
  @override State<SpeakText> createState()=>_SpeakTextState();
}
class _SpeakTextState extends State<SpeakText>{
  final tts=FlutterTts();
  bool busy=false;
  Future<void> speak() async {
    if(busy)return;
    setState(()=>busy=true);
    try{
      final lang=widget.language;
      if(Platform.isAndroid){
        final voices=await tts.getVoices as List;
        final candidates=voices.whereType<Map>().where((v)=>
          v['locale'].toString().toLowerCase().split(RegExp('[-_]')).first==lang &&
          v['network_required'].toString()=='false' &&
          !v['features'].toString().contains('notInstalled')).toList();
        if(candidates.isEmpty)throw StateError('No verified offline voice');
        final v=candidates.first;
        if(await tts.setVoice({'name':v['name'].toString(),'locale':v['locale'].toString()})!=1)throw StateError('Voice selection failed');
      }else if(Platform.isWindows){
        final locale={'ru':'ru-RU','uz':'uz-UZ','en':'en-US'}[lang]??'en-US';
        if(await tts.isLanguageAvailable(locale)!=true)throw StateError('No installed voice');
        await tts.setLanguage(locale);
      }else{throw UnsupportedError('Platform');}
      await tts.setSpeechRate(0.45);
      await tts.awaitSpeakCompletion(true);
      final text=widget.text;
      await tts.speak(text.length>3000?text.substring(0,3000):text);
    }catch(_){if(mounted)ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Offline voice unavailable. Install a matching system voice.')));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override void dispose(){unawaited(tts.stop().then<void>((_){}).catchError((Object _){}));super.dispose();}
  @override Widget build(BuildContext context)=>Row(mainAxisSize:MainAxisSize.min,children:[
    IconButton(tooltip:'Read aloud',onPressed:busy||widget.text.isEmpty?null:speak,icon:const Icon(Icons.volume_up)),
    IconButton(tooltip:'Stop',onPressed:busy?()async{await tts.stop();if(mounted)setState(()=>busy=false);}:null,icon:const Icon(Icons.stop)),
  ]);
}
