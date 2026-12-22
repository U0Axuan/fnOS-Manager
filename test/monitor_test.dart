import 'package:flutter_test/flutter_test.dart';
import 'package:fnos_manager/client.dart';
import 'package:fnos_manager/monitor.dart';
import 'package:fnos_manager/demo.dart';

void main(){
  test('session isolation and missing metrics',(){
    final m=Monitor();
    for(int i=0;i<127;i++){m.add(demoData,30);}
    expect(m.samples.length,120);
    expect(m.samples.last.values['内存'],37.5);
    expect(m.samples.last.values['接收'],2048);
    m.add({'网络':{'ifs':[{'receive':7},{'transmit':8}]}},30);
    expect(m.samples.last.values,isEmpty);
    m.clear();expect(m.samples,isEmpty);expect(m.latest,isEmpty);
  });
  test('alerts require repeated CPU pressure and detect capacity and temperature',(){
    final m=Monitor();
    final frame={'CPU':{'cpu':{'busy':95}},'空间容量':{'fssizeStor':100,'frsizeStor':10},
      '磁盘读写':{'disk':[{'temp':56,'name':'sdb'}]}};
    m.add(frame,30);expect(m.alerts(),hasLength(2));
    m.add(frame,30);m.add(frame,30);expect(m.alerts(),hasLength(3));
    m.add({},30);expect(m.alerts(),isEmpty);
  });
  test('read-only disk methods omit identifiers and never request wakeup',(){
    expect(diskQuery('sda',false),{'req':'stor.diskHealth','disks':['sda'],'wakeup':false});
    expect(diskQuery('nvme0n1',true),{'req':'stor.diskSmart','disk':'nvme0n1','wakeup':false});
    expect(()=>diskQuery('../sda',true),throwsFormatException);
    expect(diskReport({'diskStandby':true}),contains('休眠'));
    expect(diskReport({'serial':'hidden','token':'hidden','powerOnHours':12}), '通电小时  12');
    expect(diskReport({'errno':1,'health':'正常'}),isNot(contains('正常')));
  });
}
