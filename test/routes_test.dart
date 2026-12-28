import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/client.dart';
import 'package:fnos_manager/routes.dart';

class RouteFake extends Client{
  RouteFake(this.key);
  final String key;
  String? opened;
  @override
  String get identity=>key;
  @override
  Future<void> open(String address)async{opened=address;}
}
void main(){
  for(final match in [true,false]){
    test('only use verified alternate connection $match',()async{
      final primary=RouteFake('A'),local=RouteFake(match?'A':'B');
      final selected=await preferred(primary,'https://nas.example',{'lan':'https://home.example','key':'A'},null,create:()=>local);
      expect(selected,match?local:primary);
      expect(local.closed,!match);
      expect(primary.opened,match?null:'https://nas.example');
      local.close();primary.close();
    });
  }
}
