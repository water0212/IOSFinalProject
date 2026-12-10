# 檔案修復室

原生 SwiftUI MVP。玩家檢查進件照片，用自然語言標記破損，由工作站修復。交件收入可以購買印章和破損熱點預覽。

## 在 Mac 上試玩

需要 Xcode 16.2 以上、iOS 17 以上的模擬器和 XcodeGen。可用 Homebrew 安裝 XcodeGen。

```sh
brew install xcodegen
xcodegen generate
open PhotoRepair.xcodeproj
```

選擇 iPhone 模擬器、等待 Swift Package Manager 下載依賴，再按 Run。未放入 Firebase 設定時會直接進入離線試玩。本機文字規則支援繁中和英文的破損關鍵字與方位，例如「右上角有缺失」或 “missing piece in the top right”。

一班 90 秒。點選佇列中的照片並打開檢查。工作站會在照片進件至少 8 秒後開始修復，標記要在開始前送出。種類正確可省 4 秒，位置也正確則共省 8 秒。修復後交付可收 30 元，排入黑白加工後可收 45 元。加工與修復使用同一個工作站，加工預約優先於下一張修復。買印章可以改用選單標記。買破損熱點後，可以看見待修照片的破損方位，也可以從佇列直接下標記。班次結算後，餘額及升級帶到下一班。

## 啟用登入與 Gemini

1. 在 Firebase 專案新增 iOS App，使用 `project.yml` 裡的 Bundle ID `com.photorepair.mvp`，或先換成自己的 ID。
2. 在 Authentication 啟用 Email/Password。從 Firebase Console 設定 Firebase AI Logic，選 Gemini Developer API。
3. 下載 iOS 的 `GoogleService-Info.plist`，放在 `PhotoRepair/`，再執行 `xcodegen generate`。啟動後會顯示登入／註冊，送出標記時使用 Gemini 2.5 Flash。Firebase 服務需在網路可用且專案配額允許時運作。

Gemini 只收到玩家輸入的文字與支援的破損分類。盤面、答案、計時及收費由本機規則決定。修復效果由程式移除照片上的破損圖層，黑白加工使用 SwiftUI 影像飽和度。登入帳號的存檔保存在該裝置的 SwiftData。

## 課程功能

- Firebase AI Logic 與 Firebase Authentication
- SwiftData 帳號存檔
- TipKit 的開圖與印章提示
- SPM 的 ConfettiSwiftUI 升級動畫，須確認套件沒有出現在課堂範例
- 繁體中文和英文介面
- Swift Charts 班次結算

試玩素材取自 Unsplash 的公開照片。各照片 ID 依畫面編號排列：`1470770841072-f978cf4d019e`、`1500530855697-b586d89ba3ee`、`1470071459604-3b5ec3a7fe05`、`1501785888041-af3ef285b470`、`1470252649378-9c29740c9fa8`、`1441974231531-c6227db76b6e`。
