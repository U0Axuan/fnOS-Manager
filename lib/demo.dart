// Synthetic fixtures only. Never use a network connection in preview mode.
const demoData = <String,Map<String,dynamic>>{
  '主机':{'hostName':'Studio NAS'},
  '系统版本':{'trimVersion':'1.2.1202'},
  '运行时间':{'uptime':188400},
  'CPU':{'cpu':{'name':'Demo CPU','core':4,'temp':46,'busy':{'all':23}}},
  '内存':{'mem':{'total':8589934592,'used':3221225472}},
  '网络':{'ifs':[{'name':'eth0','receive':2048,'transmit':640}]},
  'GPU':{'gpu':[{'device':'Demo Graphics','busy':12}]},
  '磁盘读写':{'disk':[{'name':'sda','temp':36,'read':4096,'write':0}]},
  '物理磁盘':{'disk':[{'name':'sda','type':'SSD','size':549755813888}]},
  '存储信息':{'array':[{'mountpoint':'/vol1','frsize':201863462912}]},
  '空间容量':{'frsizeSys':42749672960,'fssizeStor':536870912000,'frsizeStor':201863462912},
};

const groups=<String,List<String>>{
  '概览':['CPU','内存','空间容量','网络','运行时间','主机','系统版本'],
  '硬件':['CPU','内存','GPU','网络'],
  '存储':['空间容量','磁盘读写','物理磁盘','存储信息'],
};
