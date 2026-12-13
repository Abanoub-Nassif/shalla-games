# الشلة جيمز 1.0 (Shalla Games)

لعبة شطرنج وبكاسة على البلوتوث، **من غير إنترنت**. تطبيق أندرويد أصلي بـJava (مفيش WebView، مفيش Kotlin).

## التنزيل

نزّل ملف واحد وجرّبه على طول:

**`ShallaGames-1.0.apk`** — 79,763,476 بايت · sha256 `06975778777be6db8dcf0f64032534e5fdb5c994a86d139277746054e17d361e`

https://github.com/Abanoub-Nassif/shalla-games/releases/download/v1.0/ShallaGames-1.0.apk

بعد التنزيل اتأكد من البصمة:

```
sha256sum ShallaGames-1.0.apk
```

### بديل: الأجزاء الأربعة

لو التحميل الكبير اتقطع عندك، فيه نفس الـAPK متقسّم ٤ أجزاء على نفس الـrelease. نزّلهم كلهم في نفس الفولدر ولزقهم بالترتيب:

```
cat ShallaGames-1.0.apk.part-0 ShallaGames-1.0.apk.part-1 \
    ShallaGames-1.0.apk.part-2 ShallaGames-1.0.apk.part-3 > ShallaGames-1.0.apk
```

على ويندوز (PowerShell):

```
cmd /c copy /b ShallaGames-1.0.apk.part-0+ShallaGames-1.0.apk.part-1+ShallaGames-1.0.apk.part-2+ShallaGames-1.0.apk.part-3 ShallaGames-1.0.apk
```

وفي المستودع workflow اسمه `join-apk` بيلزق الأجزا
