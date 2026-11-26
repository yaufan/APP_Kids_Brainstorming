# 給 Claude 的專案規則（想一想樂園）

這份是這個專案的「記憶」。每個在這個專案裡工作的 Claude 都要照著做。它是「畫畫小鎮」（https://github.com/yaufan/APP_Kids_Paint）、「字母寵物」（https://github.com/yaufan/APP_Kids_Paint_for_learning_writing）、「動物小餐廳」（https://github.com/yaufan/APP_Kids_Cook）和「小卡認天下」（https://github.com/yaufan/APP_Kids_Card_Game）的兄弟 APP，技術和流程照那邊（畫風不同），這裡寫這個專案自己的事。程式的架構最接近小卡認天下和動物小餐廳，有疑問先看那邊怎麼做。

## 和使用者合作
- **一律用繁體中文回覆**，用白話說明，少用技術名詞；要用的話順便解釋。
- 使用者用手機上的 Claude App 看對話，**打不開 artifact 連結**。圖片、影片、聲音、QR code 都用傳檔案的方式（SendUserFile）給。
- 設計階段：每個想法都畫成草圖（`docs/mockups/`）傳給使用者看，再問。
- 之後每做完一版：給示範影片片段、手機截圖、下載 QR code（和畫畫小鎮一樣）。
- 有要使用者決定的事，列出選項和我的建議，再問。
- 不要開 pull request，除非使用者要求。用了網路搜尋，回覆最後附「Sources:」和連結。

## 這個 APP
- 給 **2 歲半～5 歲**的小朋友，在台灣，國語為主：跟著小狐狸偵探阿布逛樂園，練分類、配對、規律和推理（這東西放哪裡？是誰的？和誰是一對？哪個不一樣？接下來是什麼？誰做的？）。
- 三個難度：小小（2 歲半～3 歲半）、中（3 歲半～4 歲半）、大（4 歲半～5 歲）。
- 設計在 [docs/design.md](docs/design.md)，改設計時一起改它；草圖在 `docs/mockups/`。
- **三個園區、三種卡通畫風**：卡通城＝A 動畫片風（細彩色外框、平塗、一層陰影、大眼睛）、紙片森林＝B 剪紙拼貼風、積木王國＝C 幾何積木風。阿布走進哪一區就變成那一區的樣子。三種都要和畫畫小鎮（粗黑框貼紙）、字母寵物（水彩）、動物小餐廳（黏土）、小卡認天下（寫實／簡單色塊）**不一樣**。
- 不會失敗：放錯只給提示、東西彈回去；答對要說出「為什麼」。不扣分、不倒數。
- 每次玩多久由家長設定（預設 15 分鐘），時間到了溫柔地休息（和小卡認天下一樣）。
- 每個動作都要有音效，每個園區有自己的背景音樂，反應要有趣。
- 不連網、不定位、沒有廣告、沒有帳號。以後上架要收費：免費下載、一次買斷完整版，購買只在家長模式（要過家長關卡）。
- 授權：非商業使用（`LICENSE`），中英文版本；別人做的部分（字型）在 `NOTICE.md`。專案目前公開。
- 名稱：想一想樂園。

## GitHub Actions
- 工作流程（照小卡認天下，2026-11-06 加好；第一次放上 main 前要先問）：
  - `app.yml`（App）：推到 `main` 而且改到 `app/**` 時跑分析、全部測試（含完整流程）、打包 APK，約 15～20 分鐘。
  - `release.yml`（Release）：推到 `main` 而且改到 `app/pubspec.yaml`、`CHANGELOG.md` 或它自己時，版本還沒發布過就打包三個 APK 放上 Releases，約 20 分鐘；版本沒變約 1 分鐘。
  - `cleanup.yml`：手動，刪舊的建置檔案，約 1 分鐘。
