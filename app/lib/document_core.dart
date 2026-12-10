import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:pdfrx/pdfrx.dart';
import 'package:xml/xml.dart';

class _BoundedSink implements Sink<List<int>> {
  final bytes=BytesBuilder(copy:false);
  @override void add(List<int> data){
    if(bytes.length+data.length>4000000)throw const FormatException('DOCX XML exceeds limit');
    bytes.add(data);
  }
  @override void close(){}
}

class DocumentCore {
  static const maxBytes=5000000, maxText=100000;
  static Future<String> extract(String name, Uint8List bytes) async {
    if(bytes.isEmpty||bytes.length>maxBytes)throw const FormatException('File size limit');
    final ext=name.split('.').last.toLowerCase();
    String result;
    switch(ext){
      case 'txt':
        result=utf8.decode(bytes);
        break;
      case 'docx':
        final xml=XmlDocument.parse(utf8.decode(_wordXml(bytes)));
        const ns='http://schemas.openxmlformats.org/wordprocessingml/2006/main';
        result=xml.findAllElements('p',namespace:ns).map((p)=>p.findAllElements('t',namespace:ns).map((t)=>t.innerText).join()).join('\n');
        break;
      case 'pdf':
        await pdfrxFlutterInitialize();
        final doc=await PdfDocument.openData(bytes);
        try{
          if(doc.pages.length>100)throw const FormatException('PDF page limit');
          final out=StringBuffer();
          for(final page in doc.pages){
            final text=await page.loadText();
            out.writeln(text?.fullText??'');
            if(out.length>maxText)throw const FormatException('Text size limit');
          }
          result=out.toString();
        }finally{await doc.dispose();}
        break;
      default:
        throw const FormatException('Unsupported format');
    }
    result=result.trim();
    if(result.isEmpty||result.length>maxText)throw const FormatException('No text or text size limit');
    return result;
  }

  // Read only the required ZIP member; never extract to the filesystem.
  static Uint8List _wordXml(Uint8List bytes){
    final d=ByteData.sublistView(bytes);
    int u16(int i)=>d.getUint16(i,Endian.little);
    int u32(int i)=>d.getUint32(i,Endian.little);
    int end=-1;
    for(int i=bytes.length-22;i>=0&&i>=bytes.length-65557;i--){
      if(u32(i)==0x06054b50&&i+22+u16(i+20)==bytes.length){end=i;break;}
    }
    if(end<0||u16(end+4)!=0||u16(end+6)!=0||u16(end+8)!=u16(end+10))throw const FormatException('Unsupported ZIP');
    final count=u16(end+10), size=u32(end+12), start=u32(end+16);
    if(count>1000||start+size>end)throw const FormatException('ZIP directory limit');
    int pos=start;
    for(int j=0;j<count;j++){
      if(pos+46>start+size||u32(pos)!=0x02014b50)throw const FormatException('Invalid ZIP directory');
      final flags=u16(pos+8), method=u16(pos+10), packed=u32(pos+20), unpacked=u32(pos+24);
      final n=u16(pos+28), extra=u16(pos+30), comment=u16(pos+32), offset=u32(pos+42);
      final next=pos+46+n+extra+comment;
      if(next>start+size)throw const FormatException('Invalid ZIP entry');
      final name=utf8.decode(bytes.sublist(pos+46,pos+46+n),allowMalformed:true);
      if(name=='word/document.xml'){
        if((flags&1)!=0||unpacked>4000000||offset+30>start||u32(offset)!=0x04034b50||u16(offset+8)!=method||(u16(offset+6)&1)!=0)throw const FormatException('Invalid Word XML entry');
        final data=offset+30+u16(offset+26)+u16(offset+28);
        if(data+packed>start)throw const FormatException('Invalid ZIP data');
        final part=Uint8List.sublistView(bytes,data,data+packed);
        if(method==0){
          if(packed!=unpacked)throw const FormatException('ZIP size mismatch');
          return part;
        }
        if(method!=8)throw const FormatException('Unsupported compression');
        final sink=_BoundedSink();
        final decoder=ZLibDecoder(raw:true).startChunkedConversion(sink);
        for(int i=0;i<part.length;i+=1024){
          final stop=(i+1024).clamp(0,part.length).toInt();
          decoder.add(Uint8List.sublistView(part,i,stop));
        }
        decoder.close();
        if(sink.bytes.length!=unpacked)throw const FormatException('ZIP size mismatch');
        return sink.bytes.takeBytes();
      }
      pos=next;
    }
    throw const FormatException('Word document text missing');
  }
}
