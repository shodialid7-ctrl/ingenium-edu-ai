/// Bounds retained chat text and count, both in memory and on disk.
/// The newest messages are retained; history is not automatically sent to AI.
class ChatHistory {
  static const maxMessages=100;
  static const maxCharacters=500000;
  static List<String> bounded(Iterable<String> input) {
    final tail=input.toList();
    final result=<String>[];
    var remaining=maxCharacters;
    for(final message in tail.reversed.take(maxMessages)){
      if(message.isEmpty)continue;
      if(remaining<=0)break;
      if(message.length>remaining){
        if(result.isNotEmpty)break;
        result.add(message.substring(0,remaining));
        break;
      }
      result.add(message);
      remaining-=message.length;
    }
    return result.reversed.toList();
  }
}
