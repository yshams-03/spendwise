const sampleBankMessages = [
  'Your Debit Card **2155 had a Successful transaction of EGP 115.00 @ADWY KAMAL MOHAMED,your available bal.EGP4997.46 for lost/stolen card call 19700',
  'IPN transfer sent with amount of EGP 20.00 from 5183 on 07/07 at 05:32 PM. Ref# 484bed07. For more details call 19700.',
  'Your Debit Card **2155 had a Successful transaction of EGP 332.00 @Talabat,your available bal.EGP5132.96 for lost/stolen card call 19700',
  'Your Debit Card **2155 had a Successful transaction of EGP 530.50 @SPINNEYS THE GRAY MALL,your available bal.EGP5464.96 for lost/stolen card call 19700',
  'Your Debit Card **2155 had a Successful transaction of EGP 304.49 @Talabat,your available bal.EGP5995.46 for lost/stolen card call 19700',
  'تم خصم 153 EGP  من بطاقة المدفوعة مقدما رقم 6956  عند PAYMOB-*Bazar rally    AL  يوم 02/07/26  الساعه ٢٢:٤٤  المتاح 9861.13EGP  للمزيد إتصل ب ١٩٦٢٣',
  'تم إضافة تحويل لحظي لبطاقتكم مسبقة الدفع بمبلغ 10000.00 جم من YASSIN AHMED FOUAD SHAMSELDIN MOUSTAFA رقم مرجعي 937478492117 يوم 07-02 الساعة 15:59 للمزيد اتصل بـ 19623',
  'تم إضافة تحويل لحظي لبطاقتكم مسبقة الدفع بمبلغ 60.00 جم من YASSIN AHMED FOUAD SHAMSELDIN MOUSTAFA رقم مرجعي 106309771520 يوم 06-29 الساعة 16:24 للمزيد اتصل بـ 19623',
  'عميلنا العزيز، سيتم إجراء تحديثات على أنظمتنا يوم السبت 13 يونيو من الساعة 3 صباحًا إلى 8 صباحًا، وخلال هذه الفترة ستتأثر كافة الخدمات المتعلقة ببطاقات الخصم المباشر والبطاقات المدفوعة مقدمًا.',
];