- 推工作分支（`claude/...`）不會啟動任何工作流程。
- 簽章：和畫畫小鎮用**同一把測試金鑰**（別名 `kidspaint`），Secrets 名稱一樣：`ANDROID_KEYSTORE_BASE64`、`ANDROID_KEYSTORE_PASSWORD`，要放在這個專案的 Actions → Secrets → Repository secrets。指紋 `TEST_KEY_SHA256` 寫在工作流程裡。以後上架要換成正式的上傳金鑰。
- 發新版本：`app/pubspec.yaml` 的 `version`、`app/lib/app/version.dart` 的預設值、`CHANGELOG.md` 最上面一段（`## 版本 …`）三個要一致（`test/version_test.dart` 檢查）。
- **任何會啟動 Actions 的動作，都要先問使用者，等使用者同意才做**，問的時候說清楚四件事：
  1. 會跑哪些工作流程。
  2. 這次大約用掉幾分鐘。
  3. 這個月目前用了多少。
  4. 跑完大約還剩多少。

  規則和畫畫小鎮的 `CLAUDE.md` 一樣；那個帳號每月 2,000 分鐘是所有私有專案共用的，Mac 主機的 1 分鐘算 10 分鐘。

## Git
- **發布新版本、做成可以安裝的 APK、給下載 QR code**：照 skill `release-kids-app`（`.claude/skills/release-kids-app/SKILL.md`），七個兄弟 APP 共用同一份；新 APP 開始時把這個資料夾複製過去。
- 在系統指定的 `claude/...` 工作分支上開發，commit 完就推這個分支。
- commit 訊息用英文寫清楚改了什麼和為什麼，結尾加系統要求的署名行。不要寫模型名稱。
- 不能 commit：金鑰、密碼、不公開的文件。

## 和畫畫小鎮共用的做法（開始寫程式時照著做）
- Flutter 3.47.8、Riverpod、flutter_svg、audioplayers、flutter_tts。存檔是一個 JSON 檔（`app/lib/core/store.dart`），沒有用 drift，所以本機跑測試**不用** sqlite 那段，直接 `flutter test`。
- 觸控：用原始的手指事件（`Listener`），手指一碰就畫。不要用拖曳手勢，它要移動 36 點才開始，小朋友短短的一筆會不見。
- 圖和聲音都用程式產生（SVG 用 Python 畫；聲音用 numpy 合成），不用別人的素材。
- 本機測試：在 `app/` 裡 `flutter test`（不含 `test/flow_test.dart`），`flutter analyze` 要零問題。以後加了 drift，才照畫畫小鎮的 `tools/run_tests.sh`（pubspec 的 sqlite 那段不能 commit）。
- 完整流程和截圖：`flutter test test/flow_test.dart`，截圖在 `app/build/screenshots/`。
- 示範影片（每一版都要給使用者）：在 `app/` 裡 `flutter test test/demo/demo_video_test.dart --dart-define=DEMO=true`（約 5～10 分鐘，要 ffmpeg），再在專案根目錄 `python3 tools/demo_audio.py` 把背景音樂和音效混進去。輸出 `app/build/demo/demo.mp4`；`chapters.txt` 是每一段開始的格數（每秒 10 格），用來剪新功能的片段。

