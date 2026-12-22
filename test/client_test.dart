import "package:flutter_test/flutter_test.dart"; void main(){test("https",(){expect(Uri.parse("https://example.org").scheme,"https");});}
