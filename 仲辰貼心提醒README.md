# Art Platform 
仲辰的貼心提醒
這次專案打算做的是一個美術平台能丟自己作品上去並透過討論區和評價以及個人喜好做推算篩選 還會多開一些部分給區域的聊天或是私人的討論區像是美術課作業上傳地方
現在仍缺許多 分工的部分看要怎麼分配 介面設計的部分可能就要先麻煩冠呈跟喬琳 可能看用Figma之類的工具用上傳頁面、瀏覽頁面、留言區、聊天室的部分畫面  程式的部分我個人因為Firebase跟登入都我架的，我可以用部分「圖片上傳 + 分類 + 標籤」

我想分一個大的標題是美術種類（素描、油畫、電繪）然後再分小標（＃我推的孩子 ＃有馬佳奈 等等） 然後下面可評價 留言等等  搜索設定（關聯性、評價）

另外有人要負責聊天室/私訊：這塊可以獨立開發晚點再加入就好
評分 + 搜尋篩選可能也一個人用這比較快


大概這樣吧其實我也還沒做尚未確定好要怎麼分
如果有任何意見或是不想做這個或是不會用可以再跟我講
真要改也能即時改
也可以帶電腦去學餐搞

下面給一下設定教學
## 環境需求

在開始之前，請先在自己的電腦上安裝好：