## 程式在哪裡（開始寫程式後照這樣放）
- `app/lib/core/`：題目資料（`content.dart`：放哪裡的場景和地方，`Place.area` 是可以放東西的範圍，天空和海只有畫出來的那一條，同一個場景的範圍不能重疊；哪個不一樣的東西和規則，每題只能有一個說得通的答案）、出題規則（`rounds.dart`）、存檔的東西（`game.dart`：設定，`Settings.withAGame` 至少留一個遊戲；`SavedSitting` 玩到一半的時間；`GateLock` 家長關卡的鎖）、聲音（`sounds.dart`：媒體音量、不搶聲音）、語音（`voice.dart`：只準備一次、只念最新的一句、在背景不說話）、`providers.dart`（`sittingProvider` 這次玩了多久、`busyProvider` 正在玩的那一題、`parentGateProvider` 家長關卡開著）。
- `app/lib/app/`：路由和休息時間（`app.dart` 的 `RestGuard`：家長關卡、家長模式、背景的時間不算；關掉再打開 10 分鐘內接著算；時間到了正在玩的那一題先玩完，最多兩分鐘；地圖和休息畫面的返回鍵不會關掉 APP）、共用元件（`widgets.dart`：`speak`、`HushOnLeave` 離開畫面停自己的話、`Later` 等語音念完）。
- `app/lib/features/`：樂園地圖、六個遊戲（`play/`：`drop_board.dart` 拖放，手指被打斷時東西回原位）、偵探手冊、休息、家長關卡和家長模式（`parent_gate.dart`：`ParentPass`、`ParentWatch` 放到背景或五分鐘沒碰就關掉、鎖一分鐘／五分鐘／十五分鐘）。
- 測試：`rules_test`（題目、放哪裡的範圍不重疊、哪個不一樣只有一個答案、至少留一個遊戲、存檔）、`safety_test`（權限、語音、不備份、聲音、家長關卡）、`version_test`、`screens_test`（玩的時間、背景、關掉再打開、時間往回調、正在玩的先玩完、返回鍵、離開畫面的語音、是誰的多的東西、拖到一半被打斷、大樹、家長模式自己關掉、家長關卡的鎖）、`flow_test`（手機和平板，截圖）、`demo/demo_video_test.dart`。
- 圖：`design/art/`（Python 畫 SVG，三種畫風各一套工具）；聲音：`design/sounds/make_sounds.py`。

## 目前的狀態（2026-11-26）
- 0.1.1 已發布。
- 0.1.2（修正版）做好了、測試都過了，推到工作分支 `claude/relaxed-albattani-6mbwpz`，**還沒發布**（還沒推 `main`，推之前要先問使用者）。修了：
  - 「放哪裡？」大自然：天空的範圍蓋住大樹上半部，猴子、松鼠放在樹上會被當成放天空；海的範圍伸進托盤。現在每個地方只有畫出來的那一塊算數，範圍不重疊（`rules_test` 檢查每個場景）。
  - 玩的時間：家長關卡和家長模式的時間、APP 在背景的時間不算；在背景不會開始休息；APP 關掉再打開 10 分鐘內接著算；手機時間往回調不會多玩、不會提早結束休息；時間到了正在玩的那一題先玩完（最多兩分鐘）；家長答題時不會被休息打斷。
  - 返回鍵在地圖和休息畫面不會關掉 APP。
  - 「是誰的？」大：多的那樣東西不會讓人發亮；大家都拿到後不會打斷阿布。
  - 「哪個不一樣？」：會飛的只放動物（拿掉飛機）；紅色能吃的改成蘋果、草莓、櫻桃（新畫的 `cherry`），番茄只出現在「圓的」那一題。
  - 拖東西、畫線到一半被打斷（`PointerCancel`），東西回原位、不算放下。
  - 家長模式不能把遊戲全部關掉。
  - 語音：Android 11 以後找得到手機的語音（`TTS_SERVICE`）；只準備一次、只念最新的一句；離開遊戲會停；在背景不說話。
  - 聲音改用媒體音量，震動、靜音模式也聽得到。
  - 家長關卡的鎖越來越久（1、5、15 分鐘）、存起來；家長模式和家長關卡放到背景或五分鐘沒碰就關掉。
  - 不備份到雲端（`allowBackup="false"`、`data_extraction_rules.xml`）；打包時多檢查相機、麥克風、聯絡人、照片的權限。
- 還沒在真手機上試過：語音有沒有出來（Android 11 以後）、震動模式下的聲音、背景的時間、小手機上資源回收的桶子好不好放、Android 16 平板會不會轉成橫的。
