# অফলাইন ভিডিও প্লেয়ার — Capacitor Android অ্যাপ

HTML/CSS/JS ওয়েব কোড (`www/`) Capacitor দিয়ে Android APK-তে রূপান্তরিত হয়।

## পদ্ধতি ১: GitHub Actions দিয়ে APK (কম্পিউটারে কিছু ইনস্টল লাগবে না)
1. এই ফোল্ডারের সব ফাইল (`.github` ও `.gitignore` সহ) GitHub রিপোজিটরিতে `main` ব্রাঞ্চে আপলোড করুন।
2. রিপোজিটরির **Actions** ট্যাবে "Build Android APK" চলবে (৫–৮ মিনিট)। না চললে Run workflow চাপুন।
3. শেষ হলে রান পেজের **Artifacts** থেকে `video-player-apk` ডাউনলোড করুন, জিপ খুলে `app-debug.apk` ফোনে ইনস্টল করুন (Unknown sources অনুমতি দিতে হবে)।

## পদ্ধতি ২: নিজের কম্পিউটারে
প্রয়োজন: Node.js 20, JDK 17, Android Studio (SDK)।
```bash
npm install
npm run android:init   # android প্রজেক্ট, পারমিশন ও আইকন তৈরি
npm run apk            # android/app/build/outputs/apk/debug/app-debug.apk
# অথবা Android Studio-তে খুলতে: npm run open
```
`www/` ফাইল বদলালে `npm run sync` চালান।

## অ্যাপের নাম/আইডি বদলানো
`capacitor.config.json`-এ `appId` (যেমন `com.yourname.videoplayer`) ও `appName` বদলান — প্রথম বিল্ডের আগেই করা ভালো।

## Play Store-এর জন্য (Release)
Debug APK শুধু পরীক্ষার জন্য। প্রকাশের জন্য Android Studio → Build → Generate Signed Bundle/APK দিয়ে নিজের keystore দিয়ে সাইন করুন। keystore হারাবেন না।

## পারমিশন
ক্যামেরা, মাইক্রোফোন (রেকর্ডিংয়ের জন্য) ও ভিডিও পড়া। প্রথমবার ব্যবহারে অ্যাপ অনুমতি চাইবে।
