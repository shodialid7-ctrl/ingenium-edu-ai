import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'document_core.dart';

Future<String?> pickDocumentText() async {
  final selection=await FilePicker.platform.pickFiles(type:FileType.custom,allowedExtensions:['pdf','docx','txt'],allowMultiple:false,withData:false);
  if(selection==null)return null;
  final picked=selection.files.single;
  if(picked.size>DocumentCore.maxBytes||picked.path==null)throw const FormatException('File size or path');
  final file=File(picked.path!);
  final output=BytesBuilder(copy:false);
  await for(final chunk in file.openRead()){
    if(output.length+chunk.length>DocumentCore.maxBytes)throw const FormatException('File size limit');
    output.add(chunk);
  }
  return DocumentCore.extract(picked.name,output.takeBytes());
}

class DocumentView extends StatefulWidget {
  final String language;
  const DocumentView({super.key,required this.language});
  @override State<DocumentView> createState()=>_DocumentViewState();
}
class _DocumentViewState extends State<DocumentView>{
  String contents='', query='';
  bool busy=false;
  String? error;
  String t(String en,String ru,String uz)=>widget.language=='ru'?ru:widget.language=='uz'?uz:en;
  Future<void> open() async {
    setState(()=>busy=true);
    try{
      final result=await pickDocumentText();
      if(mounted&&result!=null)setState((){contents=result;query='';error=null;});
    }catch(_){if(mounted)setState(()=>error=t('Cannot extract text. Check file format, size and encryption.','Не удалось извлечь текст. Проверьте формат, размер и защиту файла.','Matn ajratilmadi. Fayl formati, hajmi va himoyasini tekshiring.'));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context){
    final matches=query.trim().isEmpty?contents:contents.split('\n').where((line)=>line.toLowerCase().contains(query.trim().toLowerCase())).join('\n');
    final theme=Theme.of(context);
    return ListView(padding:const EdgeInsets.all(24),children:[
      Text(t('Offline documents','Локальные документы','Mahalliy hujjatlar'),style:theme.textTheme.headlineMedium?.copyWith(fontWeight:FontWeight.w700)),
      const SizedBox(height:6),
      Text(t('Read and search your study materials.','Читайте и ищите информацию в учебных материалах.','O‘quv materiallarini o‘qing va qidiring.')),
      const SizedBox(height:20),
      Card(child:Padding(padding:const EdgeInsets.all(24),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Icon(Icons.folder_open_outlined,size:40,color:theme.colorScheme.primary),
        const SizedBox(height:12),
        Text('PDF · DOCX · TXT · 5 MB',style:theme.textTheme.titleLarge),
        const SizedBox(height:8),
        Text(t('Files are processed on this device. No AI request is made.','Файлы обрабатываются на устройстве. Запросы к ИИ не отправляются.','Fayllar qurilmada qayta ishlanadi. AI so‘rovi yuborilmaydi.')),
        const SizedBox(height:16),
        FilledButton.icon(onPressed:busy?null:open,icon:const Icon(Icons.upload_file),label:Text(t('Open document','Открыть документ','Hujjatni ochish'))),
        if(busy)...[const SizedBox(height:12),const LinearProgressIndicator()],
        if(error!=null)Padding(padding:const EdgeInsets.only(top:12),child:Text(error!,style:TextStyle(color:theme.colorScheme.error))),
      ]))),
      if(contents.isNotEmpty)...[
        const SizedBox(height:16),
        Card(child:Padding(padding:const EdgeInsets.all(20),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Row(children:[
            Expanded(child:Text(t('Document text','Текст документа','Hujjat matni'),style:theme.textTheme.titleLarge)),
            IconButton(tooltip:t('Close document','Закрыть документ','Hujjatni yopish'),onPressed:busy?null:()=>setState((){contents='';query='';error=null;}),icon:const Icon(Icons.close)),
          ]),
          const SizedBox(height:12),
          TextField(key:ValueKey(contents),onChanged:(v)=>setState(()=>query=v),decoration:InputDecoration(prefixIcon:const Icon(Icons.search),labelText:t('Find text','Поиск текста','Matn qidirish'))),
          const SizedBox(height:16),
          SelectableText(matches.isEmpty?t('No matches','Совпадений нет','Natija yo‘q'):matches,style:theme.textTheme.bodyLarge?.copyWith(height:1.6)),
        ]))),
      ],
    ]);
  }
}
