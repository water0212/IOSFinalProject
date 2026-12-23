import TipKit
import SwiftUI

struct ExploreTip: Tip {
    var title: Text { Text(L("從圖鑑開始")) }
    var message: Text? { Text(L("點相框比較分支。描述未知破損並確認答對，就能解鎖教學。")) }
    var image: Image? { Image(systemName: "photo.stack") }
}
struct InputTip: Tip {
    var title: Text { Text(L("先說位置，再說外觀")) }
    var message: Text? { Text(L("例如「左上有一條細刮痕」。送出後可切換照片。")) }
}
struct ResultTip: Tip {
    var title: Text { Text(L("藍色縮圖等你確認")) }
    var message: Text? { Text(L("點回藍色照片，核對 AI 判讀後按確認標記。")) }
}
struct DeliveryTip: Tip {
    var title: Text { Text(L("修好了，記得交件")) }
    var message: Text? { Text(L("選綠色縮圖交件，或上色再交件。逾時可能只剩半價。")) }
}
struct ShopTip: Tip {
    var title: Text { Text(L("可以買第一枚印章了")) }
    var message: Text? { Text(L("點右上角商店，選擇方位或破損判斷章。")) }
}
