// Android মেনিফেস্টে ক্যামেরা, মাইক ও ভিডিও পড়ার পারমিশন যোগ করে
const fs = require('fs');
const p = 'android/app/src/main/AndroidManifest.xml';
let x = fs.readFileSync(p, 'utf8');
if (x.includes('android.permission.CAMERA')) { console.log('permissions already set'); process.exit(0); }
const add = `
    <uses-permission android:name="android.permission.CAMERA" />
    <uses-permission android:name="android.permission.RECORD_AUDIO" />
    <uses-permission android:name="android.permission.MODIFY_AUDIO_SETTINGS" />
    <uses-permission android:name="android.permission.READ_MEDIA_VIDEO" />
    <uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32" />
    <uses-feature android:name="android.hardware.camera" android:required="false" />
    <uses-feature android:name="android.hardware.microphone" android:required="false" />
`;
x = x.replace('<application', add + '\n    <application');
fs.writeFileSync(p, x);
console.log('manifest patched');
