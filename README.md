# 照片修復室
以 Xcode 26 以上開啟 PhotoRepair.xcodeproj，選 iOS 17 以上 iPhone 模擬器，按 ⌘R。實機需在 Signing & Capabilities 選自己的 Team ，維持 Firebase 登記的 Bundle ID。

每班 90 秒。先用自然語言向 AI 描述破損位置及外觀，確認後才會排入修復。方位判斷章與破損判斷章各 $60，各自只取代一項輸入。選好後按箭頭查看合併結果，確認後才會計分。
基本修復 16 秒，種類正確省 4 秒，位置也對再省 4 秒，分支正確額外省 3 秒（最快 5 秒），連擊每次獲得 5 × 連擊數。工作站一次處理一張，加工優先。
點薄荷綠縮圖回到成品，直接交件得 30，或加強色彩 6 秒後交件得 45。交件 2、4、6 張各得一、二、三星。
點右上角商店購買永久工具。進度保存在本機。六張內建照片以 SwiftUI 疊加模擬破損，AI 只分析文字。

## AI 自然語言理解
本機專案已放入先前下載的 GoogleService-Info.plist。Firebase AI Logic 使用 Gemini Developer API，透過網路傳送玩家輸入的文字，不傳照片。請勿輸入個資。
如需重新設定或在另一台 Mac 還原：
1. 前往 https://console.firebase.google.com/ ，開啟原本的 PhotoRepair 專案。
2. 到「專案設定」→「一般」→「您的應用程式」，選取 com.photorepair.mvp 的 Apple App。下載 GoogleService-Info.plist，檔名不要加編號。
3. 將檔案放進 PhotoRepair/，與 PhotoRepairApp.swift 同層。此專案使用同步資料夾，請勿另加第二份。變更 Bundle ID 時請先在 Firebase 登錄相同的新 ID，再換對應的設定檔。
4. 在 Firebase 控制台開啟 AI Logic，確認已完成 Gemini Developer API 的設定精靈。不要將 Gemini API 金鑰寫進 App。若提示升級付費方案，請先檢查模型可用性與費用。
5. 用 Xcode 開啟專案，等待 SPM 解析 FirebaseCore 和 FirebaseAI，再按 ⌘R。正式發布前請設定 App Check、用量限制與預算提醒。
參考 https://firebase.google.com/docs/ai-logic/get-started

直接在照片下方輸入描述，按向上箭頭或鍵盤送出，核對後按「確認標記」。輸入、判讀及確認時照常倒數。各張照片可同時送出判讀，藍色縮圖表示待確認。
可在模擬器或實機測試以下句子，括號中為預期結果。
- 左上那邊像被撕掉一小塊（左上缺失）
- 右下角好像被貓爪劃了幾道（右下磨損）
- 左下有一堆像雪花的黑白小點（左下噪聲）
- 右上角破損（缺失，未指定分支）

RepairAssistant.swift 透過 Firebase AI Logic、Gemini 和 JSON Schema 取得結構化分類，遊戲再檢查可用位置。模型可能誤判，請在確認前修改文字並重新判讀。

## 首頁圖鑑
點相框查看破損外觀、可能分支及描述範例，右下角提供教學。點分支切換示意圖。每班 6 張照片，每類最多有一種未知分支。同類的探索目標跨局不變，直到解鎖。整體褪色不需指定方位，其餘照片必須提供方位。分支答錯和未指定的工時相同，不影響交件金額。
圖鑑項目集中在 Gallery.swift 的 Specimen.catalog。分支定義及時間計算在 Branch.swift。要加入隨機委託，需同步擴充 Game.swift 的 Damage、PhotoView.swift 的標籤與繪圖，以及 RepairAssistant.swift 的模型輸出選項和分類說明。

## 需求與加工
點標題旁的「需求」查看目前可用的描述方式。買自動上色機（$80）後，試著輸入「右下角有幾條刮痕，修好後幫我補色」。確認預約後，修復結束會自動排隊加工 6 秒，交件收入 $45。

## 模擬器首次驗證
若收到 401 或 Firebase App Check token is invalid，請保留 App Check 驗證並登記測試裝置。
1. PhotoRepair 的 Run 已啟用 -FIRDebugEnabled。先選 iPhone 模擬器。
2. 以 Debug 執行模擬器，送出測試描述，在 Xcode Console 搜尋 App Check debug token。只複製引號內的權杖，不要分享、提交 Git 或寫入程式。
3. 到 Firebase Console → App Check → Apps，找到 com.photorepair.mvp，按 ⋮ → Manage debug tokens → Add debug token，取名並貼上權杖後儲存。
4. 使用同一台模擬器重新執行，輸入「右下有幾條刮痕」。預期回傳右下、磨損。不同模擬器可能需要各自登記。
僅 Debug 模擬器使用偵錯提供者。實機使用 SDK 預設 DeviceCheck，須在 Firebase 專案中設定對應提供者。
https://firebase.google.com/docs/app-check/ios/debug-provider

## 本局統計
時間到或六張全部交件後自動開啟。總覽分列交件基本費、上色加價、連擊獎金及三種準確度。收入是本局賺取總額，不扣商店支出。分支只統計有作答的照片，位置不計整體褪色。明細保留每張原照、答案、標記、排程工時、結束狀態與交件費。回首頁後可點「上局統計」重看，開新局後替換。
剩餘 10 秒起進度條變紅。自動交件機（$120）只在時間歸零時生效，將可交付及已完成上色的成品按 $30、$45 全額交件。未購買時按 $15、$22.50 結算。尚在排隊上色或上色中的照片只計基本修復半價 $15。
破損判斷章（$60）只可點選大類。另付 $100 購買分支升級後，可從大類選單指定分支。AI 文字描述分支不需購買工具。