- Flutter SDK(https://docs.flutter.dev/get-started/install)
- 若要測試 iOS：需要 Mac + Xcode
- 若要測試 Android：需要 Android Studio（要有 Android SDK） (https://developer.android.com/studio)

安裝完成後確認下環境沒問題就能pull了：


按下鍵盤 Win + R，輸入 powershell 並按 Enter。
貼上執行：

```bash
flutter doctor
```
只要都有打勾就可以了


## 取得專案

# 1. 自動前往桌面如果你要自己改地方也可以
```bash
cd "$env:USERPROFILE\Desktop"
```


# 2. 下載專案到桌面
```bash
git clone https://github.com/uaamagician/art-platform.git
```

# 3. 進入專案下載
```bash
cd art-platform
flutter pub get
```
第三步：開啟專案（二選一）
看你習慣用哪個編譯器
VS Code：
打開 VS Code，點選左上角 File → Open Folder...
選 art-platform 就好
Android Studio：
打開 Android Studio，點選 Open
選桌面上的 art-platform 資料夾


```bash
git clone https://github.com/uaamagician/art-platform.git
cd art-platform
flutter pub get
```

## 之後每次 pull 完要做的事

每次 `git pull` 下來之後，**先跑一次 `flutter pub get`** 再 `flutter run`，不然可能會噴找不到套件的錯：

```bash
git pull
flutter pub get
```

這次更新新增了三個套件（`file_picker`、`share_plus`、`url_launcher`），沒 `pub get` 一定會編譯失敗。
新套件第一次 build 會比較久（要下載原生的東西，Android 大概要好幾分鐘，網路慢的話更久），不是當機，等它跑完就好。

另外兩件事：

- 現在**發文一定要帶 `isNsfw` 和 `isAiGenerated` 兩個欄位**（成人內容 / AI 生成標籤），沒帶的話 Firestore 會直接拒絕。如果你們有自己寫發文功能要記得加。
- 我改過 Firestore / Storage 的安全規則（`firestore.rules`、`storage.rules`），已經部署上去了。如果你要新增自己的 collection（例如群組、委託），資料庫規則要跟我說一聲我幫你加，不然會 `permission-denied`。

## 資料庫（Firebase）

這專案都用我 Firebase（Authentication、Firestore、Storage），設定檔在專案裡（`firebase_options.dart`、`google-services.json`、`GoogleService-Info.plist`），**不需要另外申請或設定資料庫**，`git clone` 下來就行。

## 執行專案

如果用安著的人直接接手機（沒有的用android studio就能開模擬器/emulator   ），執行：

```bash
flutter run
```

若同時偵測到多台裝置，可以加上 `-d` 指定裝置：

```bash
flutter devices        # 查看裝置代號
flutter run -d <裝置代號>
```

## 如果要測試 Google 登入（only安著）

Google 登入會檢查你電腦上簽章憑證的指紋（SHA-1），**每台電腦產生的憑證都不一樣**，所以第一次在自己的電腦上測試 Android 版本時，需要用點東東

1. 先生一次簽章憑證：
```bash
   flutter build apk --debug
```
2. 拿 SHA-1 指紋：
```bash
   keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
```
3. 把印出來的 **SHA-1** 給我就能把你加到 Firebase Console裡面再執行 `flutter run` 才可用 Google 登入

> 現在只影響自己電腦上用 debug 模式測試，之後 App 正式發布給一般使用者無關

## 如果要測試 iOS 版

再說應該沒人有mac吧 如果要用iphone測試的可以用我電腦我可以帶過去

## 專案結構

目前程式在 `lib/` 底下，大致這樣分（每個人的區塊可以直接在對應檔案上改）：

| 區塊 | 負責 | 主要檔案 |
| --- | --- | --- |
| 主頁、發布、貼文互動 | 仲辰 | `screens/home_feed_screen.dart`、`upload_screen.dart`、`post_detail_screen.dart`、`services/post_service.dart` |
| 群組（聊天室、共享白板） | 森堯 | `screens/group_screen.dart`、`group_room_screen.dart`、`widgets/group_chat_view.dart`、`whiteboard_view.dart`、`services/group_service.dart` |
| 個人中心（粉絲、等級、成就、內容過濾） | 亮均 | `screens/profile_screen.dart`、`user_profile_screen.dart`、`settings_screen.dart`、`widgets/profile_body.dart`、`utils/level.dart`、`services/profile_service.dart` |
| 探索、搜尋、委託、改圖諮詢 | 鈞棠 | `screens/explore_screen.dart`、`widgets/commission_list.dart`、`screens/commission_*_screen.dart`、`consult_*_screen.dart`、`services/commission_service.dart`、`consult_service.dart` |

這些都是我先做好的雛形，已經能跑、資料庫規則也設好了，你們接手後直接往上改或重寫都可以。

## 資料庫有哪些集合（collection）

- `profiles/{uid}`：公開個人檔案（名稱、頭像、簡介、留言數、按讚數），**誰都能讀**。底下 `following`、`followers` 是追蹤與粉絲名單。
- `users/{uid}`：私人帳號資料（email、成人／AI 內容顯示設定），**只有本人能讀寫**。底下 `liked`、`bookmarks` 是按讚與收藏。
- `posts/{id}`：作品，底下 `likes`、`comments`。
- `commissions/{id}`：委託。`reports/{id}`：檢舉紀錄（App 讀不到）。
- `consults/{id}`：改圖諮詢，底下 `floors` 是蓋樓。
- `groups/{id}`：群組，底下 `messages`（聊天）和 `strokes`（白板筆畫）。

要看或改規則在專案根目錄的 `firestore.rules`、`storage.rules`，改完要部署才會生效：

```bash
firebase deploy --only firestore:rules,storage --project art-platform-a2f95
```

探索頁的熱門標籤目前依最近 500 篇作品各自使用標籤的篇數，加上既有 `searchCount` 排序，顯示前三名；不再依賴 `usageCount`，因此舊作品也會納入近期統計。這是 App 端唯讀即時計算，不會回填或修改 Firestore。`searchCount` 由登入使用者搜尋 `#標籤` 時累加，同一使用者對同一標籤每天最多計一次；訪客搜尋不會計入。搜尋統計由 `recordTagSearch` Cloud Function 寫入，App 端不能直接修改。

本機驗證熱門標籤 Function（不會寫入線上資料庫）：

```powershell
firebase emulators:exec --config firebase.json --only auth,firestore,functions --project demo-art-platform "node functions/emulator.test.js"
```

要讓線上搜尋統計生效，需部署 Function；Rules 也需部署，才能禁止 App 偽造搜尋次數：

```powershell
firebase deploy --only functions:recordTagSearch,firestore:rules --project art-platform-a2f95
```

部署 Cloud Functions 可能需要 Firebase Blaze 方案。部署前請先檢查 `firestore.rules` 的所有待部署變更。

## 想在自己電腦上測試又不想弄髒共用資料庫

專案有 `integration_test/app_flow_test.dart`，可以接本機的 Firebase 模擬器（Android 模擬器上跑）。需要先裝 Java 和 Firebase CLI，再啟動模擬器並塞測試資料。不會用也沒關係，直接用共用資料庫測試就行。