## 探索圖鑑
起始公開缺角、細刮痕、黑白雜點及局部泛白。每類隨機挑一個未知分支，跨班保留。玩家用文字描述，Gemini 辨識出正確分支並由玩家確認標記時解鎖。方位另計分。只答大類不解鎖。該類下一個未知分支從下一班開始出現。破損判斷章升級只列出已發現分支。解鎖進度跟隨本機存檔，更新前已開始的班次保留原照片，新抽取規則從下一班生效。

未知分支的「試過的描述」保留最近 10 句已確認但未命中該分支的 AI 輸入，依實際破損分組，重複句移至最前。只保存在本機，解鎖後仍保留。圖鑑頁最下方會一起顯示首次解鎖原句和之前的嘗試。純印章與只在本機解析的方位不記錄。

在首頁左下角點「重置進度」，再按「確認重置」會清除目前玩家的進度及歷史紀錄，登入帳號也會同步重置並回到初始狀態，無法復原。

## 期末功能驗收

1. 在 Firebase 控制台的 Authentication → Sign-in method 啟用 Email/Password 並儲存。用「註冊」建立測試帳號，再從首頁帳號選單登出並登入。訪客可獨立遊玩。缺少設定檔時仍能進入訪客模式，雲端登入和 Gemini 需要有效設定。模擬器若強制執行 App Check，請在 Firebase 的相同 App 登錄該模擬器輸出的偵錯符記，請勿提交符記。
2. 在修復室輸入位置、外觀及補色需求，檢查 Gemini 判讀和藍色縮圖。AI 程式位於 RepairAssistant.swift。
3. Accounts.swift 使用 SwiftData 的 PlayerSave 及 ShiftLog。首次使用訪客時會匯入舊版 studio 存檔，成功寫入後才移除舊資料。完成兩局後在歷史紀錄查看各局報表。不同 Firebase UID 和訪客進度分開，登入後可同步至 Cloud Firestore。
4. Guidance.swift 的五個 TipKit 提示會依圖鑑、輸入、判讀完成、交件、商店等情境出現。
5. 第三方套件 ConfettiSwiftUI 2.0.3 以本機 Swift Package 納入，原始碼和授權在 Packages/ConfettiSwiftUI。解鎖分支及三星結算時會灑彩紙。來源 https://github.com/simibac/ConfettiSwiftUI
6. 在 Xcode 的 Product → Scheme → Edit Scheme → Run → Options → App Language 選英文或繁體中文後重跑，查看 Localizable.xcstrings 對應的介面。
7. 在結算與歷史報表查看 ShiftReport.swift 的 Swift Charts 圖表。

公開分享請使用排除 GoogleService-Info.plist 的版本。下載者須加入自己的 Firebase 設定檔。

## 跨裝置存檔

使用同一 Firebase 專案的 Cloud Firestore 標準版 (default) 資料庫，建立時選正式模式。在「規則」發布 firestore.rules。已有規則時只合併 repairSaves 的 match 區段，檢查是否有其他廣泛放行的萬用規則。不能允許其他帳號讀寫。若強制 App Check，每個模擬器需登記自己的偵錯符記。

CloudSave.swift 透過 Firestore REST API 以 Firebase Auth ID token 存取 repairSaves/{uid}，每個帳號一份壓縮存檔。保存遊戲狀態與最近 30 班報表，單筆壓縮上限 900000 bytes。玩家確認的描述也會上傳，請勿輸入個資。訪客不會同步或自動合併至帳號。未送出的文字、等待中的 AI 回應及尚未確認的標記不會轉移。

登入、回到前景、暫停、登出、遊戲重要操作與局中每 15 秒會嘗試同步。離線時保留本機進度，連線後可點首頁或暫停頁的同步狀態重試。換機前先暫停，確認已同步，再到另一台登入相同帳號，核對班次、剩餘時間、錢包與圖鑑。請避免同時遊玩。若雙方都修改過，選擇一份覆蓋另一份，不會把金額相加。移除 App 前先確認同步成功。

## 復古底片工作室版

FilmKit.swift 繪製相機、木架、紙膠帶、底片與方格紙。首頁左下角「設定」可切換音效（預設關閉）及重置進度。stamp.wav、coins.wav、flip.wav 為程式合成短音。點圖鑑相框後可滑動照片切換分支。工作桌底片中的時鐘代表距離照片到件的秒數。藍色縮圖表示 Gemini 已判讀，切回該照片確認。

回復舊版時使用另存的 BeforeRetro.zip，解壓到獨立目錄，沿用同一份 GoogleService-Info.plist 和 Bundle ID。不要將兩版原始檔混在一起。版本備份僅保存專案，不會回溯已同步的遊戲進度。

自動確認章（120 金幣）會在送出描述及印章後，對已知且分支和方位都正確的照片自動確認，整體褪色沿用整張判定。未知分支仍須手動確認。

登入頁下方或首頁設定 → 語言可切換繁體中文、English、跟隨系統。偏好儲存在此裝置，與帳號進度分開。
